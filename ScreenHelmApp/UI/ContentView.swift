import ScreenHelmCore
import SwiftUI

/// Sidebar and page. Focus goes back to the sidebar after every switch, so
/// the arrow keys go on through the pages.
struct ContentView: View {
    @Bindable private var navigation = AppNavigationState.shared
    @AppStorage("languagePreference") private var languageRaw = AppLocale.systemDefault.rawValue
    @FocusState private var sidebarFocused: Bool

    var body: some View {
        NavigationSplitView {
            Sidebar(selection: $navigation.sidebarSelection)
                .focused($sidebarFocused)
                .background(Theme.sidebar)
                .navigationSplitViewColumnWidth(min: 200, ideal: 216)
        } detail: {
            page
                // The title bar is transparent: without this, what scrolls
                // under it shows through the title.
                .safeAreaInset(edge: .top, spacing: 0) {
                    Color.clear.frame(height: 0).background(Theme.page, ignoresSafeAreaEdges: .top)
                }
                .navigationTitle(windowTitle)
                // A new page starts at its top, not where the last one was scrolled to.
                .id(navigation.sidebarSelection)
        }
        .toggleStyle(.accentSwitch)
        .frame(minWidth: 760, minHeight: 480)
        .onAppear { sidebarFocused = true }
        .onChange(of: navigation.sidebarSelection) { _, _ in sidebarFocused = true }
    }

    /// The title bar is outside the view's `\.locale`, as the menus are.
    private var windowTitle: String {
        _ = languageRaw
        return navigation.sidebarSelection.windowTitle
    }

    @ViewBuilder
    private var page: some View {
        switch navigation.sidebarSelection {
        case .displays: DisplaysPage()
        case .virtualScreens: VirtualScreensPage()
        case .pictureInPicture: form { StreamsSections() }.toolbar { MainToolbarItem { NewPictureMenu() } }
        case .shortcuts: form { DisplayShortcutsSections() }
        case .automation: form { AutomationSections() }
        case .settings: form { SettingsSections() }
        }
    }

    private func form(@ViewBuilder _ sections: () -> some View) -> some View {
        Form {
            DisplayNotices()
            sections()
        }
        .formPage()
    }
}
