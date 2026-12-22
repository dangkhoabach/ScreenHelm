import SwiftUI

extension View {
    /// A panel of the page: rounded, with a hairline around it.
    func card(cornerRadius: CGFloat = 16) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return background(Theme.card, in: shape).overlay(shape.strokeBorder(Theme.line))
    }

    /// Liquid Glass on macOS 26 and later, the bordered button before it.
    @ViewBuilder
    func glassButton() -> some View {
        if #available(macOS 26.0, *) {
            // The page's tint would fill the glass in.
            buttonStyle(.glass).tint(nil as Color?).buttonBorderShape(.capsule)
        } else {
            buttonStyle(.bordered)
        }
    }

    /// A page made of the system's grouped form, on the app's own background.
    func formPage() -> some View {
        formStyle(.grouped).scrollContentBackground(.hidden).background(Theme.page)
    }
}

/// The one main button of a page, in the toolbar. It is drawn here because it
/// is a menu, and a toolbar shows a menu without its prominent style.
struct MainToolbarItem<Content: View>: ToolbarContent {
    @ViewBuilder let content: Content

    var body: some ToolbarContent {
        if #available(macOS 26.0, *) {
            item.sharedBackgroundVisibility(.hidden)
        } else {
            item
        }
    }

    private var item: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            content.menuStyle(.button).buttonStyle(MainButtonStyle()).menuIndicator(.hidden)
        }
    }
}

struct MainButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(.titleAndIcon)
            .fontWeight(.medium)
            .foregroundStyle(Theme.onAccent)
            .padding(.horizontal, 14)
            .frame(height: 32)
            .background(Theme.accent, in: Capsule())
            .opacity(!isEnabled ? 0.45 : configuration.isPressed ? 0.8 : 1)
            .contentShape(Capsule())
    }
}

/// The system's switch in the accent. Set on the switches alone: as the
/// tint of the whole window it would also color the text of every menu, too
/// light to read on white.
struct AccentSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Toggle(configuration).toggleStyle(.switch).controlSize(.mini).tint(Theme.accent)
    }
}

extension ToggleStyle where Self == AccentSwitchStyle {
    static var accentSwitch: AccentSwitchStyle { AccentSwitchStyle() }
}

/// A card's heading.
struct CardTitle: View {
    let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) { self.title = title }

    var body: some View {
        Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
    }
}

/// One setting of a card: its name, then its control. The name is only for
/// the eye; the control carries the same one for VoiceOver.
struct CardRow<Control: View>: View {
    let title: LocalizedStringKey
    var detail: LocalizedStringKey?
    var isLast = false
    @ViewBuilder let control: Control

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.text)
                if let detail { Text(detail).font(.system(size: 12)).foregroundStyle(Theme.faintText) }
            }
            .accessibilityHidden(true)
            Spacer(minLength: 8)
            control
        }
        .frame(minHeight: 48)
        .overlay(alignment: .bottom) { if !isLast { Rectangle().fill(Theme.line).frame(height: 1) } }
    }
}

/// A small label with a state or a fact.
struct Badge: View {
    let title: Text
    var systemImage: String?
    var color = Theme.softText
    var background = Theme.inset

    var body: some View {
        HStack(spacing: 5) {
            if let systemImage { Image(systemName: systemImage).font(.system(size: 9, weight: .bold)) }
            title
        }
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(color)
        .lineLimit(1)
        .padding(.horizontal, 8)
        .frame(height: 21)
        .background(background, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}

/// Lays its views out in rows, each row centered, going on to the next when one is full.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6
    var alignment: HorizontalAlignment = .center

    private func rows(_ subviews: Subviews, width: CGFloat) -> [(indices: [Int], size: CGSize)] {
        var rows: [(indices: [Int], size: CGSize)] = []
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            if let last = rows.last, last.size.width + spacing + size.width <= width {
                rows[rows.count - 1].indices.append(index)
                rows[rows.count - 1].size = CGSize(width: last.size.width + spacing + size.width, height: max(last.size.height, size.height))
            } else {
                rows.append(([index], size))
            }
        }
        return rows
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(subviews, width: proposal.width ?? .infinity)
        let height = rows.map(\.size.height).reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: proposal.width ?? rows.map(\.size.width).max() ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(subviews, width: bounds.width) {
            var x = alignment == .leading ? bounds.minX : bounds.minX + max(0, (bounds.width - row.size.width) / 2)
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                let fitted = CGSize(width: min(size.width, bounds.width), height: size.height)
                subviews[index].place(at: CGPoint(x: x, y: y + (row.size.height - size.height) / 2), proposal: ProposedViewSize(fitted))
                x += fitted.width + spacing
            }
            y += row.size.height + spacing
        }
    }
}
