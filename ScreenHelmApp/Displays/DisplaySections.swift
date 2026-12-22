import ScreenHelmCore
import SwiftUI

/// What every page shows first, while it applies: safe mode, another
/// display app running, another app's colour table over ScreenHelm's.
/// A section of a form, or a card on the Displays page.
struct DisplayNotices: View {
    var asCard = false
    private let safety = DisplaySafety.shared
    @State private var otherApp = DisplayNotices.runningDisplayApp()

    var body: some View {
        Group {
            if safety.isSafeMode || otherApp != nil || GammaController.shared.conflict {
                if asCard {
                    VStack(alignment: .leading, spacing: 10) { notices }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .card()
                } else {
                    Section { notices }
                }
            }
        }
        .onAppear { otherApp = Self.runningDisplayApp() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            otherApp = Self.runningDisplayApp()
        }
    }

    @ViewBuilder
    private var notices: some View {
        if safety.isSafeMode {
            HStack {
                Label(safety.safeModeFollowsCrash
                      ? "ScreenHelm ended while applying display settings last time, so the saved ones were not applied now."
                      : "ScreenHelm was opened with Shift held, so saved display settings were not applied.",
                      systemImage: "shield.lefthalf.filled")
                Spacer()
                Button("Apply Them From Now On") { safety.leaveSafeMode() }
            }
        }
        if let otherApp {
            Label("\(otherApp) is running. Two apps changing the same display undo each other: use one at a time.",
                  systemImage: "exclamationmark.triangle.fill").foregroundStyle(Theme.warning)
        }
        if GammaController.shared.conflict {
            Label("Another app changed a display's colors after ScreenHelm did. ScreenHelm doesn't change them back over it.",
                  systemImage: "exclamationmark.triangle.fill").foregroundStyle(Theme.warning)
        }
    }

    /// Another display utility that writes the same colour tables and takes the same keys.
    static func runningDisplayApp() -> String? {
        let known = ["pro.betterdisplay.BetterDisplay": "BetterDisplay", "app.monitorcontrol.MonitorControl": "MonitorControl",
                     "me.guillaumeb.MonitorControl": "MonitorControl", "fyi.lunar.Lunar": "Lunar"]
        return NSWorkspace.shared.runningApplications.lazy.compactMap { $0.bundleIdentifier.flatMap { known[$0] } }.first
    }
}

// MARK: - Shortcuts

struct DisplayShortcutsSections: View {
    var body: some View {
        if let hotKeys = StatusBarController.shared.hotKeys {
            Section {
                HotKeyRecorderView(title: "Open the menu bar panel", key: HotKeyManager.panelKey, manager: hotKeys)
                Text("None of the shortcuts has keys until you record some. The ones below act on the display the pointer is on.")
                    .font(.caption).foregroundStyle(.secondary)
            } header: {
                Text("Menu Bar Panel")
            }
            ForEach(DisplayAction.Section.allCases, id: \.self) { section in
                Section {
                    ForEach(DisplayAction.allCases.filter { $0.section == section }) { action in
                        HotKeyRecorderView(title: Text(verbatim: action.title), key: action.rawValue, manager: hotKeys)
                    }
                } header: {
                    Text(section.title)
                }
            }
        }
    }
}

// MARK: - One display

/// What can be asked of a display once rather than on every redraw, shared
/// by the cards and the settings under them.
@MainActor
@Observable
final class DisplayFacts {
    var presets: (all: [DisplayPrivateAPIs.Preset], active: Int?) = ([], nil)
    private(set) var profiles: [ConfigurationController.ColorProfile] = []
    var customProfile: URL?
    /// Nil on a display without HDR modes.
    var hdr: Bool?
    private(set) var canRotate = false

