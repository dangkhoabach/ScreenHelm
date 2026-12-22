import ScreenHelmCore
import SwiftUI

/// The Displays page: the displays on their desk, the one chosen there with
/// its everyday controls in cards, and every other setting in groups below.
struct DisplaysPage: View {
    @Bindable private var navigation = AppNavigationState.shared
    private let manager = DisplayManager.shared
    private let layout = LayoutGuard.shared
    @State private var facts = DisplayFacts()
    @State private var group = DisplaySettingsGroup.general
    @State private var width: CGFloat = 0
    @State private var justKept = false

    /// Below this the cards go one under another.
    private static let wide: CGFloat = 760

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                DisplayNotices(asCard: true)
                DeskView(connected: manager.displays, selection: Binding(get: { display?.key }, set: { navigation.displayKey = $0 }))
                if let display {
                    cards(display)
                    settings(display)
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 4)
            .padding(.bottom, 20)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            // Two forms as wide as they get, the gap and the margins.
            .frame(maxWidth: SettingsColumn.widest * 2 + 16 + 44)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.page)
        .toolbar { toolbar }
        .onAppear { if let display { facts.load(display) } }
        .onChange(of: display?.id) { _, _ in if let display { facts.load(display) } }
    }

    /// The one chosen, or the main display until then and when it is gone.
    private var display: DisplayInfo? {
        navigation.displayKey.flatMap { manager.display(key: $0) } ?? manager.displays.first(where: \.isMain) ?? manager.displays.first
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button { DisplayIdentifier.shared.show() } label: { Label("Identify", systemImage: "eye").labelStyle(.titleAndIcon).padding(.horizontal, 6) }
                .help(Text("Show each display's name on it for a moment"))
        }
        if #available(macOS 26.0, *) { ToolbarSpacer(.fixed, placement: .primaryAction) }
        ToolbarItem(placement: .primaryAction) {
            Button { keep() } label: {
                Label(justKept ? "Arrangement kept" : "Keep this arrangement",
                      systemImage: justKept ? "checkmark" : layout.savedForCurrentDisplays == nil ? "lock.open" : "lock").labelStyle(.titleAndIcon).padding(.horizontal, 6)
            }
            .help(layout.savedForCurrentDisplays == nil ? Text("Nothing is kept for these displays yet.") : Text("An arrangement is kept for these displays."))
        }
        if #available(macOS 26.0, *) { ToolbarSpacer(.fixed, placement: .primaryAction) }
        ToolbarItem(placement: .primaryAction) {
            NewVirtualScreenMenu { Label("New Virtual Screen", systemImage: "plus") }
        }
    }

    private func keep() {
        layout.saveCurrent()
        justKept = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { justKept = false }
    }

    // MARK: The chosen display

    @ViewBuilder
    private func cards(_ display: DisplayInfo) -> some View {
        if width >= Self.wide {
            HStack(alignment: .top, spacing: 16) {
                BrightnessCard(display: display).frame(width: 292)
                VStack(spacing: 16) {
                    ResolutionCard(display: display)
                    DisplayOptionCards(display: display, facts: facts, sideBySide: width >= 960)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        } else {
            BrightnessCard(display: display)
            ResolutionCard(display: display)
            DisplayOptionCards(display: display, facts: facts, sideBySide: width >= 640)
        }
    }

    private func settings(_ display: DisplayInfo) -> some View {
        let groups = DisplaySettingsGroup.groups(for: display.kind, hasPresets: !facts.presets.all.isEmpty)
        let shown = groups.contains(group) ? group : .general
        return VStack(alignment: .leading, spacing: 10) {
            CardTitle("More settings").padding(.top, 8)
            SettingsGroupPicker(groups: groups, selection: Binding(get: { shown }, set: { group = $0 }))
            Group {
                if width >= Self.wide, DisplaySections.fillsTwoColumns(shown, of: display, facts: facts) {
                    HStack(alignment: .top, spacing: 16) {
                        form(display, shown, .leading)
                        form(display, shown, .trailing)
                    }
                } else {
                    form(display, shown, .whole).frame(maxWidth: SettingsColumn.widest)
                }
            }
            .padding(.top, -10)
            .id(shown)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func form(_ display: DisplayInfo, _ group: DisplaySettingsGroup, _ column: SettingsColumn) -> some View {
        Form { DisplaySections(display: display, group: group, facts: facts, column: column) }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .scrollDisabled(true)
            .fixedSize(horizontal: false, vertical: true)
            // The form's own margins, so its sections line up with the cards.
            .padding(.horizontal, -20)
    }
}

/// The groups side by side, or in a menu where they don't fit: a segmented
/// control doesn't shrink, and would push the sidebar out of a small window.
struct SettingsGroupPicker: View {
    let groups: [DisplaySettingsGroup]
    @Binding var selection: DisplaySettingsGroup

    var body: some View {
        ViewThatFits(in: .horizontal) {
            // The tint fills the chosen segment, but colors a menu's text.
            picker.pickerStyle(.segmented).tint(Theme.selection).fixedSize()
            picker.pickerStyle(.menu).fixedSize()
        }
        .controlSize(.large)
        .labelsHidden()
    }

    private var picker: some View {
        Picker("More settings", selection: $selection) {
            ForEach(groups, id: \.self) { Text($0.title).tag($0) }
        }
    }
}

// MARK: - Brightness

struct BrightnessCard: View {
    let display: DisplayInfo
    private let xdr = XDRController.shared

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                CardTitle("Brightness")
                Spacer()
                Badge(title: Text(BrightnessController.shared.method(for: display).shortTitle))
            }
            Spacer(minLength: 14)
            BrightnessDial(display: display)
            Spacer(minLength: 0)
            if xdr.isAvailable(for: display) {
                let profile = DisplayManager.shared.profile(for: display)
                VStack(alignment: .leading, spacing: 8) {
                    Rectangle().fill(Theme.line).frame(height: 1)
                    HStack {
                        Text("XDR, up to \(String(profile.xdrMaxNits)) nits").font(.system(size: 13)).foregroundStyle(Theme.softText)
                            .accessibilityHidden(true)
                        Spacer()
                        Toggle("XDR brightness", isOn: Binding(get: { profile.xdrBoost }, set: { xdr.setEnabled($0, for: display) }))
                            .toggleStyle(.switch).controlSize(.small).tint(Theme.accent).labelsHidden()
                            .help(Text("Let the brightness dial go past 100%"))
                    }
                    if let reason = xdr.stopReason {
                        Label(reason.message, systemImage: "bolt.slash").font(.system(size: 12)).foregroundStyle(Theme.warning)
                    }
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .card()
    }
}

// MARK: - Resolution

/// The sizes of the display's current shape as tiles, each with text as big
/// as it makes things.
struct ResolutionCard: View {
    let display: DisplayInfo
    private let modes = ModeController.shared
    static let tiles = 5

    var body: some View {
        let all = modes.modes(of: display.id)
        if let current = modes.current(of: display.id) {
            let sizes = DisplayModes.tiles(of: DisplayModes.sliderResolutions(like: current, in: all), current: current.resolution, limit: Self.tiles)
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    CardTitle("Resolution")
                    Spacer()
                    if current.isHiDPI { Text("Sharp text at every size").font(.system(size: 12.5)).foregroundStyle(Theme.faintText).lineLimit(1) }
                }
                HStack(alignment: .top, spacing: 10) {
                    ForEach(Array(sizes.enumerated()), id: \.element) { index, size in
                        tile(size, isCurrent: size == current.resolution, textSize: 30 - 15.5 * CGFloat(index) / CGFloat(max(1, sizes.count - 1)))
                    }
                }
                .padding(.top, 12)
                if sizes.count > 1 {
                    HStack {
                        Text("Larger text")
                        Spacer()
                        Text("More space")
                    }
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.faintText)
                    .padding(.top, 6)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .card()
        }
    }

    private func tile(_ size: DisplayResolution, isCurrent: Bool, textSize: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return Button { if !isCurrent { modes.setResolution(size, on: display) } } label: {
            VStack(spacing: 7) {
                Text(verbatim: "Aa").font(.system(size: textSize, weight: .semibold)).foregroundStyle(Theme.text)
                    .frame(maxWidth: .infinity)
                    .frame(height: 62)
                    .background(isCurrent ? Theme.accentWash : Theme.inset, in: shape)
                    .overlay(shape.strokeBorder(isCurrent ? Theme.accentText : Theme.strongLine, lineWidth: isCurrent ? 2 : 1))
                Text(verbatim: size.label).font(.system(size: 12, weight: isCurrent ? .semibold : .regular)).monospacedDigit()
                    .foregroundStyle(isCurrent ? Theme.text : Theme.faintText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: size.label))
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}

// MARK: - The rest of what is changed often

/// Two cards of switches and menus; a row the display has no use for is left out.
struct DisplayOptionCards: View {
    let display: DisplayInfo
    let facts: DisplayFacts
    let sideBySide: Bool
    @Bindable private var viewModel = SettingsViewModel.shared
    private let manager = DisplayManager.shared
    private let modes = ModeController.shared
    @State private var trueTone = SystemToggles.trueTone

    private enum Row { case rate, profile, rotation, trueTone, notch, hiDPI, hdr, mirror }

    var body: some View {
        let all = modes.modes(of: display.id)
        let current = modes.current(of: display.id)
        let rates = current.map { DisplayModes.refreshRates(for: $0.resolution, in: all) } ?? []
        let picture = [Row.rate, .profile, .rotation].filter {
            switch $0 {
            case .rate: rates.count > 1
            case .profile: !display.kind.isSoftwareOnly
            default: facts.canRotate && (display.kind != .builtIn || viewModel.settings.displaysAdvanced)
            }
        }
        let switches = [Row.trueTone, .notch, .hiDPI, .hdr, .mirror].filter {
            switch $0 {
            case .trueTone: trueTone != nil && display.hasAppleBrightness
            case .notch: current.flatMap { DisplayModes.showsNotch($0, in: all) } != nil
            case .hiDPI: current.flatMap { DisplayModes.hiDPITwin(of: $0, in: all) } != nil
            case .hdr: facts.hdr != nil
            default: manager.displays.count > 1
            }
        }
        let arrangement = sideBySide ? AnyLayout(HStackLayout(alignment: .top, spacing: 16)) : AnyLayout(VStackLayout(spacing: 16))
        arrangement {
            card(picture, current: current, all: all, rates: rates)
            card(switches, current: current, all: all, rates: rates)
        }
        .onReceive(NotificationCenter.default.publisher(for: SystemToggles.changed)) { _ in trueTone = SystemToggles.trueTone }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in trueTone = SystemToggles.trueTone }
    }

    @ViewBuilder
    private func card(_ rows: [Row], current: DisplayModeInfo?, all: [DisplayModeInfo], rates: [Int]) -> some View {
        if !rows.isEmpty {
            VStack(spacing: 0) {
                ForEach(rows, id: \.self) { row($0, isLast: $0 == rows.last, current: current, all: all, rates: rates) }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 3)
            .card()
        }
    }

    @ViewBuilder
    private func row(_ row: Row, isLast: Bool, current: DisplayModeInfo?, all: [DisplayModeInfo], rates: [Int]) -> some View {
        switch row {
        case .rate:
            if let current {
                CardRow(title: "Refresh rate", isLast: isLast) {
                    Picker("Refresh rate", selection: Binding(get: { current.roundedRate }, set: { modes.setRefreshRate($0, on: display) })) {
                        ForEach(rates, id: \.self) { Text(verbatim: DisplayModes.rateLabel($0, like: current, in: all)).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
            }
        case .profile:
            CardRow(title: "Color profile", isLast: isLast) {
                Picker("Color profile", selection: Binding(
                    get: { facts.customProfile },
                    set: { url in if ConfigurationController.setProfile(url, on: display.id) { facts.customProfile = url } }
                )) {
                    Text("The display's own").tag(URL?.none)
                    ForEach(facts.profiles) { Text(verbatim: $0.name).tag(URL?.some($0.url)) }
                }
                .labelsHidden()
                .frame(maxWidth: 190, alignment: .trailing)
            }
        case .rotation:
            CardRow(title: "Rotation", isLast: isLast) {
                Picker("Rotation", selection: Binding(get: { display.rotation }, set: { ConfigurationController.setRotation($0, on: display) })) {
                    ForEach([0, 90, 180, 270], id: \.self) { Text(verbatim: "\($0)°").tag($0) }
                }
                .labelsHidden()
                .fixedSize()
            }
        case .trueTone:
            toggle("True Tone", isLast: isLast, isOn: Binding(get: { trueTone ?? false }, set: { on in
                SystemToggles.setTrueTone(on)
                trueTone = on
            }))
        case .notch:
            toggle("Use the notch area", isLast: isLast, isOn: Binding(get: { current.flatMap { DisplayModes.showsNotch($0, in: all) } ?? false },
                                                                       set: { _ in modes.toggleNotch(on: display) }))
                .help(Text("Use the area beside the camera housing"))
        case .hiDPI:
            toggle("HiDPI", isLast: isLast, isOn: Binding(get: { current?.isHiDPI ?? false }, set: { _ in modes.toggleHiDPI(on: display) }))
        case .hdr:
            toggle("HDR", isLast: isLast, isOn: Binding(get: { facts.hdr ?? false }, set: { on in
                ConfigurationController.setHDR(on, on: display)
                facts.hdr = on
            }))
        case .mirror:
            CardRow(title: "Mirror", isLast: isLast) { MirrorPicker(display: display).labelsHidden().frame(maxWidth: 190, alignment: .trailing) }
        }
    }

    private func toggle(_ title: LocalizedStringKey, isLast: Bool, isOn: Binding<Bool>) -> some View {
        CardRow(title: title, isLast: isLast) { Toggle(title, isOn: isOn).toggleStyle(.switch).controlSize(.small).tint(Theme.accent).labelsHidden() }
    }
}

/// Which display this one shows a copy of.
struct MirrorPicker: View {
    let display: DisplayInfo
    private let manager = DisplayManager.shared

    var body: some View {
        Picker("Mirror", selection: Binding(
            get: { display.mirrorOf },
            set: { target in ConfigurationController.setMirror(of: display, to: target.flatMap(manager.display)) }
        )) {
            Text("Off").tag(CGDirectDisplayID?.none)
            ForEach(manager.displays.filter { $0.id != display.id && $0.mirrorOf == nil }) {
                Text(verbatim: manager.name(of: $0)).tag(CGDirectDisplayID?.some($0.id))
            }
        }
    }
}
