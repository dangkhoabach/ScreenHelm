import SwiftUI

/// The menu bar panel: a header, one card per display with the controls
/// reached every day, and a footer with the app-level actions. As tall as
/// what it shows, up to `maximumHeight`, past which the displays scroll.
struct MenuBarPanelView: View {
    static let width: CGFloat = 360
    static let maximumHeight: CGFloat = 640

    @AppStorage("languagePreference") private var languageRaw = AppLocale.systemDefault.rawValue

    var body: some View {
        // The panel is not part of a SwiftUI scene, so the in-app language is
        // applied here rather than inherited.
        MenuBarPanelContent()
            .environment(\.locale, (AppLocale(rawValue: languageRaw) ?? .systemDefault).locale)
            .frame(width: Self.width)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                StatusBarController.shared.fitPanel(height: height)
            }
            .frame(maxHeight: .infinity, alignment: .top)
    }
}

/// How tall the panel may be on the screen it opens on, under the menu bar.
@MainActor
@Observable
final class PanelRoom {
    static let shared = PanelRoom()
    var height = MenuBarPanelView.maximumHeight
}

private struct MenuBarPanelContent: View {
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(verbatim: "ScreenHelm").font(.system(size: 16, weight: .bold)).foregroundStyle(Theme.text)
                Spacer()
                Text("\(DisplayManager.shared.displays.count) displays").font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.faintText)
            }
            .padding(.horizontal, 18)
            .padding(.top, 15)
            .padding(.bottom, 12)
            ScrollView {
                DisplaysPanelContent()
            }
            .frame(maxHeight: max(120, min(MenuBarPanelView.maximumHeight, PanelRoom.shared.height)) - 95)
            .fixedSize(horizontal: false, vertical: true)
            Rectangle().fill(Theme.line).frame(height: 1)
            footer
        }
        .fixedSize(horizontal: false, vertical: true)
        .background(Theme.sidebar)
    }

    private var footer: some View {
        HStack(spacing: 2) {
            footerButton("Show ScreenHelm", systemImage: "macwindow") { WindowPresenter.showMainWindow() }
            ForEach([SidebarSection.virtualScreens, .pictureInPicture], id: \.self) { page in
                footerButton(page.title, systemImage: page.systemImage) { WindowPresenter.show(page) }
            }
            footerButton("Settings…", systemImage: "gearshape") { WindowPresenter.showSettings() }
            footerButton("Check for Updates…", systemImage: "arrow.triangle.2.circlepath") { AppUpdater.checkForUpdates() }
            Spacer()
            footerButton("Quit ScreenHelm", systemImage: "power") { NSApp.terminate(nil) }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
    }

    private func footerButton(_ title: LocalizedStringKey, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 13))
                .frame(width: 28, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.softText)
        .help(title)
        .accessibilityLabel(title)
    }
}
