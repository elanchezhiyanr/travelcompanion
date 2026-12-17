import Foundation

public struct Airport: Hashable, Sendable {
    public let code: String
    public let name: String
    public let city: String
    /// ISO 3166-1 alpha-2 country code.
    public let country: String
    public let timeZone: String
}

public struct Airline: Hashable, Sendable {
    public let code: String
    public let name: String
}

/// Offline lookups for the codes on a boarding pass. Unknown codes are shown as-is.
public enum ReferenceData {
    public static func airport(_ code: String) -> Airport? { airports[code.uppercased()] }
    public static func airline(_ code: String) -> Airline? { airlines[code.uppercased()] }

    /// IATA compartment codes, grouped into cabins.
    public static func cabin(for compartment: Character?) -> String? {
        guard let compartment else { return nil }
        switch compartment.uppercased() {
        case "F", "A", "P", "R": return "First"
        case "J", "C", "D", "I", "Z": return "Business"
        case "W", "E", "T": return "Premium economy"
        case "Y", "B", "H", "K", "L", "M", "N", "O", "Q", "S", "U", "V", "X", "G": return "Economy"
        default: return nil
        }
    }

    public static func passengerStatus(_ status: Character?) -> String? {
        switch status {
        case "0": "Ticket issued, not checked in"
        case "1": "Checked in"
        case "2": "Bags checked, not checked in"
        case "3": "Bags checked, checked in"
        case "4": "Passed security"
        case "5": "Passed gate exit (coupon used)"
        case "6": "Transit"
        case "7": "Standby"
        case "8": "Boarding data revalidation done"
        case "9": "Original boarding line used at time of ticket issuance"
        case "A": "Up- or downgrading required"
        default: nil
        }
    }

    public static func documentVerification(_ value: Character?) -> String? {
        switch value {
        case "0": "Travel documents verification not required"
        case "1": "Travel documents verification required"
        case "2": "Travel documents verification performed"
        default: nil
        }
    }

    /// Free baggage allowance codes: "20K" kilograms, "2PC" pieces, "40L" pounds.
    public static func baggageAllowance(_ code: String?) -> String? {
        guard let code = code?.trimmingCharacters(in: .whitespaces), !code.isEmpty else { return nil }
        let upper = code.uppercased()
        let digits = upper.prefix { $0.isNumber }
        let unit = upper.dropFirst(digits.count)
        guard let amount = Int(digits) else { return code }
        switch unit {
        case "K": return "\(amount) kg"
        case "L": return "\(amount) lb"
        case "PC", "P": return amount == 1 ? "1 piece" : "\(amount) pieces"
        default: return code
        }
    }

