import Foundation

enum NetworkStatus: String, Codable, Sendable {
    case online
    case offline
    case requiresConnection
    case unknown

    var title: String {
        switch self {
        case .online:
            "Online"
        case .offline:
            "Offline"
        case .requiresConnection:
            "Offline"
        case .unknown:
            "Unknown"
        }
    }
}

enum NetworkInterfaceKind: String, Codable, Sendable, CaseIterable, Identifiable {
    case wifi
    case cellular
    case wired
    case other
    case unknown

    var id: String { rawValue }

    var title: String {
        switch self {
        case .wifi:
            "Wi-Fi"
        case .cellular:
            "Cellular"
        case .wired:
            "Wired"
        case .other:
            "Other"
        case .unknown:
            "Unknown"
        }
    }
}

struct NetworkSnapshot: Equatable, Sendable {
    let capturedAt: Date
    let status: NetworkStatus
    let primaryInterface: NetworkInterfaceKind
    let activeInterfaces: [NetworkInterfaceKind]
    let isExpensive: Bool
    let isConstrained: Bool
    let supportsIPv4: Bool
    let supportsIPv6: Bool
    let supportsDNS: Bool

    var isOnline: Bool {
        status == .online
    }

    var activeInterfaceSummary: String {
        guard !activeInterfaces.isEmpty else { return "Unknown" }
        return activeInterfaces.map(\.title).joined(separator: ", ")
    }

    static let unknown = NetworkSnapshot(
        capturedAt: Date(),
        status: .unknown,
        primaryInterface: .unknown,
        activeInterfaces: [],
        isExpensive: false,
        isConstrained: false,
        supportsIPv4: false,
        supportsIPv6: false,
        supportsDNS: false
    )
}
