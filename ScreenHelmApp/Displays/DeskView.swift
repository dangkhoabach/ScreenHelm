import ScreenHelmCore
import SwiftUI

/// The displays standing on a desk, to one scale and where macOS has them:
/// click one to choose it, drag it to where it stands. Lines show when
/// edges or centers line up.
struct DeskView: View {
    /// Every display connected, copies of others included.
    let connected: [DisplayInfo]
    @Binding var selection: String?
    private let manager = DisplayManager.shared
    private let modes = ModeController.shared
    private let layout = LayoutGuard.shared
    private let connection = ConnectionController.shared
    /// Where the display being dragged is, in display coordinates.
    @State private var dragging: (id: CGDirectDisplayID, origin: CGPoint)?
    @State private var guides: [ArrangementGeometry.Guide] = []

    private static let height: CGFloat = 330
    private static let surface: CGFloat = 62
    /// Where the feet stand, up from the bottom.
    private static let feet: CGFloat = 34

    private var displays: [DisplayInfo] { connected.filter { $0.mirrorOf == nil } }

    var body: some View {
        GeometryReader { proxy in
            let frames = displays.map(\.bounds)
            // Room for a monitor's stand under the lowest edge; a laptop needs only its base.
            let lowest = frames.map(\.maxY).max() ?? 0
            let room: CGFloat = displays.allSatisfy { $0.kind == .builtIn || $0.bounds.maxY < lowest - 1 } ? 11 : 33
            // From where the displays are, not where one is dragged to: the scale holds still under the pointer.
            let desk = DeskLayout.fit(frames, in: proxy.size, ground: proxy.size.height - Self.feet - room,
                                      margin: CGSize(width: 48, height: 26), tallest: 212)
            ZStack(alignment: .topLeading) {
                ForEach(displays) { stand($0, desk: desk, height: proxy.size.height) }
                ForEach(guides, id: \.self) { line($0, desk: desk, size: proxy.size) }
                ForEach(displays) { display in
                    let frame = Self.drawn(currentFrame(of: display), on: desk)
                    screen(display, size: frame.size)
                        .offset(x: frame.minX, y: frame.minY)
                        .simultaneousGesture(drag(display, scale: desk.scale))
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            .coordinateSpace(name: "desk")
        }
        .frame(height: Self.height)
        .background(alignment: .bottom) { Theme.inset.frame(height: Self.surface) }
        .overlay(alignment: .top) { asides }
        .overlay(alignment: .bottom) {
            if displays.count > 1 {
                Text("Drag a screen to where it stands on your desk").font(.system(size: 12.5)).foregroundStyle(Theme.faintText)
                    .padding(.bottom, 9)
                    .allowsHitTesting(false)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .card(cornerRadius: 20)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Your desk"))
    }

    // MARK: Displays that aren't on the desk

    /// Those showing a copy of another, and those switched off.
    @ViewBuilder
    private var asides: some View {
        let copies = connected.filter { $0.mirrorOf != nil }
        if !copies.isEmpty || !connection.disconnected.isEmpty {
            FlowLayout(alignment: .leading) {
                ForEach(copies) { display in
                    Button { selection = display.key } label: {
                        Label { Text("\(manager.name(of: display)), a copy") } icon: { Image(systemName: "rectangle.on.rectangle") }
                    }
                    .buttonStyle(AsideStyle(isChosen: display.key == selection))
                    .accessibilityAddTraits(display.key == selection ? .isSelected : [])
                }
                ForEach(connection.disconnected) { entry in
                    Button { connection.reconnect(entry.id) } label: {
                        Label { Text("Switch On \(entry.name)") } icon: { Image(systemName: "power") }
                    }
                    .buttonStyle(AsideStyle(isChosen: false))
                }
            }
            .padding(12)
        }
    }

    // MARK: Drawing

    /// Where a display is drawn: a little inside its place, since displays
    /// that touch would run into one another.
    private static func drawn(_ frame: CGRect, on desk: DeskLayout) -> CGRect {
        let placed = desk.place(frame)
        return placed.insetBy(dx: 5, dy: 5 * placed.height / max(1, placed.width))
    }

    private func currentFrame(of display: DisplayInfo) -> CGRect {
        guard let dragging, dragging.id == display.id else { return display.bounds }
        return CGRect(origin: dragging.origin, size: display.bounds.size)
    }

    private func line(_ guide: ArrangementGeometry.Guide, desk: DeskLayout, size: CGSize) -> some View {
        Path { path in
            if guide.vertical {
                let x = guide.position * desk.scale + desk.offset.x
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
            } else {
                let y = guide.position * desk.scale + desk.offset.y
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
            }
        }
        .stroke(Theme.accentText, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
    }

    /// What holds a display up, down to the desk. A virtual screen has nothing to hold.
    @ViewBuilder
    private func stand(_ display: DisplayInfo, desk: DeskLayout, height: CGFloat) -> some View {
        let frame = currentFrame(of: display)
        let others = displays.filter { $0.id != display.id }.map(currentFrame)
        if display.kind != .virtual, DeskLayout.stands(frame, among: others) {
            let placed = Self.drawn(frame, on: desk), feet = height - Self.feet
            let isLaptop = display.kind == .builtIn
            if isLaptop {
                UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 9, bottomTrailingRadius: 9, topTrailingRadius: 3)
                    .fill(Theme.track)
                    .frame(width: placed.width * 1.19, height: 11)
                    .offset(x: placed.midX - placed.width * 0.595, y: placed.maxY)
            }
            let neckTop = placed.maxY + (isLaptop ? 11 : 0)
            if feet - neckTop > 8 {
                Rectangle().fill(Theme.track)
                    .frame(width: 30, height: feet - 7 - neckTop)
                    .offset(x: placed.midX - 15, y: neckTop)
                Capsule().fill(Theme.track)
                    .frame(width: min(104, placed.width * 0.6), height: 7)
                    .offset(x: placed.midX - min(104, placed.width * 0.6) / 2, y: feet - 7)
            }
        }
    }

    private func screen(_ display: DisplayInfo, size: CGSize) -> some View {
        let isChosen = display.key == selection
        let name = manager.name(of: display)
        let detail = modes.current(of: display.id).map { "\($0.resolution.label) · \($0.roundedRate) Hz" } ?? ""
        let shape = RoundedRectangle(cornerRadius: min(13, size.height * 0.12), style: .continuous)
        return Button { selection = display.key } label: {
            VStack(spacing: 2) {
                Text(verbatim: name).font(.system(size: 14.5, weight: .semibold)).foregroundStyle(Theme.screenText)
                if size.height > 74 {
                    Text(verbatim: detail).font(.system(size: 12)).monospacedDigit()
                        .foregroundStyle(isChosen ? Theme.screenDetail : Theme.softText)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 12)
            .frame(width: max(1, size.width), height: max(1, size.height))
            .background(isChosen ? Theme.chosenScreen : Theme.screen)
            // The white strip of the menu bar, as System Settings draws it.
            .overlay(alignment: .top) { if display.isMain { Color.white.opacity(0.75).frame(height: 7).padding(.top, 6) } }
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(Theme.bezel, style: StrokeStyle(lineWidth: display.kind == .virtual ? 3 : 6, dash: display.kind == .virtual ? [7, 5] : []))
            }
            .overlay { if isChosen { shape.inset(by: -4).stroke(Theme.accentText, lineWidth: 3) } }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .help(display.isMain ? Text("The display with the white strip is the main one.") : Text(verbatim: ""))
        .accessibilityLabel(Text(verbatim: "\(name), \(detail)"))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    // MARK: Dragging

    private func drag(_ display: DisplayInfo, scale: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .named("desk"))
            .onChanged { value in
                let others = displays.filter { $0.id != display.id }.map(\.bounds)
                // A single display has nowhere else to stand.
                guard !others.isEmpty else { return }
                let proposed = CGPoint(x: display.bounds.minX + value.translation.width / scale,
                                       y: display.bounds.minY + value.translation.height / scale)
                let snapped = ArrangementGeometry.snap(CGRect(origin: proposed, size: display.bounds.size), to: others, tolerance: 14 / scale)
                dragging = (display.id, snapped.origin)
                guides = snapped.guides
            }
            .onEnded { _ in drop() }
    }

    /// The dragged display is set against the nearest other one, so that
    /// the arrangement has no gap, and everything is moved to keep the
    /// main display at the origin.
    private func drop() {
        defer {
            self.dragging = nil
            guides = []
        }
        guard let dragging, let moved = displays.first(where: { $0.id == dragging.id }) else { return }
        let others = displays.filter { $0.id != moved.id }
        guard !others.isEmpty else { return }
        let placed = ArrangementGeometry.attach(CGRect(origin: dragging.origin, size: moved.bounds.size), to: others.map(\.bounds))
        var origins = Dictionary(uniqueKeysWithValues: others.map { ($0.id, $0.bounds.origin) })
        origins[moved.id] = placed.origin
        guard let main = displays.first(where: \.isMain), let mainOrigin = origins[main.id] else { return }
        for (id, origin) in origins { origins[id] = CGPoint(x: origin.x - mainOrigin.x, y: origin.y - mainOrigin.y) }
        // Moving the main display moves all the others instead.
        guard displays.contains(where: { origins[$0.id] != $0.bounds.origin }) else { return }
        layout.arrange(origins)
    }
}

/// The arithmetic of dragging one rectangle among others.
enum ArrangementGeometry {
    struct Guide: Hashable {
        var vertical: Bool
        var position: CGFloat
    }

    static func union(_ rects: [CGRect]) -> CGRect {
        rects.dropFirst().reduce(rects.first ?? .zero) { $0.union($1) }
    }

    /// Pulls a rectangle's edges and center onto those of the others when
    /// they come within `tolerance`, and says along which lines.
    static func snap(_ rect: CGRect, to others: [CGRect], tolerance: CGFloat) -> (origin: CGPoint, guides: [Guide]) {
        var origin = rect.origin
        var guides: [Guide] = []
        func nearest(_ own: [CGFloat], _ targets: [CGFloat]) -> (shift: CGFloat, line: CGFloat)? {
            var best: (shift: CGFloat, line: CGFloat)?
            for value in own {
                for target in targets where abs(target - value) <= tolerance && abs(target - value) < abs(best?.shift ?? .infinity) {
                    best = (target - value, target)
                }
            }
            return best
        }
        if let x = nearest([rect.minX, rect.midX, rect.maxX], others.flatMap { [$0.minX, $0.midX, $0.maxX] }) {
            origin.x += x.shift
            guides.append(Guide(vertical: true, position: x.line))
        }
        if let y = nearest([rect.minY, rect.midY, rect.maxY], others.flatMap { [$0.minY, $0.midY, $0.maxY] }) {
            origin.y += y.shift
            guides.append(Guide(vertical: false, position: y.line))
        }
        return (origin, guides)
    }

    /// Moves a rectangle the shortest way so that it touches one of the
    /// others along an edge without overlapping any: displays can't
    /// overlap or float apart.
    static func attach(_ rect: CGRect, to others: [CGRect]) -> CGRect {
        var best: (rect: CGRect, distance: CGFloat)?
        for other in others {
            // Against each side of `other`, slid along it as far as the drag asked while still touching.
            let alongY = min(max(rect.minY, other.minY - rect.height + 1), other.maxY - 1)
            let alongX = min(max(rect.minX, other.minX - rect.width + 1), other.maxX - 1)
            let candidates = [
                CGRect(x: other.maxX, y: alongY, width: rect.width, height: rect.height),
                CGRect(x: other.minX - rect.width, y: alongY, width: rect.width, height: rect.height),
                CGRect(x: alongX, y: other.maxY, width: rect.width, height: rect.height),
                CGRect(x: alongX, y: other.minY - rect.height, width: rect.width, height: rect.height),
            ]
            for candidate in candidates where !others.contains(where: { $0.intersects(candidate.insetBy(dx: 0.5, dy: 0.5)) }) {
                let distance = hypot(candidate.minX - rect.minX, candidate.minY - rect.minY)
                if distance < (best?.distance ?? .infinity) { best = (candidate, distance) }
            }
        }
        return best?.rect ?? rect
    }
}

/// The displays named above the desk. Solid, so their text reads as well in a
/// window behind others.
private struct AsideStyle: ButtonStyle {
    let isChosen: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: isChosen ? .semibold : .regular))
            .foregroundStyle(isChosen ? Theme.accentText : Theme.softText)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(isChosen ? Theme.accentWash : Theme.inset, in: Capsule())
            .overlay(Capsule().strokeBorder(isChosen ? Theme.accentText : Theme.strongLine))
            .opacity(configuration.isPressed ? 0.75 : 1)
            .contentShape(Capsule())
    }
}
