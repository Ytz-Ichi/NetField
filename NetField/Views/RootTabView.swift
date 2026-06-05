import SwiftUI

struct RootTabView: View {
    var body: some View {
        TabView {
            DashboardView()
                .tabItem {
                    Label("Dashboard", systemImage: "rectangle.grid.2x2")
                }

            CellularView()
                .tabItem {
                    Label("Cellular", systemImage: "antenna.radiowaves.left.and.right")
                }

            PlaceholderView(
                title: "Speed",
                systemImage: "speedometer",
                message: "Speed Test will be implemented after Phase 1."
            )
            .tabItem {
                Label("Speed", systemImage: "speedometer")
            }

            PlaceholderView(
                title: "Latency",
                systemImage: "timer",
                message: "Latency measurement will be implemented after Phase 1."
            )
            .tabItem {
                Label("Latency", systemImage: "timer")
            }

            PlaceholderView(
                title: "LAN",
                systemImage: "network",
                message: "LAN Scan will be implemented after Phase 1."
            )
            .tabItem {
                Label("LAN", systemImage: "network")
            }

            PlaceholderView(
                title: "History",
                systemImage: "clock.arrow.circlepath",
                message: "Measurement history will be implemented after Phase 1."
            )
            .tabItem {
                Label("History", systemImage: "clock.arrow.circlepath")
            }

            PlaceholderView(
                title: "Settings",
                systemImage: "gearshape",
                message: "Settings and export options will be implemented after Phase 1."
            )
            .tabItem {
                Label("Settings", systemImage: "gearshape")
            }
        }
    }
}

#Preview {
    RootTabView()
}
