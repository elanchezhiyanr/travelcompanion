import Compression
import Foundation

/// Barcode symbologies that carry boarding passes.
public enum BarcodeFormat: String, CaseIterable, Codable, Hashable, Sendable {
    case pdf417
    case aztec
    case qr
    case dataMatrix
    case code128

    public var title: String {
        switch self {
        case .pdf417: "PDF417"
        case .aztec: "Aztec"
        case .qr: "QR"
        case .dataMatrix: "Data Matrix"
        case .code128: "Code 128"
        }
    }
}

/// What an Apple Wallet pass contains that matters for a boarding pass.
public struct WalletPassContents: Hashable, Sendable {
    public let message: String
    public let format: BarcodeFormat
    public let relevantDate: Date?
    public let organizationName: String?
    /// Wallet identity of the pass, used to find it in the user's Wallet.
    public let passTypeIdentifier: String?
    public let serialNumber: String?
    /// Label → value pairs from the pass's visible fields (gate, boarding time, terminal…).
    public let fields: [String: String]
}

public enum PKPassError: Error, Equatable, Sendable {
    case notAZip
    case passJSONMissing
    case unsupportedCompression
    case invalidPassJSON
    case noBarcode
}

/// Reads `pass.json` from a `.pkpass` archive without third-party ZIP libraries.
public enum PKPassReader {
    public static func read(_ data: Data) throws -> WalletPassContents {
        let json = try ZipArchive.extract(named: "pass.json", from: data)
        guard let object = try? JSONSerialization.jsonObject(with: json) as? [String: Any] else {
            throw PKPassError.invalidPassJSON
        }

        let barcodes = (object["barcodes"] as? [[String: Any]]) ?? [(object["barcode"] as? [String: Any])].compactMap { $0 }
        guard let barcode = barcodes.first, let message = barcode["message"] as? String, !message.isEmpty else {
            throw PKPassError.noBarcode
        }
        let format: BarcodeFormat = switch barcode["format"] as? String {
        case "PKBarcodeFormatQR": .qr
        case "PKBarcodeFormatAztec": .aztec
        case "PKBarcodeFormatCode128": .code128
        default: .pdf417
        }

        var fields: [String: String] = [:]
        let style = (object["boardingPass"] ?? object["generic"]) as? [String: Any] ?? [:]
        for group in ["headerFields", "primaryFields", "secondaryFields", "auxiliaryFields", "backFields"] {
            for field in style[group] as? [[String: Any]] ?? [] {
                guard let key = (field["label"] as? String) ?? (field["key"] as? String) else { continue }
                if let value = field["value"] {
                    fields[key] = "\(value)"
                }
            }
        }

        let relevantDate = (object["relevantDate"] as? String).flatMap { ISO8601DateFormatter().date(from: $0) }
        return WalletPassContents(
            message: message,
            format: format,
            relevantDate: relevantDate,
            organizationName: object["organizationName"] as? String,
            passTypeIdentifier: object["passTypeIdentifier"] as? String,
            serialNumber: object["serialNumber"] as? String,
            fields: fields
        )
    }
}

enum ZipArchive {
    /// Finds a file in the central directory and returns its uncompressed bytes.
    static func extract(named name: String, from data: Data) throws -> Data {
        let bytes = [UInt8](data)
        guard bytes.count >= 22 else { throw PKPassError.notAZip }

        // End of central directory record: signature 0x06054b50, searched backwards (comment can follow).
        var eocd = -1
        var index = bytes.count - 22
        let lowerBound = max(0, bytes.count - 22 - 65_535)
        while index >= lowerBound {
            if bytes.u32(index) == 0x0605_4B50 { eocd = index; break }
            index -= 1
        }
        guard eocd >= 0 else { throw PKPassError.notAZip }

        let entryCount = Int(bytes.u16(eocd + 10))
        var offset = Int(bytes.u32(eocd + 16))
        for _ in 0..<entryCount {
            guard offset + 46 <= bytes.count, bytes.u32(offset) == 0x0201_4B50 else { throw PKPassError.notAZip }
            let method = bytes.u16(offset + 10)
            let compressedSize = Int(bytes.u32(offset + 20))
            let uncompressedSize = Int(bytes.u32(offset + 24))
            let nameLength = Int(bytes.u16(offset + 28))
            let extraLength = Int(bytes.u16(offset + 30))
            let commentLength = Int(bytes.u16(offset + 32))
            let localHeader = Int(bytes.u32(offset + 42))
            guard offset + 46 + nameLength <= bytes.count else { throw PKPassError.notAZip }
            let entryName = String(decoding: bytes[(offset + 46)..<(offset + 46 + nameLength)], as: UTF8.self)

            if entryName == name {
                guard localHeader + 30 <= bytes.count, bytes.u32(localHeader) == 0x0403_4B50 else { throw PKPassError.notAZip }
                let start = localHeader + 30 + Int(bytes.u16(localHeader + 26)) + Int(bytes.u16(localHeader + 28))
                guard start + compressedSize <= bytes.count else { throw PKPassError.notAZip }
                let payload = Array(bytes[start..<(start + compressedSize)])
                switch method {
                case 0: return Data(payload)
                case 8: return try inflate(payload, expectedSize: uncompressedSize)
                default: throw PKPassError.unsupportedCompression
                }
            }
            offset += 46 + nameLength + extraLength + commentLength
        }
        throw PKPassError.passJSONMissing
    }

    /// Raw DEFLATE (ZIP method 8). Apple's COMPRESSION_ZLIB is raw deflate without a zlib header.
    static func inflate(_ input: [UInt8], expectedSize: Int) throws -> Data {
        guard !input.isEmpty else { return Data() }
        let capacity = max(expectedSize, 1)
        var output = [UInt8](repeating: 0, count: capacity)
        let written = input.withUnsafeBufferPointer { source in
            output.withUnsafeMutableBufferPointer { destination in
                compression_decode_buffer(
                    destination.baseAddress!, capacity,
                    source.baseAddress!, input.count,
                    nil, COMPRESSION_ZLIB
                )
            }
        }
        guard written > 0 || expectedSize == 0 else { throw PKPassError.unsupportedCompression }
        return Data(output.prefix(written))
    }
}

private extension Array where Element == UInt8 {
    func u16(_ offset: Int) -> UInt16 {
        UInt16(self[offset]) | UInt16(self[offset + 1]) << 8
    }

    func u32(_ offset: Int) -> UInt32 {
        UInt32(self[offset]) | UInt32(self[offset + 1]) << 8 | UInt32(self[offset + 2]) << 16 | UInt32(self[offset + 3]) << 24
    }
}