    func load(_ display: DisplayInfo) {
        presets = DisplayPrivateAPIs.presets(of: display.id)
        customProfile = ConfigurationController.customProfile(of: display.id)
        hdr = DisplayPrivateAPIs.hasHDRModes(display.id) ? DisplayPrivateAPIs.prefersHDR(display.id) : nil
        canRotate = DisplayPrivateAPIs.canRotate(display.id)
        if profiles.isEmpty { profiles = ConfigurationController.installedProfiles() }
    }
}

/// The settings under the cards of the Displays page, a group at a time.
enum DisplaySettingsGroup: Hashable, CaseIterable {
    case general, brightness, resolution, color, monitor
    /// What is about every display together.
    case all

    var title: LocalizedStringKey {
        switch self {
        case .general: "General"
        case .brightness: "Brightness"
        case .resolution: "Resolution"
        case .color: "Color"
        case .monitor: "Monitor"
        case .all: "All Displays"
        }
    }

    /// The groups a kind of display has: only a monitor answers over DDC, and
    /// one made by software has no colors to set unless it brings presets.
    static func groups(for kind: DisplayKind, hasPresets: Bool = false) -> [DisplaySettingsGroup] {
        allCases.filter {
            switch $0 {
            case .monitor: kind == .external || kind == .tv
            case .color: hasPresets || !kind.isSoftwareOnly
            default: true
            }
        }
    }
}

/// Which of a group's sections a form shows: in a wide window they stand in
/// two forms side by side, since the system lets one grow to 704 points only.
enum SettingsColumn {
    case whole, leading, trailing

    static let widest: CGFloat = 704

    var hasLeading: Bool { self != .trailing }
    var hasTrailing: Bool { self != .leading }
}

struct DisplaySections: View {
    let display: DisplayInfo
    let group: DisplaySettingsGroup
    let facts: DisplayFacts
    var column = SettingsColumn.whole
    private let manager = DisplayManager.shared
    private let brightness = BrightnessController.shared
    private let modes = ModeController.shared
    private let ddc = DDCController.shared
    @State private var name = ""
    @State private var modeSearch = ""
    @State private var showAllModes = false
    @State private var showSerial = false

    private var profile: DisplayProfile { manager.profile(for: display) }

    var body: some View {
        switch group {
        case .general:
            if column.hasLeading {
                overview
                panelSection
            }
            if column.hasTrailing {
                if manager.displays.count > 1 || display.kind == .builtIn { DisplayConnectionSection(display: display) }
                infoSection
            }
        case .brightness:
            if column.hasLeading { brightnessSection }
            if column.hasTrailing, XDRController.shared.isAvailable(for: display) { XDRSection(display: display) }
        case .resolution:
            if column.hasLeading { resolutionSection }
            if column.hasTrailing, !display.kind.isSoftwareOnly { ScalingSection(display: display) }
        case .color:
            if column.hasLeading { colorSection }
            if column.hasTrailing, !display.kind.isSoftwareOnly { PictureSection(display: display) }
        case .monitor:
            DDCSection(display: display, column: column)
        case .all:
            ArrangementSections(column: column)
        }
    }

    /// Whether the group has enough for a second column.
    static func fillsTwoColumns(_ group: DisplaySettingsGroup, of display: DisplayInfo, facts: DisplayFacts) -> Bool {
        switch group {
        case .general, .all: true
        case .brightness: XDRController.shared.isAvailable(for: display)
        case .resolution: !display.kind.isSoftwareOnly
        case .color: !display.kind.isSoftwareOnly && hasColorSection(display, facts: facts)
        case .monitor: DDCController.shared.available.contains(display.id) && DisplayManager.shared.profile(for: display).ddc.enabled
        }
    }

    // MARK: Menu bar panel

    private var panelSection: some View {
        Section {
            ForEach(DisplayPanelControl.allCases, id: \.self) { control in
                Toggle(control.title, isOn: Binding(
                    get: { profile.panelControls.contains(control) },
                    set: { on in
                        manager.updateProfile(of: display) { profile in
                            if on { profile.panelControls.insert(control) } else { profile.panelControls.remove(control) }
                        }
                    }
                ))
            }
        } header: {
            Text("In the Menu Bar Panel")
        } footer: {
            Text("A control the display doesn't have stays hidden.")
        }
    }

