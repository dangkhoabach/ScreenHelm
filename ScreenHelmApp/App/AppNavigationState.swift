import Observation

/// Sidebar selection, shared between `ContentView` and whatever opens a page
/// from outside the window: the menu items (Settings…) and the menu bar panel.
@MainActor
@Observable
final class AppNavigationState {
    static let shared = AppNavigationState()

    var sidebarSelection = SidebarSection.displays
    /// The display chosen on the Displays page, by its identity key. Nil
    /// until one is, which shows the main display.
    var displayKey: String?

    private init() {}
}
