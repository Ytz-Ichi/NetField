import Foundation
import Observation

@MainActor
@Observable
final class CellularViewModel {
    var snapshot = CellularSnapshot.empty
    var isUpdating = false

    @ObservationIgnored private let cellularService: CellularInfoService
    @ObservationIgnored private var updatesTask: Task<Void, Never>?

    init(cellularService: CellularInfoService = CellularInfoService()) {
        self.cellularService = cellularService
    }

    func start() {
        guard updatesTask == nil else {
            refresh()
            return
        }

        isUpdating = true
        refresh()

        updatesTask = Task { @MainActor [weak self] in
            guard let self else { return }

            for await snapshot in self.cellularService.snapshots() {
                if Task.isCancelled { break }
                self.snapshot = snapshot
            }
        }
    }

    func refresh() {
        snapshot = cellularService.currentSnapshot()
    }

    func stop() {
        updatesTask?.cancel()
        updatesTask = nil
        cellularService.stopUpdates()
        isUpdating = false
    }
}
