import ScreenHelmCore
import SwiftUI

/// The menu bar panel's displays: the controls reached every day, one
/// block per display.
struct DisplaysPanelContent: View {
    private let manager = DisplayManager.shared
    @Bindable private var viewModel = SettingsViewModel.shared
    @State private var nightShift = SystemToggles.nightShift
    @State private var trueTone = SystemToggles.trueTone
    @State private var darkMode = SystemToggles.darkMode
    @State private var nightShiftStrength = SystemToggles.nightShiftStrength

    var body: some View {
        // The panel scrolls the whole of this; a scroll view here as well would take the scrolling from it.
        VStack(spacing: 12) {
            DisplayPanelGrid(displays: manager.displays)
            HStack(spacing: 8) {
                if let nightShift {
                    tile("Night Shift", systemImage: "moon", isOn: nightShift) {
                        SystemToggles.setNightShift(!nightShift)
                        self.nightShift = !nightShift
                    }
                }
                if let trueTone {
                    tile("True Tone", systemImage: "sun.max", isOn: trueTone) {
                        SystemToggles.setTrueTone(!trueTone)
                        self.trueTone = !trueTone
                    }
                }
                tile("Dark Mode", systemImage: "circle.lefthalf.filled", isOn: darkMode) {
                    SystemToggles.setDarkMode(!darkMode)
                    darkMode.toggle()
                }
                let boostable = Self.boostable(manager.displays)
                if !boostable.isEmpty {
                    let isOn = boostable.allSatisfy { manager.profile(for: $0).xdrBoost }
                    tile("XDR", systemImage: "bolt", isOn: isOn) {
                        for display in boostable { XDRController.shared.setEnabled(!isOn, for: display) }
                    }
                    .help(Text("Let the brightness dial go past 100%"))
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            if nightShift == true, let nightShiftStrength {
                HStack(spacing: 10) {
                    Image(systemName: "moon").foregroundStyle(Theme.faintText)
                    Slider(value: Binding(get: { nightShiftStrength }, set: { value in
                        SystemToggles.setNightShiftStrength(value)
                        self.nightShiftStrength = value
                    }), in: 0...1) { Text("How warm Night Shift makes the screen") }
                    .labelsHidden()
                    Image(systemName: "moon.fill").foregroundStyle(Theme.faintText)
                }
                .font(.caption)
                .controlSize(.small)
                .help(Text("How warm Night Shift makes the screen"))
            }
            if manager.displays.count > 1 {
                CardRow(title: "Other displays follow", isLast: true) {
                    Picker("Other displays follow", selection: $viewModel.settings.displaysSyncSource) {
                        Text("Off").tag(BrightnessSyncSource.off)
                        Text("The built-in display").tag(BrightnessSyncSource.builtIn)
                        Text("The light in the room").tag(BrightnessSyncSource.ambientLight)
                    }
                    .labelsHidden()
                    .controlSize(.small)
                    .frame(maxWidth: 160, alignment: .trailing)
                }
                .padding(.horizontal, 14)
                .card(cornerRadius: 14)
            }
            if !ConnectionController.shared.disconnected.isEmpty {
                Button("Switch Every Display Back On") { ConnectionController.shared.reconnectAll() }.glassButton()
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
        .onAppear(perform: readToggles)
        .onReceive(NotificationCenter.default.publisher(for: SystemToggles.changed)) { _ in readToggles() }
    }

    /// The displays XDR boost is offered for in the panel.
    private static func boostable(_ displays: [DisplayInfo]) -> [DisplayInfo] {
        displays.filter { DisplayPanelBlock.quickSwitches(for: $0, controls: DisplayManager.shared.profile(for: $0).panelControls).contains(.xdr) }
    }

    /// A switch about the whole Mac: filled while it is on.
    private func tile(_ title: LocalizedStringKey, systemImage: String, isOn: Bool, toggle: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return Button(action: toggle) {
            VStack(spacing: 6) {
                Image(systemName: systemImage).font(.system(size: 15, weight: .medium)).frame(height: 18)
                Text(title).font(.system(size: 11, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.75)
            }
            .foregroundStyle(isOn ? Theme.onAccent : Theme.softText)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(isOn ? Theme.accent : Theme.card, in: shape)
            .overlay(shape.strokeBorder(isOn ? Color.clear : Theme.line))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(title, isOn: Binding(get: { isOn }, set: { _ in toggle() })) }
    }

    private func readToggles() {
        nightShift = SystemToggles.nightShift
        trueTone = SystemToggles.trueTone
        darkMode = SystemToggles.darkMode
        nightShiftStrength = SystemToggles.nightShiftStrength
    }
}

/// The displays' cards: a single one across the panel, more two to a row.
struct DisplayPanelGrid: View {
    let displays: [DisplayInfo]

    var body: some View {
        if displays.count == 1 {
            DisplayPanelBlock(display: displays[0], isAlone: true)
        } else {
            ForEach(Array(stride(from: 0, to: displays.count, by: 2)), id: \.self) { index in
                // Both as tall as the taller.
                HStack(spacing: 12) {
                    DisplayPanelBlock(display: displays[index])
                    if index + 1 < displays.count { DisplayPanelBlock(display: displays[index + 1]) }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// One display's card: its dial, its name and the controls chosen for it.
struct DisplayPanelBlock: View {
    let display: DisplayInfo
    /// The only one: across the panel, the dial beside the controls.
    var isAlone = false
    private let manager = DisplayManager.shared
    private let modes = ModeController.shared
    private let ddc = DDCController.shared
    @Bindable private var viewModel = SettingsViewModel.shared
    /// Read once when the block appears, not on every redraw.
    @State private var canRotate = false

    private var controls: Set<DisplayPanelControl> { manager.profile(for: display).panelControls }

    /// The quick switches this display has, among those chosen for the panel.
    static func quickSwitches(for display: DisplayInfo, controls: Set<DisplayPanelControl>) -> [DisplayPanelControl] {
        let modes = ModeController.shared
        let all = modes.modes(of: display.id)
        let current = modes.current(of: display.id)
        var switches: [DisplayPanelControl] = []
        if controls.contains(.hiDPI), let current, DisplayModes.hiDPITwin(of: current, in: all) != nil { switches.append(.hiDPI) }
        if controls.contains(.notch), let current, DisplayModes.showsNotch(current, in: all) != nil { switches.append(.notch) }
        if controls.contains(.xdr), XDRController.shared.isAvailable(for: display) { switches.append(.xdr) }
        return switches
    }

    private var showsRotation: Bool { canRotate && (display.kind != .builtIn || viewModel.settings.displaysAdvanced) }
    private var canSwitchOff: Bool { ConnectionController.shared.refusal(for: display) == nil }
    private var hasMoreMenu: Bool {
        controls.contains(.more) && (showsRotation || manager.displays.count > 1 || canSwitchOff)
    }

    private var showsPicture: Bool {
        StreamController.shared.configs.contains {
            $0.source == .display(display.key) && $0.target == .floatingWindow && StreamController.shared.running.contains($0.id)
        }
    }

    var body: some View {
        let arrangement = isAlone ? AnyLayout(HStackLayout(spacing: 14)) : AnyLayout(VStackLayout(spacing: 8))
        arrangement {
            if controls.contains(.brightness) {
                BrightnessDial(display: display, size: .panel)
            } else {
                Image(systemName: display.symbolName).font(.system(size: 34)).foregroundStyle(Theme.faintText)
                    .frame(width: isAlone ? 128 : nil, height: 72)
            }
            VStack(spacing: 8) {
                VStack(spacing: 2) {
                    Text(verbatim: manager.name(of: display)).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.text)
                        .lineLimit(1).truncationMode(.middle)
                    if display.isMain && manager.displays.count > 1 {
                        Text("Main").font(.system(size: 11)).foregroundStyle(Theme.faintText)
                    }
                }
                FlowLayout {
                    if controls.contains(.resolution) { resolutionMenu }
                    if controls.contains(.refreshRate) { rateMenu }
                    if controls.contains(.input), ddc.isAvailable(display) { inputMenu }
                    if controls.contains(.preset) { presetMenu }
                }
                .controlSize(.small)
                // XDR has its own tile under the displays.
                let switches = Self.quickSwitches(for: display, controls: controls).filter { $0 != .xdr }
                if !switches.isEmpty {
                    FlowLayout(spacing: 10) { ForEach(switches, id: \.self) { quickSwitch($0) } }
                        .toggleStyle(.checkbox)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.softText)
                }
                if controls.contains(.volume), ddc.isAvailable(display), ddc.supports(.volume, on: display) {
                    HStack(spacing: 6) {
                        Image(systemName: "speaker").foregroundStyle(Theme.faintText)
                        Slider(value: Binding(get: { ddc.fraction(.volume, on: display) ?? 0.5 },
                                              set: { ddc.setFraction($0, for: .volume, on: display) }), in: 0...1) { Text("Volume") }
                            .labelsHidden()
                        Image(systemName: "speaker.wave.3").foregroundStyle(Theme.faintText)
                    }
                    .font(.caption).controlSize(.small)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 10)
        .padding(.top, 14)
        .padding(.bottom, 13)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .card()
        .overlay(alignment: .topTrailing) { moreMenu.padding(8) }
        .onAppear { canRotate = DisplayPrivateAPIs.canRotate(display.id) }
        .onChange(of: display.id) { _, id in canRotate = DisplayPrivateAPIs.canRotate(id) }
    }

    @ViewBuilder
    private func quickSwitch(_ control: DisplayPanelControl) -> some View {
        let current = modes.current(of: display.id)
        let all = modes.modes(of: display.id)
        switch control {
        case .hiDPI:
            Toggle("HiDPI", isOn: Binding(get: { current?.isHiDPI ?? false }, set: { _ in modes.toggleHiDPI(on: display) }))
        case .notch:
            Toggle("Notch Area", isOn: Binding(get: { current.flatMap { DisplayModes.showsNotch($0, in: all) } ?? false },
                                               set: { _ in modes.toggleNotch(on: display) }))
                .help(Text("Use the area beside the camera housing"))
        case .xdr:
            Toggle("XDR", isOn: Binding(get: { manager.profile(for: display).xdrBoost },
                                        set: { XDRController.shared.setEnabled($0, for: display) }))
                .help(Text("Let the brightness dial go past 100%"))
        default:
            EmptyView()
        }
    }

    private var moreMenu: some View {
        Menu {
            Toggle("Show in a Floating Window", isOn: Binding(get: { showsPicture }, set: { _ in DisplayShortcuts.perform(.pictureInPicture, on: display) }))
            Button("More Settings…") { WindowPresenter.show(display) }
            if hasMoreMenu {
                Divider()
                changes
            }
        } label: {
            Image(systemName: "ellipsis.circle").font(.system(size: 13))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .foregroundStyle(Theme.faintText)
        .help(Text("More for this display"))
        .accessibilityLabel(Text("More for this display"))
    }

    /// What `DisplayPanelControl.more` adds to the menu.
    @ViewBuilder
    private var changes: some View {
        if showsRotation {
            Picker("Rotation", selection: Binding(get: { display.rotation }, set: { ConfigurationController.setRotation($0, on: display) })) {
                ForEach([0, 90, 180, 270], id: \.self) { Text(verbatim: "\($0)°").tag($0) }
            }
        }
        if manager.displays.count > 1 {
            if !display.isMain && display.mirrorOf == nil {
                Button("Make This the Main Display") { ConfigurationController.setMain(display) }
            }
            MirrorPicker(display: display)
        }
        if canSwitchOff {
            Divider()
            Button("Switch Off") { ConnectionController.shared.disconnect(display) }
        }
    }

    @ViewBuilder
    private var resolutionMenu: some View {
        let all = modes.modes(of: display.id)
        if let current = modes.current(of: display.id) {
            let favorites = manager.profile(for: display).favoriteModes
            let list = favorites.isEmpty ? Array(DisplayModes.sliderResolutions(like: current, in: all).reversed()) : favorites
            Menu {
                ForEach(list, id: \.self) { resolution in
                    Button {
                        modes.setResolution(resolution, on: display)
                    } label: {
                        if resolution == current.resolution {
                            Label { Text(verbatim: label(resolution)) } icon: { Image(systemName: "checkmark") }
                        } else {
                            Text(verbatim: label(resolution))
                        }
                    }
                }
            } label: {
                Text(verbatim: current.resolution.label)
            }
            .fixedSize()
        }
    }

    private func label(_ resolution: DisplayResolution) -> String {
        resolution.isHiDPI ? "\(resolution.label) HiDPI" : resolution.label
    }

    @ViewBuilder
    private var rateMenu: some View {
        let all = modes.modes(of: display.id)
        if let current = modes.current(of: display.id) {
            let rates = DisplayModes.refreshRates(for: current.resolution, in: all)
            if rates.count > 1 {
                Menu {
                    ForEach(rates, id: \.self) { rate in
                        let name = DisplayModes.rateLabel(rate, like: current, in: all)
                        Button { modes.setRefreshRate(rate, on: display) } label: {
                            if rate == current.roundedRate {
                                Label { Text(verbatim: name) } icon: { Image(systemName: "checkmark") }
                            } else {
                                Text(verbatim: name)
                            }
                        }
                    }
                } label: {
                    Text(verbatim: DisplayModes.rateLabel(current.roundedRate, like: current, in: all))
                }
                .fixedSize()
                .help(Text("Refresh rate"))
            }
        }
    }

    private var inputMenu: some View {
        let names = manager.profile(for: display).inputNames
        return Menu {
            ForEach(DDCInput.common) { input in
                Button { ddc.setInput(input, on: display) } label: { Text(verbatim: names[input.value] ?? input.standardName) }
            }
        } label: {
            Text("Input")
        }
        .fixedSize()
    }

    @ViewBuilder
    private var presetMenu: some View {
        let presets = DisplayPrivateAPIs.presets(of: display.id)
        if !presets.all.isEmpty {
            Menu {
                ForEach(presets.all) { preset in
                    Button { ConfigurationController.setPreset(preset.id, on: display) } label: { Text(verbatim: preset.name) }
                }
            } label: {
                Text("Preset")
            }
            .fixedSize()
        }
    }
}
