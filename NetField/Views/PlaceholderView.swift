import SwiftUI

struct PlaceholderView: View {
    let title: String
    let systemImage: String
    let message: String

    var body: some View {
        NavigationStack {
            ContentUnavailableView(title, systemImage: systemImage, description: Text(message))
                .navigationTitle(title)
        }
    }
}

#Preview {
    PlaceholderView(
        title: "Speed",
        systemImage: "speedometer",
        message: "Speed Test will be implemented after Phase 1."
    )
}
