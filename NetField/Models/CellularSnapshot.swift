import CoreTelephony
import Foundation

enum CellularGeneration: String, Codable, Sendable {
    case twoG
    case threeG
    case lte
    case fiveGNSA
    case fiveGNRPossiblySA
    case unknown

    var title: String {
        switch self {
        case .twoG:
            "2G"
        case .threeG:
            "3G"
        case .lte:
            "LTE"
        case .fiveGNSA:
            "5G NSA"
        case .fiveGNRPossiblySA:
            "5G NR / possibly SA"
        case .unknown:
            "Unknown"
        }
    }

    static func classify(radioAccessTechnology rawValue: String?) -> CellularGeneration {
        guard let rawValue else { return .unknown }

        switch rawValue {
        case CTRadioAccessTechnologyGPRS,
            CTRadioAccessTechnologyEdge,
            CTRadioAccessTechnologyCDMA1x:
            return .twoG

        case CTRadioAccessTechnologyWCDMA,
            CTRadioAccessTechnologyHSDPA,
            CTRadioAccessTechnologyHSUPA,
            CTRadioAccessTechnologyCDMAEVDORev0,
            CTRadioAccessTechnologyCDMAEVDORevA,
            CTRadioAccessTechnologyCDMAEVDORevB,
            CTRadioAccessTechnologyeHRPD:
            return .threeG

        case CTRadioAccessTechnologyLTE:
            return .lte

        case CTRadioAccessTechnologyNRNSA:
            return .fiveGNSA

        case CTRadioAccessTechnologyNR:
            return .fiveGNRPossiblySA

        default:
            return .unknown
        }
    }

    static func radioAccessTechnologyName(for rawValue: String?) -> String {
        guard let rawValue else { return "Unknown" }

        switch rawValue {
        case CTRadioAccessTechnologyGPRS:
            return "GPRS"
        case CTRadioAccessTechnologyEdge:
            return "EDGE"
        case CTRadioAccessTechnologyWCDMA:
            return "WCDMA"
        case CTRadioAccessTechnologyHSDPA:
            return "HSDPA"
        case CTRadioAccessTechnologyHSUPA:
            return "HSUPA"
        case CTRadioAccessTechnologyCDMA1x:
            return "CDMA 1x"
        case CTRadioAccessTechnologyCDMAEVDORev0:
            return "CDMA EV-DO Rev.0"
        case CTRadioAccessTechnologyCDMAEVDORevA:
            return "CDMA EV-DO Rev.A"
        case CTRadioAccessTechnologyCDMAEVDORevB:
            return "CDMA EV-DO Rev.B"
        case CTRadioAccessTechnologyeHRPD:
            return "eHRPD"
        case CTRadioAccessTechnologyLTE:
            return "LTE"
        case CTRadioAccessTechnologyNRNSA:
            return "NR NSA"
        case CTRadioAccessTechnologyNR:
            return "NR"
        default:
            return rawValue
        }
    }
}

struct CellularServiceInfo: Identifiable, Equatable, Sendable {
    let serviceIdentifier: String
    let rawRadioAccessTechnology: String?
    let radioAccessTechnologyName: String
    let generation: CellularGeneration
    let isDataService: Bool
    let carrierName: String?
    let mobileCountryCode: String?
    let mobileNetworkCode: String?
    let isoCountryCode: String?

    var id: String { serviceIdentifier }
}

struct CellularSnapshot: Equatable, Sendable {
    let capturedAt: Date
    let dataServiceIdentifier: String?
    let services: [CellularServiceInfo]

    var dataService: CellularServiceInfo? {
        guard let dataServiceIdentifier else { return nil }
        return services.first { $0.serviceIdentifier == dataServiceIdentifier }
    }

    var preferredGeneration: CellularGeneration {
        if let dataService, dataService.generation != .unknown {
            return dataService.generation
        }

        return services.first { $0.generation != .unknown }?.generation ?? .unknown
    }

    var generationSummary: String {
        preferredGeneration.title
    }

    static let empty = CellularSnapshot(
        capturedAt: Date(),
        dataServiceIdentifier: nil,
        services: []
    )
}
