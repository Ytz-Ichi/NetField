import SwiftUI

struct DashboardView: View {
    @State private var viewModel = DashboardViewModel()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    overviewCard
                    pathFlagsCard
                    cellularCard
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Dashboard")
            .toolbar {
                Button {
                    viewModel.refreshCellular()
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
            }
        }
        .onAppear {
            viewModel.start()
        }
        .onDisappear {
            viewModel.stop()
        }
    }

    private var overviewCard: some View {
        InfoCard(title: "Network", systemImage: "network") {
            VStack(spacing: 12) {
                HStack {
                    StatusBadge(
                        title: viewModel.networkSnapshot.status.title,
                        tone: viewModel.networkSnapshot.isOnline ? .green : .red
                    )

                    Spacer()

                    Text(viewModel.networkSnapshot.primaryInterface.title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                }

                Divider()

                KeyValueRow(title: "Primary interface", value: viewModel.networkSnapshot.primaryInterface.title)
                KeyValueRow(title: "Active interfaces", value: viewModel.networkSnapshot.activeInterfaceSummary)
                KeyValueRow(title: "Updated", value: viewModel.networkSnapshot.capturedAt.formatted(date: .omitted, time: .standard))
            }
        }
    }

    private var pathFlagsCard: some View {
        InfoCard(title: "Path Flags", systemImage: "point.3.connected.trianglepath.dotted") {
            VStack(spacing: 0) {
                KeyValueRow(title: "Expensive", value: yesNo(viewModel.networkSnapshot.isExpensive))
                Divider()
                KeyValueRow(title: "Low Data Mode", value: yesNo(viewModel.networkSnapshot.isConstrained))
                Divider()
                KeyValueRow(title: "IPv4", value: supported(viewModel.networkSnapshot.supportsIPv4))
                Divider()
                KeyValueRow(title: "IPv6", value: supported(viewModel.networkSnapshot.supportsIPv6))
                Divider()
                KeyValueRow(title: "DNS", value: supported(viewModel.networkSnapshot.supportsDNS))
            }
        }
    }

    private var cellularCard: some View {
        InfoCard(
            title: "Cellular Estimate",
            systemImage: "antenna.radiowaves.left.and.right",
            subtitle: "Radio access technology is best-effort and can be unavailable on simulator or Wi-Fi-only devices."
        ) {
            VStack(spacing: 0) {
                KeyValueRow(title: "LTE / 5G estimate", value: viewModel.cellularSnapshot.generationSummary)
                Divider()
                KeyValueRow(title: "Data service", value: viewModel.cellularSnapshot.dataServiceIdentifier ?? "Unknown")
                Divider()
                KeyValueRow(title: "Services", value: serviceCountText(viewModel.cellularSnapshot.services.count))
            }
        }
    }

    private func yesNo(_ value: Bool) -> String {
        value ? "Yes" : "No"
    }

    private func supported(_ value: Bool) -> String {
        value ? "Supported" : "Not supported"
    }

    private func serviceCountText(_ count: Int) -> String {
        count == 0 ? "Unknown" : "\(count)"
    }
}

#Preview {
    DashboardView()
}
