import SwiftUI

/// The pages in two groups, with Settings pinned below a line. Drawn by the
/// app rather than a system list, whose selection is a solid fill of the
/// accent, too light under white text. The arrow keys move through it.
struct Sidebar: View {
    @Binding var selection: SidebarSection
    private let manager = DisplayManager.shared
    private let virtual = VirtualScreenController.shared

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(SidebarSection.screens, id: \.self) { row($0) }
                    Text("Control").font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.faintText)
                        .padding(.horizontal, 10).padding(.top, 14).padding(.bottom, 2)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(SidebarSection.control, id: \.self) { row($0) }
                }
                .padding(.horizontal, 10)
                .padding(.top, 6)
            }
            Rectangle().fill(Theme.line).frame(height: 1).padding(.horizontal, 10)
            row(.settings).padding(.horizontal, 10).padding(.vertical, 8)
        }
        .focusable()
        .focusEffectDisabled()
        .onMoveCommand { direction in
            let pages = SidebarSection.allCases
            guard let index = pages.firstIndex(of: selection) else { return }
            if direction == .up, index > 0 { selection = pages[index - 1] }
            if direction == .down, index < pages.count - 1 { selection = pages[index + 1] }
        }
    }

    /// How many there are of what the page is about.
    private func count(_ page: SidebarSection) -> Int? {
        switch page {
        case .displays: manager.displays.count
        case .virtualScreens: virtual.screens.isEmpty ? nil : virtual.screens.count
        default: nil
        }
    }

    private func row(_ page: SidebarSection) -> some View {
        SidebarRow(page: page, count: count(page), isSelected: page == selection) { selection = page }
    }
}

private struct SidebarRow: View {
    let page: SidebarSection
    let count: Int?
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: page.systemImage).font(.system(size: 14)).frame(width: 18)
                    .foregroundStyle(isSelected ? Theme.accentText : Theme.faintText)
                Text(page.title).font(.system(size: 13, weight: isSelected ? .semibold : .regular)).lineLimit(1)
                    .foregroundStyle(isSelected ? Theme.text : Theme.softText)
                Spacer(minLength: 0)
                if let count {
                    Text(verbatim: "\(count)").font(.system(size: 11.5)).monospacedDigit().foregroundStyle(Theme.faintText)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .contentShape(Rectangle())
            .background(isSelected ? Theme.accentWash : isHovered ? Theme.text.opacity(0.06) : .clear,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
