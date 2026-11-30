import MenuBoardCore
import SwiftUI

/// The app's look: a dark, Raycast/Linear-style palette with one violet accent. Views use these instead of system colors.
enum Theme {
    static let background = Color(hex: 0x0E0F12)
    static let surface = Color(hex: 0x17181C)
    static let surfaceRaised = Color(hex: 0x1E2025)
    static let border = Color.white.opacity(0.07)
    static let text = Color(hex: 0xE8E9ED)
    static let secondaryText = Color(hex: 0x8A8F98)
    static let accent = Color(hex: 0x8B5CF6)
    static let danger = Color(hex: 0xF0616D)
    static let radius: CGFloat = 10
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

extension Column {
    var color: Color {
        switch self {
        case .todo: Theme.secondaryText
        case .doing: Color(hex: 0xF5A524)
        case .done: Color(hex: 0x3FB950)
        }
    }
}

extension View {
    /// A rounded, bordered panel on the surface color: cards, rows, columns.
    func surface(_ fill: Color = Theme.surface, radius: CGFloat = Theme.radius) -> some View {
        background(fill, in: RoundedRectangle(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(Theme.border))
    }

    /// Uppercase, tracked, small: column and section labels.
    func sectionLabel() -> some View {
        font(.system(size: 11, weight: .semibold)).tracking(0.8).foregroundStyle(Theme.secondaryText)
    }
}

/// A borderless text field on a raised surface, with an optional leading icon; the border turns violet while focused.
struct ThemedField: View {
    let placeholder: String
    @Binding var text: String
    var icon: String?
    var axis: Axis = .horizontal
    var monospaced = false
    var onSubmit: () -> Void = {}
    @FocusState private var focused: Bool

    var body: some View {
        HStack(alignment: axis == .vertical ? .top : .center, spacing: 8) {
            if let icon {
                Image(systemName: icon).foregroundStyle(Theme.secondaryText).font(.system(size: 12))
            }
            TextField(placeholder, text: $text, axis: axis)
                .textFieldStyle(.plain)
                .font(monospaced ? .system(size: 13, design: .monospaced) : .system(size: 13))
                .foregroundStyle(Theme.text)
                .focused($focused)
                .onSubmit(onSubmit)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(focused ? Theme.accent.opacity(0.7) : Theme.border))
        .animation(.easeOut(duration: 0.12), value: focused)
    }
}

/// Filled violet button for the main action of a view.
struct AccentButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Theme.accent.opacity(configuration.isPressed ? 0.75 : 1), in: RoundedRectangle(cornerRadius: 8))
            .opacity(enabled ? 1 : 0.4)
    }
}

/// Quiet button on the raised surface; `danger` tints the label red.
struct GhostButtonStyle: ButtonStyle {
    var danger = false
    @Environment(\.isEnabled) private var enabled
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(danger ? Theme.danger : Theme.text)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(hovering || configuration.isPressed ? Theme.surfaceRaised : .clear, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.border))
            .opacity(enabled ? 1 : 0.4)
            .onHover { hovering = $0 }
    }
}

/// Icon-only button that lights up on hover: open, delete, copy on rows and cards.
struct IconButton: View {
    let systemImage: String
    let help: String
    var danger = false
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .medium))
                .frame(width: 24, height: 24)
                .foregroundStyle(hovering ? (danger ? Theme.danger : Theme.text) : Theme.secondaryText)
                .background(hovering ? Theme.surfaceRaised : .clear, in: RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(help)
        .accessibilityLabel(help)
    }
}
