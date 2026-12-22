import ScreenHelmCore
@preconcurrency import ScreenCaptureKit
import SwiftUI

/// A new virtual screen, of a common shape or a real display's.
struct NewVirtualScreenMenu<Title: View>: View {
    @ViewBuilder let title: Title
    private let controller = VirtualScreenController.shared
    private let manager = DisplayManager.shared

    var body: some View {
        Menu {
            ForEach(VirtualScreen.templates) { template in
                Button { controller.add(template) } label: { Text(verbatim: template.id) }
            }
            let real = manager.displays.filter { $0.kind != .virtual }
            if !real.isEmpty {
                Divider()
                ForEach(real) { display in
                    Button("In the Shape of \(manager.name(of: display))") { controller.addMatching(display) }
                }
            }
        } label: {
            title
        }
        .menuIndicator(.hidden)
        .disabled(!controller.isAvailable)
        .help(Text("New Virtual Screen"))
    }
}

extension VirtualScreenController {
    func add(_ template: VirtualScreen.Template) {
        add(name: String(localized: "Virtual Screen \(screens.count + 1)", bundle: AppLocale.bundle),
            pixelWidth: template.pixelWidth, pixelHeight: template.pixelHeight)
    }

    /// The pixels of a screen in the shape of `display`; nil without its native size.
    func matchingSize(_ display: DisplayInfo) -> (pixelWidth: Int, pixelHeight: Int)? {
        ModeController.shared.modes(of: display.id).first(where: \.isNative).map {
            VirtualScreen.matching(width: $0.pixelWidth, height: $0.pixelHeight, longSide: 3840)
        }
    }

    func addMatching(_ display: DisplayInfo) {
        guard let size = matchingSize(display) else { return }
        add(name: String(localized: "Like \(DisplayManager.shared.name(of: display))", bundle: AppLocale.bundle),
            pixelWidth: size.pixelWidth, pixelHeight: size.pixelHeight, matchedDisplay: display.key)
    }
}

/// The Virtual Screens page: the screens made, each to connect, change or
/// delete, and the shapes to start a new one from.
struct VirtualScreensPage: View {
    @Bindable private var viewModel = SettingsViewModel.shared
    private let controller = VirtualScreenController.shared
    private let manager = DisplayManager.shared
    @State private var width: CGFloat = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                DisplayNotices(asCard: true)
                if !controller.isAvailable {
                    Label("This version of macOS doesn't offer the call this needs.", systemImage: "info.circle").foregroundStyle(Theme.softText)
                } else {
                    ForEach(controller.screens) { VirtualScreenCard(screen: $0, sideBySide: width >= 840) }
                    shapes
                    CardRow(title: "Make one when no display is connected",
                            detail: "For a Mac used without a monitor: screen sharing then has a desktop of a proper size.", isLast: true) {
                        Toggle("Make one when no display is connected", isOn: $viewModel.settings.displaysHeadlessScreen)
                            .toggleStyle(.switch).controlSize(.small).tint(Theme.accent).labelsHidden()
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 6)
                    .card()
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 4)
            .padding(.bottom, 20)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
        .background(Theme.page)
        .toolbar {
            MainToolbarItem {
                NewVirtualScreenMenu { Label("New screen", systemImage: "plus") }
            }
        }
    }

    private var shapes: some View {
        VStack(alignment: .leading, spacing: 11) {
            VStack(alignment: .leading, spacing: 4) {
                CardTitle("Start from a shape")
                Text("A virtual screen is a display with nothing plugged in: somewhere to mirror to, to share in a call, or to show in a picture-in-picture window. It lasts while ScreenHelm runs. Protected video doesn't play on one.")
                    .font(.system(size: 12)).foregroundStyle(Theme.faintText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 210), spacing: 14)], spacing: 14) {
                ForEach(VirtualScreen.templates) { template in
                    shape(Text(template.name), width: template.pixelWidth, height: template.pixelHeight) { controller.add(template) }
                }
                ForEach(manager.displays.filter { $0.kind != .virtual }) { display in
                    if let size = controller.matchingSize(display) {
                        shape(Text("Like \(manager.name(of: display))"), width: size.pixelWidth, height: size.pixelHeight) { controller.addMatching(display) }
                    }
                }
            }
        }
    }

    /// One shape, with the size in points it gives: half its pixels, all of them sharp.
    private func shape(_ name: Text, width: Int, height: Int, add: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(Theme.strongLine, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                .aspectRatio(CGFloat(width) / CGFloat(height), contentMode: .fit)
                .frame(maxWidth: 170, maxHeight: 108)
                .frame(maxWidth: .infinity)
                .frame(height: 136)
                .background(Theme.inset, in: Rectangle())
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    name.font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.text)
                    Text(verbatim: "\(width / 2) × \(height / 2)").font(.system(size: 12.5)).monospacedDigit().foregroundStyle(Theme.faintText)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
                Button("Add", action: add).glassButton().accessibilityLabel(Text("Add") + Text(verbatim: " ") + name)
            }
            .padding(.leading, 16)
            .padding(.trailing, 14)
            .padding(.vertical, 13)
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .card()
    }
}

