import SwiftUI

struct CellularView: View {
    @State private var viewModel = CellularViewModel()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    summaryCard

                    if viewModel.snapshot.services.isEmpty {
                        unavailableCard
                    } else {
                        ForEach(viewModel.snapshot.services) { service in
                            serviceCard(service)
                        }
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Cellular")
            .toolbar {
                Button {
                    viewModel.refresh()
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

    private var summaryCard: some View {
        InfoCard(title: "Overview", systemImage: "simcard") {
            VStack(spacing: 0) {
                KeyValueRow(title: "LTE / 5G estimate", value: viewModel.snapshot.generationSummary)
                Divider()
                KeyValueRow(title: "Data service", value: viewModel.snapshot.dataServiceIdentifier ?? "Unknown")
                Divider()
                KeyValueRow(title: "Service count", value: serviceCountText(viewModel.snapshot.services.count))
                Divider()
                KeyValueRow(title: "Updated", value: viewModel.snapshot.capturedAt.formatted(date: .omitted, time: .standard))
            }
        }
    }

    private var unavailableCard: some View {
        InfoCard(
            title: "Cellular Services",
            systemImage: "exclamationmark.triangle",
            subtitle: "No cellular service information is available. This is expected on simulator, Wi-Fi-only devices, or devices without an active SIM/eSIM."
        ) {
            Text("Unknown")
                .font(.title3.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(.secondary)
        }
    }

    private func serviceCard(_ service: CellularServiceInfo) -> some View {
        InfoCard(title: "SIM / eSIM Service", systemImage: "simcard.2") {
            VStack(spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(service.serviceIdentifier)
                        .font(.subheadline.monospaced())
                        .foregroundStyle(.primary)
                        .textSelection(.enabled)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)

                    Spacer(minLength: 8)

                    if service.isDataService {
                        StatusBadge(title: "Data", tone: .blue)
                    }
                }

                Divider()

                VStack(spacing: 0) {
                    KeyValueRow(title: "Radio technology", value: service.radioAccessTechnologyName)
                    Divider()
                    KeyValueRow(title: "LTE / 5G estimate", value: service.generation.title)
                    Divider()
                    KeyValueRow(title: "Raw RAT", value: service.rawRadioAccessTechnology ?? "Unknown")
                    Divider()
                    KeyValueRow(title: "Carrier", value: service.carrierName ?? "Unknown")
                    Divider()
                    KeyValueRow(title: "MCC", value: service.mobileCountryCode ?? "Unknown")
                    Divider()
                    KeyValueRow(title: "MNC", value: service.mobileNetworkCode ?? "Unknown")
                    Divider()
                    KeyValueRow(title: "ISO country", value: service.isoCountryCode ?? "Unknown")
                }
            }
        }
    }

    private func serviceCountText(_ count: Int) -> String {
        count == 0 ? "Unknown" : "\(count)"
    }
}

#Preview {
    CellularView()
}