    static let airports: [String: Airport] = {
        let rows: [(String, String, String, String, String)] = [
            // India
            ("DEL", "Indira Gandhi International", "New Delhi", "IN", "Asia/Kolkata"),
            ("BOM", "Chhatrapati Shivaji Maharaj International", "Mumbai", "IN", "Asia/Kolkata"),
            ("NMI", "Navi Mumbai International", "Navi Mumbai", "IN", "Asia/Kolkata"),
            ("BLR", "Kempegowda International", "Bengaluru", "IN", "Asia/Kolkata"),
            ("MAA", "Chennai International", "Chennai", "IN", "Asia/Kolkata"),
            ("HYD", "Rajiv Gandhi International", "Hyderabad", "IN", "Asia/Kolkata"),
            ("CCU", "Netaji Subhas Chandra Bose International", "Kolkata", "IN", "Asia/Kolkata"),
            ("COK", "Cochin International", "Kochi", "IN", "Asia/Kolkata"),
            ("TRV", "Thiruvananthapuram International", "Thiruvananthapuram", "IN", "Asia/Kolkata"),
            ("CJB", "Coimbatore International", "Coimbatore", "IN", "Asia/Kolkata"),
            ("TRZ", "Tiruchirappalli International", "Tiruchirappalli", "IN", "Asia/Kolkata"),
            ("IXM", "Madurai", "Madurai", "IN", "Asia/Kolkata"),
            ("GOI", "Goa International (Dabolim)", "Goa", "IN", "Asia/Kolkata"),
            ("GOX", "Manohar International (Mopa)", "Goa", "IN", "Asia/Kolkata"),
            ("AMD", "Sardar Vallabhbhai Patel International", "Ahmedabad", "IN", "Asia/Kolkata"),
            ("PNQ", "Pune", "Pune", "IN", "Asia/Kolkata"),
            ("JAI", "Jaipur International", "Jaipur", "IN", "Asia/Kolkata"),
            ("LKO", "Chaudhary Charan Singh International", "Lucknow", "IN", "Asia/Kolkata"),
            ("ATQ", "Sri Guru Ram Dass Jee International", "Amritsar", "IN", "Asia/Kolkata"),
            ("IXC", "Chandigarh International", "Chandigarh", "IN", "Asia/Kolkata"),
            ("GAU", "Lokpriya Gopinath Bordoloi International", "Guwahati", "IN", "Asia/Kolkata"),
            ("BBI", "Biju Patnaik International", "Bhubaneswar", "IN", "Asia/Kolkata"),
            ("PAT", "Jay Prakash Narayan International", "Patna", "IN", "Asia/Kolkata"),
            ("VNS", "Lal Bahadur Shastri International", "Varanasi", "IN", "Asia/Kolkata"),
            ("SXR", "Sheikh ul-Alam International", "Srinagar", "IN", "Asia/Kolkata"),
            ("IXB", "Bagdogra International", "Siliguri", "IN", "Asia/Kolkata"),
            ("VTZ", "Visakhapatnam International", "Visakhapatnam", "IN", "Asia/Kolkata"),
            ("IXE", "Mangaluru International", "Mangaluru", "IN", "Asia/Kolkata"),
            ("CCJ", "Calicut International", "Kozhikode", "IN", "Asia/Kolkata"),
            ("NAG", "Dr. Babasaheb Ambedkar International", "Nagpur", "IN", "Asia/Kolkata"),
            ("IDR", "Devi Ahilya Bai Holkar", "Indore", "IN", "Asia/Kolkata"),
            ("IXZ", "Veer Savarkar International", "Port Blair", "IN", "Asia/Kolkata"),
            ("IXL", "Kushok Bakula Rimpochee", "Leh", "IN", "Asia/Kolkata"),
            // South Asia
            ("CMB", "Bandaranaike International", "Colombo", "LK", "Asia/Colombo"),
            ("MLE", "Velana International", "Malé", "MV", "Indian/Maldives"),
            ("KTM", "Tribhuvan International", "Kathmandu", "NP", "Asia/Kathmandu"),
            ("DAC", "Hazrat Shahjalal International", "Dhaka", "BD", "Asia/Dhaka"),
            ("PBH", "Paro International", "Paro", "BT", "Asia/Thimphu"),
            // Middle East
            ("DXB", "Dubai International", "Dubai", "AE", "Asia/Dubai"),
            ("DWC", "Al Maktoum International", "Dubai", "AE", "Asia/Dubai"),
            ("AUH", "Zayed International", "Abu Dhabi", "AE", "Asia/Dubai"),
            ("SHJ", "Sharjah International", "Sharjah", "AE", "Asia/Dubai"),
            ("DOH", "Hamad International", "Doha", "QA", "Asia/Qatar"),
            ("BAH", "Bahrain International", "Manama", "BH", "Asia/Bahrain"),
            ("MCT", "Muscat International", "Muscat", "OM", "Asia/Muscat"),
            ("KWI", "Kuwait International", "Kuwait City", "KW", "Asia/Kuwait"),
            ("RUH", "King Khalid International", "Riyadh", "SA", "Asia/Riyadh"),
            ("JED", "King Abdulaziz International", "Jeddah", "SA", "Asia/Riyadh"),
            ("DMM", "King Fahd International", "Dammam", "SA", "Asia/Riyadh"),
            ("AMM", "Queen Alia International", "Amman", "JO", "Asia/Amman"),
            ("TLV", "Ben Gurion", "Tel Aviv", "IL", "Asia/Jerusalem"),
            ("IST", "Istanbul", "Istanbul", "TR", "Europe/Istanbul"),
            ("SAW", "Sabiha Gökçen International", "Istanbul", "TR", "Europe/Istanbul"),
            ("CAI", "Cairo International", "Cairo", "EG", "Africa/Cairo"),
            // East and Southeast Asia
            ("SIN", "Changi", "Singapore", "SG", "Asia/Singapore"),
            ("KUL", "Kuala Lumpur International", "Kuala Lumpur", "MY", "Asia/Kuala_Lumpur"),
            ("PEN", "Penang International", "Penang", "MY", "Asia/Kuala_Lumpur"),
            ("BKK", "Suvarnabhumi", "Bangkok", "TH", "Asia/Bangkok"),
            ("DMK", "Don Mueang International", "Bangkok", "TH", "Asia/Bangkok"),
            ("HKT", "Phuket International", "Phuket", "TH", "Asia/Bangkok"),
            ("CNX", "Chiang Mai International", "Chiang Mai", "TH", "Asia/Bangkok"),
            ("KBV", "Krabi International", "Krabi", "TH", "Asia/Bangkok"),
            ("USM", "Samui International", "Koh Samui", "TH", "Asia/Bangkok"),
            ("CGK", "Soekarno–Hatta International", "Jakarta", "ID", "Asia/Jakarta"),
            ("DPS", "Ngurah Rai International", "Denpasar, Bali", "ID", "Asia/Makassar"),
            ("SGN", "Tan Son Nhat International", "Ho Chi Minh City", "VN", "Asia/Ho_Chi_Minh"),
            ("HAN", "Noi Bai International", "Hanoi", "VN", "Asia/Ho_Chi_Minh"),
            ("DAD", "Da Nang International", "Da Nang", "VN", "Asia/Ho_Chi_Minh"),
            ("PQC", "Phu Quoc International", "Phu Quoc", "VN", "Asia/Ho_Chi_Minh"),
            ("REP", "Siem Reap–Angkor International", "Siem Reap", "KH", "Asia/Phnom_Penh"),
            ("PNH", "Techo International", "Phnom Penh", "KH", "Asia/Phnom_Penh"),
            ("MNL", "Ninoy Aquino International", "Manila", "PH", "Asia/Manila"),
            ("CEB", "Mactan–Cebu International", "Cebu", "PH", "Asia/Manila"),
            ("HKG", "Hong Kong International", "Hong Kong", "HK", "Asia/Hong_Kong"),
            ("MFM", "Macau International", "Macau", "MO", "Asia/Macau"),
            ("TPE", "Taoyuan International", "Taipei", "TW", "Asia/Taipei"),
            ("PEK", "Beijing Capital International", "Beijing", "CN", "Asia/Shanghai"),
            ("PKX", "Beijing Daxing International", "Beijing", "CN", "Asia/Shanghai"),
            ("PVG", "Shanghai Pudong International", "Shanghai", "CN", "Asia/Shanghai"),
            ("SHA", "Shanghai Hongqiao International", "Shanghai", "CN", "Asia/Shanghai"),
            ("CAN", "Guangzhou Baiyun International", "Guangzhou", "CN", "Asia/Shanghai"),
            ("SZX", "Shenzhen Bao'an International", "Shenzhen", "CN", "Asia/Shanghai"),
            ("CTU", "Chengdu Tianfu International", "Chengdu", "CN", "Asia/Shanghai"),
            ("NRT", "Narita International", "Tokyo", "JP", "Asia/Tokyo"),
            ("HND", "Haneda", "Tokyo", "JP", "Asia/Tokyo"),
            ("KIX", "Kansai International", "Osaka", "JP", "Asia/Tokyo"),
            ("ITM", "Osaka Itami", "Osaka", "JP", "Asia/Tokyo"),
            ("NGO", "Chubu Centrair International", "Nagoya", "JP", "Asia/Tokyo"),
            ("CTS", "New Chitose", "Sapporo", "JP", "Asia/Tokyo"),
            ("FUK", "Fukuoka", "Fukuoka", "JP", "Asia/Tokyo"),
            ("OKA", "Naha", "Okinawa", "JP", "Asia/Tokyo"),
            ("ICN", "Incheon International", "Seoul", "KR", "Asia/Seoul"),
            ("GMP", "Gimpo International", "Seoul", "KR", "Asia/Seoul"),
            ("PUS", "Gimhae International", "Busan", "KR", "Asia/Seoul"),
            ("CJU", "Jeju International", "Jeju", "KR", "Asia/Seoul"),
            // Oceania
            ("SYD", "Sydney Kingsford Smith", "Sydney", "AU", "Australia/Sydney"),
            ("MEL", "Melbourne", "Melbourne", "AU", "Australia/Melbourne"),
            ("BNE", "Brisbane", "Brisbane", "AU", "Australia/Brisbane"),
            ("PER", "Perth", "Perth", "AU", "Australia/Perth"),
            ("ADL", "Adelaide", "Adelaide", "AU", "Australia/Adelaide"),
            ("OOL", "Gold Coast", "Gold Coast", "AU", "Australia/Brisbane"),
            ("AKL", "Auckland", "Auckland", "NZ", "Pacific/Auckland"),
            ("CHC", "Christchurch", "Christchurch", "NZ", "Pacific/Auckland"),
            ("ZQN", "Queenstown", "Queenstown", "NZ", "Pacific/Auckland"),
            ("NAN", "Nadi International", "Nadi", "FJ", "Pacific/Fiji"),
            // Europe
            ("LHR", "Heathrow", "London", "GB", "Europe/London"),
            ("LGW", "Gatwick", "London", "GB", "Europe/London"),
            ("STN", "Stansted", "London", "GB", "Europe/London"),
            ("LTN", "Luton", "London", "GB", "Europe/London"),
            ("LCY", "London City", "London", "GB", "Europe/London"),
            ("MAN", "Manchester", "Manchester", "GB", "Europe/London"),
            ("BHX", "Birmingham", "Birmingham", "GB", "Europe/London"),
            ("EDI", "Edinburgh", "Edinburgh", "GB", "Europe/London"),
            ("GLA", "Glasgow", "Glasgow", "GB", "Europe/London"),
            ("DUB", "Dublin", "Dublin", "IE", "Europe/Dublin"),
            ("CDG", "Charles de Gaulle", "Paris", "FR", "Europe/Paris"),
            ("ORY", "Orly", "Paris", "FR", "Europe/Paris"),
            ("NCE", "Nice Côte d'Azur", "Nice", "FR", "Europe/Paris"),
            ("LYS", "Lyon–Saint-Exupéry", "Lyon", "FR", "Europe/Paris"),
            ("AMS", "Schiphol", "Amsterdam", "NL", "Europe/Amsterdam"),
            ("BRU", "Brussels", "Brussels", "BE", "Europe/Brussels"),
            ("FRA", "Frankfurt", "Frankfurt", "DE", "Europe/Berlin"),
            ("MUC", "Munich", "Munich", "DE", "Europe/Berlin"),
            ("BER", "Berlin Brandenburg", "Berlin", "DE", "Europe/Berlin"),
            ("DUS", "Düsseldorf", "Düsseldorf", "DE", "Europe/Berlin"),
            ("HAM", "Hamburg", "Hamburg", "DE", "Europe/Berlin"),
            ("ZRH", "Zurich", "Zurich", "CH", "Europe/Zurich"),
            ("GVA", "Geneva", "Geneva", "CH", "Europe/Zurich"),
            ("VIE", "Vienna International", "Vienna", "AT", "Europe/Vienna"),
            ("PRG", "Václav Havel", "Prague", "CZ", "Europe/Prague"),
            ("BUD", "Budapest Ferenc Liszt International", "Budapest", "HU", "Europe/Budapest"),
            ("WAW", "Warsaw Chopin", "Warsaw", "PL", "Europe/Warsaw"),
            ("CPH", "Copenhagen", "Copenhagen", "DK", "Europe/Copenhagen"),
            ("ARN", "Stockholm Arlanda", "Stockholm", "SE", "Europe/Stockholm"),
            ("OSL", "Oslo Gardermoen", "Oslo", "NO", "Europe/Oslo"),
            ("HEL", "Helsinki-Vantaa", "Helsinki", "FI", "Europe/Helsinki"),
            ("KEF", "Keflavík International", "Reykjavík", "IS", "Atlantic/Reykjavik"),
            ("MAD", "Adolfo Suárez Madrid–Barajas", "Madrid", "ES", "Europe/Madrid"),
            ("BCN", "Josep Tarradellas Barcelona–El Prat", "Barcelona", "ES", "Europe/Madrid"),
            ("AGP", "Málaga–Costa del Sol", "Málaga", "ES", "Europe/Madrid"),
            ("PMI", "Palma de Mallorca", "Palma", "ES", "Europe/Madrid"),
            ("LIS", "Humberto Delgado", "Lisbon", "PT", "Europe/Lisbon"),
            ("OPO", "Francisco Sá Carneiro", "Porto", "PT", "Europe/Lisbon"),
            ("FCO", "Leonardo da Vinci–Fiumicino", "Rome", "IT", "Europe/Rome"),
            ("MXP", "Milan Malpensa", "Milan", "IT", "Europe/Rome"),
            ("LIN", "Milan Linate", "Milan", "IT", "Europe/Rome"),
            ("VCE", "Venice Marco Polo", "Venice", "IT", "Europe/Rome"),
            ("NAP", "Naples International", "Naples", "IT", "Europe/Rome"),
            ("ATH", "Athens International", "Athens", "GR", "Europe/Athens"),
            ("JTR", "Santorini", "Santorini", "GR", "Europe/Athens"),
            ("JMK", "Mykonos", "Mykonos", "GR", "Europe/Athens"),
            // Africa
            ("JNB", "O. R. Tambo International", "Johannesburg", "ZA", "Africa/Johannesburg"),
            ("CPT", "Cape Town International", "Cape Town", "ZA", "Africa/Johannesburg"),
            ("NBO", "Jomo Kenyatta International", "Nairobi", "KE", "Africa/Nairobi"),
            ("ADD", "Addis Ababa Bole International", "Addis Ababa", "ET", "Africa/Addis_Ababa"),
            ("CMN", "Mohammed V International", "Casablanca", "MA", "Africa/Casablanca"),
            ("RAK", "Marrakesh Menara", "Marrakesh", "MA", "Africa/Casablanca"),
            ("MRU", "Sir Seewoosagur Ramgoolam International", "Mauritius", "MU", "Indian/Mauritius"),
            ("SEZ", "Seychelles International", "Mahé", "SC", "Indian/Mahe"),
            ("ZNZ", "Abeid Amani Karume International", "Zanzibar", "TZ", "Africa/Dar_es_Salaam"),
            // Americas
            ("JFK", "John F. Kennedy International", "New York", "US", "America/New_York"),
            ("EWR", "Newark Liberty International", "Newark", "US", "America/New_York"),
            ("LGA", "LaGuardia", "New York", "US", "America/New_York"),
            ("BOS", "Logan International", "Boston", "US", "America/New_York"),
            ("IAD", "Washington Dulles International", "Washington, D.C.", "US", "America/New_York"),
            ("DCA", "Ronald Reagan Washington National", "Washington, D.C.", "US", "America/New_York"),
            ("ATL", "Hartsfield–Jackson Atlanta International", "Atlanta", "US", "America/New_York"),
            ("MIA", "Miami International", "Miami", "US", "America/New_York"),
            ("MCO", "Orlando International", "Orlando", "US", "America/New_York"),
            ("ORD", "O'Hare International", "Chicago", "US", "America/Chicago"),
            ("DFW", "Dallas Fort Worth International", "Dallas", "US", "America/Chicago"),
            ("IAH", "George Bush Intercontinental", "Houston", "US", "America/Chicago"),
            ("DEN", "Denver International", "Denver", "US", "America/Denver"),
            ("PHX", "Phoenix Sky Harbor International", "Phoenix", "US", "America/Phoenix"),
            ("LAS", "Harry Reid International", "Las Vegas", "US", "America/Los_Angeles"),
            ("LAX", "Los Angeles International", "Los Angeles", "US", "America/Los_Angeles"),
            ("SFO", "San Francisco International", "San Francisco", "US", "America/Los_Angeles"),
            ("SJC", "San José Mineta International", "San Jose", "US", "America/Los_Angeles"),
            ("SEA", "Seattle–Tacoma International", "Seattle", "US", "America/Los_Angeles"),
            ("HNL", "Daniel K. Inouye International", "Honolulu", "US", "Pacific/Honolulu"),
            ("YYZ", "Toronto Pearson International", "Toronto", "CA", "America/Toronto"),
            ("YVR", "Vancouver International", "Vancouver", "CA", "America/Vancouver"),
            ("YUL", "Montréal–Trudeau International", "Montreal", "CA", "America/Toronto"),
            ("YYC", "Calgary International", "Calgary", "CA", "America/Edmonton"),
            ("MEX", "Mexico City International", "Mexico City", "MX", "America/Mexico_City"),
            ("CUN", "Cancún International", "Cancún", "MX", "America/Cancun"),
            ("GRU", "São Paulo/Guarulhos International", "São Paulo", "BR", "America/Sao_Paulo"),
            ("GIG", "Rio de Janeiro/Galeão International", "Rio de Janeiro", "BR", "America/Sao_Paulo"),
            ("EZE", "Ministro Pistarini International", "Buenos Aires", "AR", "America/Argentina/Buenos_Aires"),
            ("SCL", "Arturo Merino Benítez International", "Santiago", "CL", "America/Santiago"),
            ("LIM", "Jorge Chávez International", "Lima", "PE", "America/Lima"),
            ("BOG", "El Dorado International", "Bogotá", "CO", "America/Bogota")
        ]
        return Dictionary(uniqueKeysWithValues: rows.map { ($0.0, Airport(code: $0.0, name: $0.1, city: $0.2, country: $0.3, timeZone: $0.4)) })
    }()