extension VirtualScreen.Template {
    /// What the shape is commonly called.
    var name: LocalizedStringKey {
        switch (pixelWidth, pixelHeight) {
        case (3840, 2160): "Full HD"
        case (5120, 2880): "QHD"
        case (5120, 2160): "Ultrawide"
        case (7680, 2160): "Super ultrawide"
        case (2160, 3840): "Portrait"
        // The shape itself, as "16:10".
        default: LocalizedStringKey(String(id.prefix { $0 != " " }))
        }
    }
}

private struct VirtualScreenCard: View {
    let screen: VirtualScreen
    /// The picture beside the settings rather than above them.
    let sideBySide: Bool
    private let controller = VirtualScreenController.shared
    private let manager = DisplayManager.shared
    private let streams = StreamController.shared
    @State private var name = ""
    @State private var width = ""
    @State private var height = ""
    @State private var confirmDelete = false

    private var display: DisplayInfo? { controller.connected[screen.id].flatMap(manager.display) }
    private var isConnected: Bool { controller.connected[screen.id] != nil }

    var body: some View {
        let arrangement = sideBySide ? AnyLayout(HStackLayout(alignment: .top, spacing: 26)) : AnyLayout(VStackLayout(spacing: 18))
        arrangement {
            picture
            settings
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 20)
        .card()
        .onAppear { load() }
        .onChange(of: screen) { _, _ in load() }
        .confirmationDialog("Delete this virtual screen?", isPresented: $confirmDelete) {
            Button("Delete", role: .destructive) { controller.delete(screen.id) }
        }
    }

    private var picture: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return ZStack {
            if let id = controller.connected[screen.id] {
                ScreenPreview(display: id)
            } else {
                Text("Not connected").font(.system(size: 14, weight: .medium)).foregroundStyle(Theme.softText)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(isConnected ? Theme.chosenScreen : Theme.inset)
        .clipShape(shape)
        .overlay {
            if isConnected {
                shape.strokeBorder(Theme.bezel, lineWidth: 6)
            } else {
                shape.strokeBorder(Theme.strongLine, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
            }
        }
        .aspectRatio(CGFloat(screen.pixelWidth) / CGFloat(screen.pixelHeight), contentMode: .fit)
        .frame(maxWidth: sideBySide ? 360 : .infinity, maxHeight: 224)
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                TextField("Name", text: $name).textFieldStyle(.plain).labelsHidden()
                    .font(.system(size: 21, weight: .bold)).foregroundStyle(Theme.text)
                    .onSubmit { change { $0.name = name } }
                if isConnected {
                    Badge(title: Text("Connected"), systemImage: "checkmark", color: Theme.good, background: Theme.goodWash).fixedSize()
                }
                Toggle("Connected", isOn: Binding(get: { isConnected }, set: { controller.setConnected($0, screen.id) }))
                    .toggleStyle(.switch).controlSize(.small).tint(Theme.accent).labelsHidden()
            }
            .padding(.bottom, 8)
            CardRow(title: "Size in pixels") {
                HStack(spacing: 4) {
                    TextField("Width", text: $width).frame(width: 58).multilineTextAlignment(.trailing).onSubmit { applySize() }
                    Text(verbatim: "×").foregroundStyle(Theme.faintText)
                    TextField("Height", text: $height).frame(width: 58).multilineTextAlignment(.trailing).onSubmit { applySize() }
                    chip("HiDPI", isOn: Binding(get: { screen.hiDPI }, set: { on in change { $0.hiDPI = on } })).padding(.leading, 6)
                }
                .labelsHidden()
            }
            CardRow(title: "Refresh rates") {
                HStack(spacing: 5) {
                    ForEach([60, 120, 144, 240], id: \.self) { rate in
                        chip("\(rate)", isOn: Binding(
                            get: { screen.refreshRates.contains(rate) },
                            set: { on in
                                change { screen in
                                    screen.refreshRates.removeAll { $0 == rate }
                                    if on { screen.refreshRates.append(rate) }
                                    if screen.refreshRates.isEmpty { screen.refreshRates = [60] }
                                }
                            }
                        ))
                    }
                }
            }
            CardRow(title: "HDR", isLast: !screen.hdr) {
                Toggle("HDR", isOn: Binding(get: { screen.hdr }, set: { on in change { $0.hdr = on } })).toggleStyle(.switch).controlSize(.small).tint(Theme.accent).labelsHidden()
            }
            if screen.hdr {
                Label("Experimental: macOS is told the screen is HDR, with no way here to check that it took it.", systemImage: "flask")
                    .font(.system(size: 12)).foregroundStyle(Theme.faintText).padding(.vertical, 6)
            }
            FlowLayout(spacing: 8, alignment: .leading) {
                if let display {
                    let shown = streams.configs.contains {
                        $0.source == .display(display.key) && $0.target == .floatingWindow && streams.running.contains($0.id)
                    }
                    Button { DisplayShortcuts.perform(.pictureInPicture, on: display) } label: {
                        Label(shown ? "Close its window" : "Show in a window", systemImage: "pip")
                    }
                    if display.mirrorOf != nil {
                        Button { ConfigurationController.setMirror(of: display, to: nil) } label: { Label("Stop mirroring", systemImage: "rectangle.on.rectangle.slash") }
                    } else if let main = manager.displays.first(where: \.isMain), main.id != display.id {
                        Button { ConfigurationController.setMirror(of: display, to: main) } label: { Label("Mirror to it", systemImage: "rectangle.on.rectangle") }
                            .help(Text("Show a copy of \(manager.name(of: main)) on this screen"))
                    }
                }
                Button(role: .destructive) { confirmDelete = true } label: { Label("Delete…", systemImage: "trash").foregroundStyle(Theme.danger) }
            }
            .glassButton()
            .padding(.top, 12)
            if let id = controller.connected[screen.id] {
                Text("Connected as display \(String(id)). Its resolution and place are set like any other display's.")
                    .font(.system(size: 12)).foregroundStyle(Theme.faintText).padding(.top, 8)
            }
        }
    }