    // MARK: Overview

    private var overview: some View {
        Section {
            LabeledContent("Name") {
                TextField("Name", text: $name, prompt: Text(verbatim: display.systemName))
                    .labelsHidden()
                    .multilineTextAlignment(.trailing)
                    .onSubmit { rename() }
            }
            LabeledContent("Kind") { Text(display.kind.title) }
            if manager.displays.count > 1 {
                if display.isMain {
                    LabeledContent("Main display") { Image(systemName: "checkmark") }
                } else if display.mirrorOf == nil {
                    Button("Make This the Main Display") { ConfigurationController.setMain(display) }
                }
            }
        } header: {
            Text("Overview")
        }
        .onAppear { name = profile.name ?? "" }
        .onChange(of: display.id) { _, _ in name = profile.name ?? "" }
    }

    private func rename() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        manager.updateProfile(of: display) { $0.name = trimmed.isEmpty || trimmed == display.systemName ? nil : trimmed }
    }

    // MARK: Brightness

    private var brightnessSection: some View {
        Section {
            LabeledContent("Brightness is changed through") { Text(brightness.method(for: display).title) }
            Picker("Change it through", selection: Binding(
                get: { profile.brightnessMethod },
                set: { method in
                    brightness.clearSoftware(for: display)
                    manager.updateProfile(of: display) { $0.brightnessMethod = method }
                }
            )) {
                ForEach(brightness.availableMethods(for: display), id: \.self) { Text($0.title).tag($0) }
            }
            if brightness.method(for: display) == .ddc {
                Toggle("Go on dimming below the monitor's lowest brightness", isOn: Binding(
                    get: { profile.combinedBrightness },
                    set: { on in
                        manager.updateProfile(of: display) { $0.combinedBrightness = on }
                        // The level stays where it was, split anew.
                        brightness.set(brightness.value(for: display), for: display)
                    }
                ))
            }
            if brightness.method(for: display) != .apple {
                Toggle("Allow dimming all the way to black", isOn: Binding(
                    get: { profile.dimToBlack },
                    set: { on in
                        manager.updateProfile(of: display) { $0.dimToBlack = on }
                        brightness.set(brightness.value(for: display), for: display)
                    }
                ))
                Text("Off, software dimming stops at 15%. A display is never brought back darker than that after sleep or when ScreenHelm opens.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        } header: {
            Text("Brightness")
        }
    }

    // MARK: Resolution

    private var resolutionSection: some View {
        let all = modes.modes(of: display.id)
        let current = modes.current(of: display.id)
        return Section {
            // The card above has every size when they are few.
            if let current, DisplayModes.sliderResolutions(like: current, in: all).count > ResolutionCard.tiles { ResolutionSlider(display: display) }
            if let current {
                ForEach(manager.displays.filter { $0.id != display.id && $0.mirrorOf == nil }) { other in
                    if let match = textSizeMatch(to: other, current: current, all: all), match != current.resolution {
                        Button("Make Things as Big as on \(manager.name(of: other)): \(match.label)") { modes.setResolution(match, on: display) }
                    }
                }
            }
            let list = resolutions(all)
            if !profile.favoriteModes.isEmpty || showAllModes {
                ForEach(list, id: \.self) { resolution in
                    resolutionRow(resolution, current: current, all: all)
                }
            }
            if showAllModes {
                TextField("Search", text: $modeSearch, prompt: Text("Find a resolution, such as 1920"))
            }
            Button(showAllModes ? "Show Favorites Only" : "Show All \(DisplayModes.resolutions(in: all).count) Resolutions") {
                showAllModes.toggle()
                modeSearch = ""
            }
        } header: {
            Text("Resolution")
        } footer: {
            Text("The list has every mode the display reports, including the ones System Settings leaves out. A star keeps one at the top and gives it a shortcut.")
        }
    }

    private func resolutions(_ all: [DisplayModeInfo]) -> [DisplayResolution] {
        let favorites = profile.favoriteModes
        guard showAllModes else { return favorites }
        let query = modeSearch.trimmingCharacters(in: .whitespaces)
        return DisplayModes.resolutions(in: all).filter { query.isEmpty || $0.label.replacingOccurrences(of: " ", with: "").contains(query.replacingOccurrences(of: " ", with: "")) }
    }

    private static func widthMillimeters(of display: CGDirectDisplayID) -> Double {
        Double(CGDisplayScreenSize(display).width)
    }

    /// The size here at which a point is as wide as on `other`.
    private func textSizeMatch(to other: DisplayInfo, current: DisplayModeInfo, all: [DisplayModeInfo]) -> DisplayResolution? {
        let otherWidth = Self.widthMillimeters(of: other.id)
        guard otherWidth > 0, other.bounds.width > 0 else { return nil }
        return DisplayModes.resolution(matching: Double(other.bounds.width) / otherWidth, widthMillimeters: Self.widthMillimeters(of: display.id),
                                       like: current, in: all)
    }

    private func resolutionRow(_ resolution: DisplayResolution, current: DisplayModeInfo?, all: [DisplayModeInfo]) -> some View {
        HStack {
            Button {
                modes.toggleFavorite(resolution, on: display)
            } label: {
                Image(systemName: modes.isFavorite(resolution, on: display) ? "star.fill" : "star")
                    .foregroundStyle(modes.isFavorite(resolution, on: display) ? Color.yellow : Color.secondary)
            }
            .buttonStyle(.borderless)
            .help(Text("Favorite"))
            Text(verbatim: resolution.label).monospacedDigit()
            if resolution.isHiDPI {
                Text(verbatim: "HiDPI").font(.caption2).padding(.horizontal, 5).padding(.vertical, 1)
                    .background(.quaternary, in: Capsule())
            }
            if all.contains(where: { $0.resolution == resolution && $0.isNative }) {
                Text("Native").font(.caption2).foregroundStyle(.secondary)
            }
            Spacer()
            if current?.resolution == resolution {
                Image(systemName: "checkmark").foregroundStyle(Theme.accentText)
            } else {
                Button("Use") { modes.setResolution(resolution, on: display) }
            }
        }
    }

    // MARK: Colour

    /// Whether anything stands in the Color section, so its title is never alone.
    private static func hasColorSection(_ display: DisplayInfo, facts: DisplayFacts) -> Bool {
        if !facts.presets.all.isEmpty { return true }
        guard !display.kind.isSoftwareOnly else { return false }
        return facts.customProfile != nil || DisplayPrivateAPIs.dithering(at: display.identity.location) != nil
    }

    @ViewBuilder
    private var colorSection: some View {
        if Self.hasColorSection(display, facts: facts) {
            Section {
                if !facts.presets.all.isEmpty {
                    Picker("Reference preset", selection: Binding(
                        get: { facts.presets.active ?? -1 },
                        set: { index in
                            ConfigurationController.setPreset(index, on: display)
                            facts.presets.active = index
                        }
                    )) {
                        ForEach(facts.presets.all) { Text(verbatim: $0.name).tag($0.id) }
                    }
                }
                if !display.kind.isSoftwareOnly {
                    if let dithering = DisplayPrivateAPIs.dithering(at: display.identity.location) {
                        Toggle("Dithering", isOn: Binding(
                            get: { !profile.ditheringOff && dithering },
                            set: { on in
                                DisplayPrivateAPIs.setDithering(on, at: display.identity.location)
                                manager.updateProfile(of: display) { $0.ditheringOff = !on }
                            }
                        ))
                        Text("The display mixes neighbouring colors over time to show shades it hasn't got. Off, gradients band a little more; some eyes find it calmer.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if facts.customProfile != nil {
                        Text("With a profile of your choice, ScreenHelm dims this display with an overlay: changing the color table as well can black the screen out on some Macs.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("Color")
            }
        }
    }

    // MARK: Info

    private var infoSection: some View {
        let identity = display.identity
        let info = DisplayPrivateAPIs.info(of: display.id)
        let edid = ddc.edid(of: display)
        let parsed = edid.flatMap { EDID($0) }
        return Section {
            LabeledContent("Reported name") { Text(verbatim: display.systemName) }
            LabeledContent("Maker and model") {
                Text(verbatim: "\(parsed?.manufacturer ?? String(format: "%04X", identity.vendor)) \(String(format: "%04X", identity.product))")
                    .monospaced()
            }
            if identity.year > 0 {
                LabeledContent("Made") {
                    if identity.week > 0 { Text("\(String(identity.year)), week \(identity.week)") } else { Text(verbatim: "\(identity.year)") }
                }
            }
            if let width = (info["DisplayHorizontalImageSize"] as? NSNumber)?.doubleValue,
               let height = (info["DisplayVerticalImageSize"] as? NSNumber)?.doubleValue, width > 0, height > 0 {
                LabeledContent("Size") {
                    Text(verbatim: String(format: "%.1f″ (%.0f × %.0f mm)", (width * width + height * height).squareRoot() / 25.4, width, height))
                }
            }
            if let native = modes.modes(of: display.id).first(where: \.isNative) {
                LabeledContent("Panel") { Text(verbatim: "\(native.pixelWidth) × \(native.pixelHeight) px") }
            }
            if let parsed, let peak = parsed.maxLuminance {
                LabeledContent("Peak brightness it reports") { Text(verbatim: "\(Int(peak.rounded())) nits") }
            }
            LabeledContent("Serial number") {
                if showSerial {
                    Text(verbatim: identity.alphanumericSerial.isEmpty ? String(identity.serial) : identity.alphanumericSerial)
                        .monospaced().textSelection(.enabled)
                } else {
                    Button("Show") { showSerial = true }
                }
            }
            if let edid {
                Button("Export EDID…") { Self.export(edid, name: display.systemName) }
            }
        } header: {
            Text("Information")
        } footer: {
            if edid != nil {
                Text("An EDID file holds the display's serial number.")
            }
        }
    }

    private static func export(_ edid: Data, name: String) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "\(name).edid.bin"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        try? edid.write(to: url)
    }
}

extension DisplayKind {
    var title: LocalizedStringKey {
        switch self {
        case .builtIn: "Built-in display"
        case .external: "External display"
        case .tv: "TV"
        case .airPlay: "AirPlay display"
        case .sidecar: "iPad (Sidecar)"
        case .virtual: "Virtual display"
        }
    }
}

extension DisplayPanelControl {
    var title: LocalizedStringKey {
        switch self {
        case .brightness: "Brightness"
        case .volume: "Volume"
        case .resolution: "Resolution"
        case .refreshRate: "Refresh rate"
        case .input: "Input"
        case .preset: "Reference preset"
        case .hiDPI: "HiDPI switch"
        case .notch: "Notch area switch"
        case .xdr: "XDR switch"
        case .more: "Menu with rotation, main display, mirror and switch off"
        }
    }
}

extension BrightnessMethod {
    /// For the badge of the brightness card.
    var shortTitle: LocalizedStringKey {
        switch self {
        case .automatic: "Automatic"
        case .apple: "Backlight"
        case .ddc: "DDC"
        case .gamma: "Color table"
        case .overlay: "Overlay"
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .automatic: "Automatic"
        case .apple: "The display's backlight"
        case .ddc: "The monitor's own brightness (DDC)"
        case .gamma: "The color table"
        case .overlay: "A dark overlay"
        }
    }
}
