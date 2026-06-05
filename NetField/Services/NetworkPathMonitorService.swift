import Foundation
import Network

final class NetworkPathMonitorService {
    private let queue = DispatchQueue(label: "netfield.network-path-monitor")
    private var monitor: NWPathMonitor?
    private var continuation: AsyncStream<NetworkSnapshot>.Continuation?
    private var lastSnapshot = NetworkSnapshot.unknown

    deinit {
        stop()
    }

    func snapshots() -> AsyncStream<NetworkSnapshot> {
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            self.continuation = continuation
            continuation.yield(self.lastSnapshot)

            continuation.onTermination = { [weak self] _ in
                self?.stop()
            }

            self.start()
        }
    }

    func stop() {
        monitor?.cancel()
        monitor = nil
        continuation = nil
    }

    private func start() {
        guard monitor == nil else { return }

        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            let snapshot = Self.makeSnapshot(from: path)
            self?.lastSnapshot = snapshot
            self?.continuation?.yield(snapshot)
        }

        self.monitor = monitor
        monitor.start(queue: queue)
    }

    private static func makeSnapshot(from path: NWPath) -> NetworkSnapshot {
        let activeInterfaces = activeInterfaceKinds(for: path)

        return NetworkSnapshot(
            capturedAt: Date(),
            status: status(from: path.status),
            primaryInterface: primaryInterface(from: activeInterfaces),
            activeInterfaces: activeInterfaces,
            isExpensive: path.isExpensive,
            isConstrained: path.isConstrained,
            supportsIPv4: path.supportsIPv4,
            supportsIPv6: path.supportsIPv6,
            supportsDNS: path.supportsDNS
        )
    }

    private static func status(from status: NWPath.Status) -> NetworkStatus {
        switch status {
        case .satisfied:
            return .online
        case .requiresConnection:
            return .requiresConnection
        case .unsatisfied:
            return .offline
        @unknown default:
            return .unknown
        }
    }

    private static func activeInterfaceKinds(for path: NWPath) -> [NetworkInterfaceKind] {
        var kinds: [NetworkInterfaceKind] = []

        if path.usesInterfaceType(.wifi) {
            kinds.append(.wifi)
        }

        if path.usesInterfaceType(.wiredEthernet) {
            kinds.append(.wired)
        }

        if path.usesInterfaceType(.cellular) {
            kinds.append(.cellular)
        }

        if path.usesInterfaceType(.other) {
            kinds.append(.other)
        }

        return kinds
    }

    private static func primaryInterface(from activeInterfaces: [NetworkInterfaceKind]) -> NetworkInterfaceKind {
        for preferred in [NetworkInterfaceKind.wifi, .wired, .cellular, .other] {
            if activeInterfaces.contains(preferred) {
                return preferred
            }
        }

        return .unknown
    }
}