    /// Several may be on, so each is a button of its own, not a part of a segmented control.
    private func chip(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(verbatim: title).font(.system(size: 12, weight: isOn.wrappedValue ? .semibold : .regular)).monospacedDigit()
                .foregroundStyle(isOn.wrappedValue ? Theme.accentText : Theme.softText)
                .padding(.horizontal, 9)
                .frame(height: 25)
                .background(isOn.wrappedValue ? Theme.accentWash : Theme.inset, in: Capsule())
                .overlay(Capsule().strokeBorder(isOn.wrappedValue ? Theme.accentText : Theme.line))
        }
        .toggleStyle(.button)
        .buttonStyle(.plain)
        .fixedSize()
    }

    private func load() {
        name = screen.name
        width = String(screen.pixelWidth)
        height = String(screen.pixelHeight)
    }

    private func change(_ edit: (inout VirtualScreen) -> Void) {
        var updated = screen
        edit(&updated)
        controller.update(updated)
        load()
    }

    private func applySize() {
        guard let width = Int(width), let height = Int(height) else { return load() }
        change {
            $0.pixelWidth = width
            $0.pixelHeight = height
        }
    }
}

/// A small picture of a display, taken once a second while the window can
/// be seen. Only with the Screen Recording permission already given: it
/// never asks for it.
private struct ScreenPreview: View {
    let display: CGDirectDisplayID
    private let permissions = Permissions.shared
    @State private var image: CGImage?

    var body: some View {
        ZStack {
            if let image {
                Image(decorative: image, scale: 1).resizable().aspectRatio(contentMode: .fill)
            } else if !permissions.screenRecording {
                Text("A live picture needs the Screen Recording permission.").font(.system(size: 12.5)).multilineTextAlignment(.center)
                    .foregroundStyle(Theme.screenText).padding(16)
            }
        }
        .accessibilityHidden(true)
        .task(id: "\(display) \(permissions.screenRecording)") {
            image = nil
            guard permissions.screenRecording,
                  let content = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true),
                  let source = content.displays.first(where: { $0.displayID == display }) else { return }
            let filter = SCContentFilter(display: source, excludingWindows: [])
            let configuration = SCStreamConfiguration()
            configuration.width = 720
            configuration.height = 720 * source.height / max(1, source.width)
            while !Task.isCancelled {
                if WindowPresenter.mainWindows(in: NSApp.windows).contains(where: { $0.occlusionState.contains(.visible) }) {
                    image = try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
                }
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }
}

/// On a real display's tab: more sharp resolutions through a system file.
struct ScalingSection: View {
    let display: DisplayInfo
    @State private var status = OverrideInstaller.Status(installed: false, byScreenHelm: false, sizes: [])
    @State private var extraText = ""
    @State private var message: LocalizedStringKey?