    static let airlines: [String: Airline] = {
        let rows: [(String, String)] = [
            // India and South Asia
            ("AI", "Air India"), ("IX", "Air India Express"), ("6E", "IndiGo"), ("SG", "SpiceJet"),
            ("QP", "Akasa Air"), ("I5", "AIX Connect"), ("9I", "Alliance Air"), ("S5", "Star Air"),
            ("UK", "Vistara"), ("G8", "Go First"),
            ("UL", "SriLankan Airlines"), ("Q2", "Maldivian"), ("RA", "Nepal Airlines"),
            ("BG", "Biman Bangladesh Airlines"), ("BS", "US-Bangla Airlines"), ("KB", "Druk Air"),
            ("PK", "Pakistan International Airlines"),
            // Middle East
            ("EK", "Emirates"), ("EY", "Etihad Airways"), ("QR", "Qatar Airways"), ("FZ", "flydubai"),
            ("G9", "Air Arabia"), ("WY", "Oman Air"), ("GF", "Gulf Air"), ("KU", "Kuwait Airways"),
            ("SV", "Saudia"), ("XY", "flynas"), ("RJ", "Royal Jordanian"), ("LY", "El Al"),
            ("TK", "Turkish Airlines"), ("PC", "Pegasus Airlines"), ("MS", "EgyptAir"),
            // East and Southeast Asia
            ("SQ", "Singapore Airlines"), ("TR", "Scoot"), ("MH", "Malaysia Airlines"), ("AK", "AirAsia"),
            ("D7", "AirAsia X"), ("FD", "Thai AirAsia"), ("TG", "Thai Airways"), ("WE", "Thai Smile"),
            ("PG", "Bangkok Airways"), ("SL", "Thai Lion Air"), ("DD", "Nok Air"), ("VZ", "Thai Vietjet Air"),
            ("GA", "Garuda Indonesia"), ("JT", "Lion Air"), ("QZ", "Indonesia AirAsia"),
            ("VN", "Vietnam Airlines"), ("VJ", "Vietjet Air"), ("QH", "Bamboo Airways"),
            ("PR", "Philippine Airlines"), ("5J", "Cebu Pacific"),
            ("CX", "Cathay Pacific"), ("UO", "HK Express"), ("HX", "Hong Kong Airlines"),
            ("BR", "EVA Air"), ("CI", "China Airlines"), ("JX", "Starlux Airlines"),
            ("CA", "Air China"), ("MU", "China Eastern Airlines"), ("CZ", "China Southern Airlines"),
            ("HU", "Hainan Airlines"), ("3U", "Sichuan Airlines"), ("FM", "Shanghai Airlines"),
            ("JL", "Japan Airlines"), ("NH", "All Nippon Airways"), ("MM", "Peach Aviation"),
            ("GK", "Jetstar Japan"), ("BC", "Skymark Airlines"), ("ZG", "Zipair"),
            ("KE", "Korean Air"), ("OZ", "Asiana Airlines"), ("7C", "Jeju Air"), ("TW", "T'way Air"),
            ("LJ", "Jin Air"),
            // Oceania
            ("QF", "Qantas"), ("JQ", "Jetstar"), ("VA", "Virgin Australia"), ("NZ", "Air New Zealand"),
            ("FJ", "Fiji Airways"),
            // Europe
            ("BA", "British Airways"), ("VS", "Virgin Atlantic"), ("U2", "easyJet"), ("FR", "Ryanair"),
            ("EI", "Aer Lingus"), ("LS", "Jet2"), ("AF", "Air France"), ("KL", "KLM"),
            ("LH", "Lufthansa"), ("EW", "Eurowings"), ("DE", "Condor"), ("LX", "Swiss"),
            ("OS", "Austrian Airlines"), ("SN", "Brussels Airlines"), ("SK", "SAS"), ("AY", "Finnair"),
            ("DY", "Norwegian"), ("FI", "Icelandair"), ("IB", "Iberia"), ("VY", "Vueling"),
            ("UX", "Air Europa"), ("TP", "TAP Air Portugal"), ("AZ", "ITA Airways"), ("A3", "Aegean Airlines"),
            ("LO", "LOT Polish Airlines"), ("W6", "Wizz Air"), ("OK", "Czech Airlines"), ("BT", "airBaltic"),
            // Africa
            ("ET", "Ethiopian Airlines"), ("KQ", "Kenya Airways"), ("SA", "South African Airways"),
            ("AT", "Royal Air Maroc"), ("MK", "Air Mauritius"), ("HM", "Air Seychelles"),
            // Americas
            ("AA", "American Airlines"), ("DL", "Delta Air Lines"), ("UA", "United Airlines"),
            ("WN", "Southwest Airlines"), ("B6", "JetBlue"), ("AS", "Alaska Airlines"), ("NK", "Spirit Airlines"),
            ("F9", "Frontier Airlines"), ("HA", "Hawaiian Airlines"), ("AC", "Air Canada"), ("WS", "WestJet"),
            ("PD", "Porter Airlines"), ("AM", "Aeroméxico"), ("Y4", "Volaris"), ("LA", "LATAM Airlines"),
            ("AV", "Avianca"), ("CM", "Copa Airlines"), ("G3", "Gol"), ("AD", "Azul"), ("AR", "Aerolíneas Argentinas")
        ]
        return Dictionary(uniqueKeysWithValues: rows.map { ($0.0, Airline(code: $0.0, name: $0.1)) })
    }()
}
