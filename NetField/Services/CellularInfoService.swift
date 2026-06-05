import CoreTelephony
import Foundation

final class CellularInfoService {
    private let networkInfo = CTTelephonyNetworkInfo()
    private var continuation: AsyncStream<CellularSnapshot>.Continuation?

    deinit {
        stopUpdates()
    }

    func currentSnapshot() -> CellularSnapshot {
        let radioAccessTechnologyByService = networkInfo.serviceCurrentRadioAccessTechnology ?? [:]
        let dataServiceIdentifier = normalized(networkInfo.dataServiceIdentifier)
        let providersByService = networkInfo.serviceSubscriberCellularProviders ?? [:]

        var serviceIdentifiers = Set<String>()
        serviceIdentifiers.formUnion(radioAccessTechnologyByService.keys)
        serviceIdentifiers.formUnion(providersByService.keys)

        if let dataServiceIdentifier {
            serviceIdentifiers.insert(dataServiceIdentifier)
        }

        let services = serviceIdentifiers.sorted().map { serviceIdentifier in
            let rawRadioAccessTechnology = normalized(radioAccessTechnologyByService[serviceIdentifier])
            let provider = providersByService[serviceIdentifier]

            return CellularServiceInfo(
                serviceIdentifier: serviceIdentifier,
                rawRadioAccessTechnology: rawRadioAccessTechnology,
                radioAccessTechnologyName: CellularGeneration.radioAccessTechnologyName(for: rawRadioAccessTechnology),
                generation: CellularGeneration.classify(radioAccessTechnology: rawRadioAccessTechnology),
                isDataService: dataServiceIdentifier == serviceIdentifier,
                carrierName: normalized(provider?.carrierName),
                mobileCountryCode: normalized(provider?.mobileCountryCode),
                mobileNetworkCode: normalized(provider?.mobileNetworkCode),
                isoCountryCode: normalized(provider?.isoCountryCode)
            )
        }

        return CellularSnapshot(
            capturedAt: Date(),
            dataServiceIdentifier: dataServiceIdentifier,
            services: services
        )
    }

    func snapshots() -> AsyncStream<CellularSnapshot> {
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            self.continuation = continuation
            continuation.yield(self.currentSnapshot())

            self.networkInfo.serviceCurrentRadioAccessTechnologyDidUpdateNotifier = { [weak self] _ in
                guard let self else { return }
                self.continuation?.yield(self.currentSnapshot())
            }

            continuation.onTermination = { [weak self] _ in
                self?.stopUpdates()
            }
        }
    }

    func stopUpdates() {
        networkInfo.serviceCurrentRadioAccessTechnologyDidUpdateNotifier = nil
        continuation = nil
    }

    private func normalized(_ value: String?) -> String? {
        guard let value else { return nil }

        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != "--" else { return nil }
        return trimmed
    }
}