    private var extra: [ScaledResolutions.Size] {
        extraText.split(whereSeparator: { ",; \n".contains($0) }).compactMap { part in
            let numbers = part.lowercased().split(whereSeparator: { "x×".contains($0) }).compactMap { Int($0) }
            return numbers.count == 2 && numbers[0] >= 320 && numbers[1] >= 200 ? ScaledResolutions.Size(width: numbers[0], height: numbers[1]) : nil
        }
    }

    var body: some View {
        let sizes = OverrideInstaller.sizes(for: display, extra: extra)
        Section {
            Text("macOS offers a handful of sharp resolutions for a display. ScreenHelm can add many more in between, in the display's own shape, for a finer choice between larger text and more space. They are added to a system file for this model of display, so they stay after ScreenHelm is gone, until removed here.")
                .font(.caption).foregroundStyle(.secondary)
            Label("Experimental: the file follows Apple's own for this Mac's display, but installing it has not been tried yet.", systemImage: "flask")
                .font(.callout).foregroundStyle(.secondary)
            if let first = sizes.first, let last = sizes.last {
                // As text, so the numbers aren't given thousands separators.
                let smallest = "\(first.width) × \(first.height)", largest = "\(last.width) × \(last.height)"
                LabeledContent("To add") { Text("\(sizes.count) sizes, from \(smallest) to \(largest)") }
            }
            LabeledContent("Also add") {
                TextField("Sizes", text: $extraText, prompt: Text(verbatim: "1600x1000, 2048x1280")).labelsHidden().multilineTextAlignment(.trailing)
            }
            HStack {
                if status.byScreenHelm {
                    Label("Installed: \(status.sizes.count) sizes in the file.", systemImage: "checkmark.seal").foregroundStyle(.secondary)
                } else if status.installed {
                    Label("Another tool's file is installed for this display. ScreenHelm adds to it and can put it back.", systemImage: "doc.badge.gearshape")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if status.byScreenHelm {
                    Button("Remove…") {
                        message = OverrideInstaller.remove(for: display) ? "Removed. The resolutions go after a restart." : "Nothing was changed."
                        status = OverrideInstaller.status(for: display)
                    }
                }
                Button(status.byScreenHelm ? "Install Again…" : "Install…") {
                    message = OverrideInstaller.install(sizes, for: display)
                        ? (display.kind == .builtIn ? "Installed. Restart the Mac to see the new resolutions."
                                                    : "Installed. Unplug the display and plug it back in, or restart the Mac, to see the new resolutions.")
                        : "Nothing was installed."
                    status = OverrideInstaller.status(for: display)
                }
                .disabled(sizes.isEmpty)
            }
            if let message { Text(message).font(.callout) }
        } header: {
            Text("More Resolutions")
        } footer: {
            Text("macOS asks for an administrator's password each time. The file applies to every display of this model and every user of this Mac. A resolution can't be larger than the panel itself.")
        }
        .onAppear { status = OverrideInstaller.status(for: display) }
        .onChange(of: display.id) { _, _ in status = OverrideInstaller.status(for: display) }
    }
}

/// A slider through the sizes of the display's current shape.
struct ResolutionSlider: View {
    let display: DisplayInfo
    private let modes = ModeController.shared
    @State private var position: Double?

    var body: some View {
        let all = modes.modes(of: display.id)
        if let current = modes.current(of: display.id) {
            let steps = DisplayModes.sliderResolutions(like: current, in: all)
            if steps.count > 2, let index = steps.firstIndex(of: current.resolution) {
                let shown = position ?? Double(index)
                HStack(spacing: 10) {
                    Image(systemName: "textformat.size.larger").foregroundStyle(.secondary)
                    Slider(value: Binding(get: { shown }, set: { position = $0 }), in: 0...Double(steps.count - 1), step: 1) { editing in
                        // Applied when the slider is let go: every stop on the way would blank the screen.
                        guard !editing, let position else { return }
                        self.position = nil
                        let target = steps[min(steps.count - 1, max(0, Int(position.rounded())))]
                        if target != current.resolution { modes.setResolution(target, on: display) }
                    }
                    .labelsHidden()
                    Image(systemName: "rectangle.expand.vertical").foregroundStyle(.secondary)
                    Text(verbatim: steps[min(steps.count - 1, max(0, Int(shown.rounded())))].label).monospacedDigit()
                        .frame(minWidth: 96, alignment: .trailing)
                }
            }
        }
    }
}
