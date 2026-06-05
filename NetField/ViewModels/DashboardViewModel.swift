import Foundation
import Observation

@MainActor
@Observable
final class DashboardViewModel {
    var networkSnapshot = NetworkSnapshot.unknown
    var cellularSnapshot = CellularSnapshot.empty
    var isMonitoring = false

    @ObservationIgnored private let networkService: NetworkPathMonitorService
    @ObservationIgnored private let cellularService: CellularInfoService
    @ObservationIgnored private var networkTask: Task<Void, Never>?
    @ObservationIgnored private var cellularTask: Task<Void, Never>?

    init(
        networkService: NetworkPathMonitorService = NetworkPathMonitorService(),
        cellularService: CellularInfoService = CellularInfoService()
    ) {
        self.networkService = networkService
        self.cellularService = cellularService
    }

    func start() {
        guard networkTask == nil else {
            refreshCellular()
            return
        }

        isMonitoring = true
        refreshCellular()

        networkTask = Task { @MainActor [weak self] in
            guard let self else { return }

            for await snapshot in self.networkService.snapshots() {
                if Task.isCancelled { break }
                self.networkSnapshot = snapshot
            }
        }

        cellularTask = Task { @MainActor [weak self] in
            guard let self else { return }

            for await snapshot in self.cellularService.snapshots() {
                if Task.isCancelled { break }
                self.cellularSnapshot = snapshot
            }
        }
    }

    func stop() {
        networkTask?.cancel()
        cellularTask?.cancel()
        networkTask = nil
        cellularTask = nil
        networkService.stop()
        cellularService.stopUpdates()
        isMonitoring = false
    }

    func refreshCellular() {
        cellularSnapshot = cellularService.currentSnapshot()
    }
}
