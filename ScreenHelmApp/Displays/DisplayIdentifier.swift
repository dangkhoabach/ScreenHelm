import AppKit
import ScreenHelmCore
import SwiftUI

/// Shows each display's name on the display itself for a moment, to tell
/// which is which on the desk.
@MainActor
final class DisplayIdentifier {
    static let shared = DisplayIdentifier()
    static let seconds = 3.0

    private var panels: [NSPanel] = []
    private var hide: DispatchWorkItem?

    private init() {}

    var isShowing: Bool { !panels.isEmpty }

    /// What is written on the screen of `id`: its own name, then those of
    /// the displays that show a copy of it.
    static func names(on id: CGDirectDisplayID, among displays: [DisplayInfo], name: (DisplayInfo) -> String) -> [String] {
        (displays.filter { $0.id == id } + displays.filter { $0.mirrorOf == id }).map(name)
    }

    func show() {
        close()
        let manager = DisplayManager.shared
        for screen in NSScreen.screens {
            guard let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value else { continue }
            let names = Self.names(on: id, among: manager.displays, name: manager.name)
            guard !names.isEmpty else { continue }
            let mode = ModeController.shared.current(of: id)
            let hosting = NSHostingView(rootView: IdentifierCard(
                names: names, detail: mode.map { "\($0.resolution.label) · \($0.roundedRate) Hz" } ?? "",
                isMain: manager.displays.count > 1 && manager.display(id)?.isMain == true
            ).environment(\.locale, AppLocale.selected.locale))
            let size = hosting.fittingSize
            // Measured once: a hosting view that keeps sizing its window does so
            // from inside a layout pass, which AppKit ends with an exception.
            hosting.sizingOptions = []
            let panel = NSPanel(contentRect: NSRect(x: screen.frame.midX - size.width / 2, y: screen.frame.midY - size.height / 2,
                                                    width: size.width, height: size.height),
                                styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
            panel.isReleasedWhenClosed = false
            panel.level = .statusBar
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
            panel.ignoresMouseEvents = true
            panel.isOpaque = false
            panel.backgroundColor = .clear
            let content = NSView(frame: NSRect(origin: .zero, size: size))
            hosting.frame = content.bounds
            hosting.autoresizingMask = [.width, .height]
            content.addSubview(hosting)
            panel.contentView = content
            panel.orderFrontRegardless()
            panels.append(panel)
        }
        let work = DispatchWorkItem { [weak self] in self?.close() }
        hide = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.seconds, execute: work)
    }

    func close() {
        hide?.cancel()
        hide = nil
        panels.forEach { $0.orderOut(nil) }
        panels = []
    }
}

private struct IdentifierCard: View {
    let names: [String]
    let detail: String
    let isMain: Bool

    var body: some View {
        VStack(spacing: 8) {
            ForEach(names, id: \.self) { Text(verbatim: $0).font(.system(size: 54, weight: .bold)).lineLimit(1) }
            Text(verbatim: detail).font(.system(size: 24, weight: .medium)).monospacedDigit().foregroundStyle(Theme.screenDetail)
            if isMain { Text("Main display").font(.system(size: 18, weight: .medium)).foregroundStyle(Theme.screenDetail) }
        }
        .foregroundStyle(Theme.screenText)
        .padding(.horizontal, 56)
        .padding(.vertical, 40)
        .background(Theme.chosenScreen, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 32, style: .continuous).strokeBorder(Theme.accent, lineWidth: 4))
    }
}
