import SwiftUI

/// The sidebar: what there is to look at first, then how it is controlled,
/// and Settings pinned at the bottom, which the app menu (⌘,) and the menu
/// bar also open.
enum SidebarSection: Hashable, CaseIterable {
    case displays, virtualScreens, pictureInPicture, shortcuts, automation, settings

    /// The pages by group, in order.
    static let screens: [SidebarSection] = [.displays, .virtualScreens, .pictureInPicture]
    static let control: [SidebarSection] = [.shortcuts, .automation]

    /// `LocalizedStringKey`, not `String`: only that overload of `Text` reads
    /// the String Catalog.
    var title: LocalizedStringKey {
        switch self {
        case .displays: "Displays"
        case .virtualScreens: "Virtual Screens"
        case .pictureInPicture: "Picture in Picture"
        case .shortcuts: "Shortcuts"
        case .automation: "Automation"
        case .settings: "Settings"
        }
    }

    /// The same title in the in-app language, for the title bar.
    var windowTitle: String {
        let bundle = AppLocale.bundle
        return switch self {
        case .displays: String(localized: "Displays", bundle: bundle)
        case .virtualScreens: String(localized: "Virtual Screens", bundle: bundle)
        case .pictureInPicture: String(localized: "Picture in Picture", bundle: bundle)
        case .shortcuts: String(localized: "Shortcuts", bundle: bundle)
        case .automation: String(localized: "Automation", bundle: bundle)
        case .settings: String(localized: "Settings", bundle: bundle)
        }
    }

    var systemImage: String {
        switch self {
        case .displays: "display"
        case .virtualScreens: "rectangle.dashed"
        case .pictureInPicture: "pip"
        case .shortcuts: "keyboard"
        case .automation: "bolt"
        case .settings: "gearshape"
        }
    }
}
