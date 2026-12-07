import AppKit
import ToolsCore
import SwiftUI

/// The app's look: Liquid Glass with one teal accent, following the system light/dark setting.
/// Glass itself comes from the system (`glassEffect`, glass button styles, window material);
/// these are the tints, inks and quiet fills around it. Each token has a light and a dark value.
enum Theme {
    static let text = Color(nsColor: .toolsInk)
    static let secondaryText = Color(nsColor: .toolsInk2)
    static let accent = Color(nsColor: .toolsAccent)
    static let accentText = Color(light: 0x06665C, dark: 0x7CEBD9)
    static let onAccent = Color(light: 0xFFFFFF, dark: 0x04201C)
    /// Destructive actions and Expired.
    static let danger = Color(light: 0xA63A2C, dark: 0xFF9A85)
    /// Teal tint for Doing tiles and the selected row.
    static let tint = Color(light: 0x50D2BE, 0.30, dark: 0x4FE0C8, 0.18)
    /// Faint panes that hold tiles: lanes, the Docs list.
    static let lane = Color(light: 0xFFFFFF, 0.28, dark: 0xFFFFFF, 0.04)
    static let edge = Color(light: 0xFFFFFF, 0.55, dark: 0xFFFFFF, 0.07)
    /// Done tiles and Expired rows: quieter than glass.
    static let quietTile = Color(light: 0xFFFFFF, 0.32, dark: 0xFFFFFF, 0.045)
    /// Selected tab, count badges, hover.
    static let highlight = Color(light: 0xFFFFFF, 0.85, dark: 0xFFFFFF, 0.20)
    /// Recessed text fields.
    static let field = Color(light: 0xFFFFFF, 0.75, dark: 0x000000, 0.25)
    static let fieldEdge = Color(light: 0x1E3246, 0.12, dark: 0xFFFFFF, 0.08)
    static let ring = Color(light: 0x0F161D, 0.35, dark: 0xF2F5F8, 0.45)
}

extension NSColor {
    /// A colour that resolves per appearance, so AppKit views (the Markdown editor) adapt too.
    convenience init(light: UInt32, _ lightAlpha: CGFloat = 1, dark: UInt32, _ darkAlpha: CGFloat = 1) {
        self.init(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let (hex, alpha) = isDark ? (dark, darkAlpha) : (light, lightAlpha)
            return NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
        }
    }

    static let toolsInk = NSColor(light: 0x0F161D, dark: 0xF2F5F8)
    static let toolsInk2 = NSColor(light: 0x43505C, dark: 0xAEB8C3)
    static let toolsAccent = NSColor(light: 0x0A8F80, dark: 0x4FE0C8)
    static let toolsCode = NSColor(light: 0x0F161D, 0.06, dark: 0xFFFFFF, 0.08)
}

extension Color {
    init(light: UInt32, _ lightAlpha: CGFloat = 1, dark: UInt32, _ darkAlpha: CGFloat = 1) {
        self.init(nsColor: NSColor(light: light, lightAlpha, dark: dark, darkAlpha))
    }
}

extension Column {
    /// The status mark on a Card: an empty ring, a filled teal ring, a check.
    var symbol: String {
        switch self {
        case .todo: "circle"
        case .doing: "circle.inset.filled"
        case .done: "checkmark.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .todo: Theme.ring
        case .doing: Theme.accent
        case .done: Theme.secondaryText
        }
    }
}

extension View {
    /// A floating Liquid Glass tile: cards, rows, panels. `tint` colours the glass (Doing).
    func glassTile(radius: CGFloat = 18, tint: Color? = nil, interactive: Bool = false) -> some View {
        glassEffect(.regular.tint(tint).interactive(interactive), in: .rect(cornerRadius: radius))
    }

    /// A faint pane that holds tiles: a lane, the Docs list. Glass cannot sample glass, so panes are a plain fill.
    func lane(radius: CGFloat = 24, highlighted: Bool = false) -> some View {
        background(Theme.lane, in: .rect(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(highlighted ? Theme.accent : Theme.edge, lineWidth: highlighted ? 1.5 : 1))
    }

    /// A quieter tile than glass, for finished or Expired things.
    func quietTile(radius: CGFloat = 18) -> some View {
        background(Theme.quietTile, in: .rect(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(Theme.edge))
    }

    /// Small, bold, secondary: section labels.
    func sectionLabel() -> some View {
        font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.secondaryText)
    }
}

/// A recessed capsule text field with an optional leading icon; its edge turns teal while focused.
struct ThemedField: View {
    let placeholder: String
    @Binding var text: String
    var icon: String?
    var axis: Axis = .horizontal
    var monospaced = false
    var onSubmit: () -> Void = {}
    @FocusState private var focused: Bool

    var body: some View {
        // Multi-line fields grow, so they get a rounded rectangle instead of a capsule.
        let shape = RoundedRectangle(cornerRadius: axis == .vertical ? 16 : 18)
        HStack(alignment: axis == .vertical ? .top : .center, spacing: 9) {
            if let icon {
                Image(systemName: icon).foregroundStyle(Theme.accentText).font(.system(size: 12, weight: .semibold))
            }
            TextField(placeholder, text: $text, axis: axis)
                .textFieldStyle(.plain)
                .font(monospaced ? .system(size: 13, design: .monospaced) : .system(size: 13))
                .foregroundStyle(Theme.text)
                .focused($focused)
                .onSubmit(onSubmit)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(Theme.field, in: shape)
        .overlay(shape.strokeBorder(focused ? Theme.accent : Theme.fieldEdge, lineWidth: focused ? 1.5 : 1))
        .animation(.easeOut(duration: 0.12), value: focused)
    }
}

/// Round icon-only button that lights up on hover: open, delete, copy on rows and cards.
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
                .frame(width: 28, height: 28)
                .foregroundStyle(hovering ? (danger ? Theme.danger : Theme.text) : Theme.secondaryText)
                .background(hovering ? Theme.highlight : .clear, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(help)
        .accessibilityLabel(help)
    }
}

/// Centered glass disc with an icon, and a title: an empty list or nothing selected.
struct EmptyState: View {
    let title: String
    let systemImage: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 20, weight: .regular))
                .foregroundStyle(Theme.secondaryText)
                .frame(width: 52, height: 52)
                .glassEffect(in: .circle)
            Text(title).font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
