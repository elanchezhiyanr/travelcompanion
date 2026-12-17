import PhotosUI
import SwiftData
import SwiftUI

/// The ways to add a boarding pass. Shared by the Passes tab and a trip's Flights section.
enum PassImportMethod: String, CaseIterable, Identifiable {
    case camera, photo, file, clipboard

    var id: String { rawValue }

    var title: String {
        switch self {
        case .camera: "Scan with camera"
        case .photo: "Choose screenshot or photo"
        case .file: "Import PDF or Wallet pass"
        case .clipboard: "Paste"
        }
    }

    var symbol: String {
        switch self {
        case .camera: "barcode.viewfinder"
        case .photo: "photo.on.rectangle"
        case .file: "doc.badge.plus"
        case .clipboard: "doc.on.clipboard"
        }
    }
}

/// Menu items for every import method.
struct PassImportMenuItems: View {
    let start: (PassImportMethod) -> Void

    var body: some View {
        ForEach(PassImportMethod.allCases) { method in
            Button(method.title, systemImage: method.symbol) { start(method) }
        }
    }
}

extension View {
    /// Presents the scanner, photo picker or file importer for `method`, then saves what it finds.
    func passImporter(method: Binding<PassImportMethod?>, trip: Trip? = nil, onImport: @escaping ([BoardingPassRecord]) -> Void = { _ in }) -> some View {
        modifier(PassImportModifier(method: method, trip: trip, onImport: onImport))
    }
}

private struct PassImportModifier: ViewModifier {
    @Binding var method: PassImportMethod?
    let trip: Trip?
    let onImport: ([BoardingPassRecord]) -> Void

    @Environment(\.modelContext) private var context
    @State private var photoItem: PhotosPickerItem?
    @State private var message: String?
    @State private var isWorking = false

    func body(content: Content) -> some View {
        content
            .fullScreenCover(isPresented: binding(for: .camera)) {
                PassScannerView { codes in finish(codes, source: .camera) }
            }
            .photosPicker(isPresented: binding(for: .photo), selection: $photoItem, matching: .images)
            .fileImporter(isPresented: binding(for: .file), allowedContentTypes: PassImporter.fileTypes, allowsMultipleSelection: true) { result in
                guard case .success(let urls) = result else { return }
                run(source: urls.contains { $0.pathExtension.lowercased() == "pkpass" } ? .wallet : .file) {
                    var codes: [ScannedCode] = []
                    for url in urls { codes += try await PassImporter.codes(inFile: url) }
                    return codes
                }
            }
            .onChange(of: method) { _, newValue in
                if newValue == .clipboard {
                    method = nil
                    run(source: .clipboard) { try await PassImporter.codesFromClipboard() }
                }
            }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                photoItem = nil
                run(source: .photo) {
                    guard let data = try await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
                        throw PassImportError.unreadableFile
                    }
                    return try await PassImporter.codes(in: image)
                }
            }
            .overlay {
                if isWorking {
                    ProgressView("Reading barcode…")
                        .padding(20)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Theme.radius))
                }
            }
            .alert("Boarding passes", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(message ?? "")
            }
    }

    private func binding(for target: PassImportMethod) -> Binding<Bool> {
        Binding(get: { method == target }, set: { if !$0, method == target { method = nil } })
    }

    private func run(source: PassSource, _ work: @escaping @MainActor () async throws -> [ScannedCode]) {
        isWorking = true
        Task { @MainActor in
            defer { isWorking = false }
            do {
                let codes = try await work()
                guard !codes.isEmpty else { throw PassImportError.noBarcode }
                finish(codes, source: source)
            } catch {
                message = (error as? LocalizedError)?.errorDescription ?? PassImportError.noBarcode.errorDescription
            }
        }
    }

    private func finish(_ codes: [ScannedCode], source: PassSource) {
        guard !codes.isEmpty else { return }
        let result = PassImporter.save(codes, source: source, trip: trip, in: context)
        if result.added.isEmpty || result.duplicates > 0 || result.rejected > 0 || result.walletAttached > 0 {
            message = result.added.isEmpty && result.rejected == codes.count
                ? PassImportError.notABoardingPass.errorDescription
                : result.summary
        }
        onImport(result.added)
    }
}
