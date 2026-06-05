import SwiftUI

enum StatusBadgeTone {
    case green
    case red
    case orange
    case blue
    case gray

    var foreground: Color {
        switch self {
        case .green:
            .green
        case .red:
            .red
        case .orange:
            .orange
        case .blue:
            .blue
        case .gray:
            .secondary
        }
    }

    var background: Color {
        foreground.opacity(0.14)
    }
}

struct StatusBadge: View {
    let title: String
    let tone: StatusBadgeTone

    var body: some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .foregroundStyle(tone.foreground)
            .background(tone.background)
            .clipShape(Capsule())
            .accessibilityLabel(title)
    }
}
