import ScreenHelmCore
import SwiftUI

/// A display's brightness as the helm of the app's icon: turned by dragging,
/// with the arrow keys, or as a slider in VoiceOver. The figure in the
/// middle is in nits where they can be read, a percentage otherwise.
struct BrightnessDial: View {
    enum Size {
        /// On the Displays page.
        case page
        /// In the menu bar panel.
        case panel

        var side: CGFloat { self == .page ? 196 : 128 }
        var radius: CGFloat { self == .page ? 84 : 50 }
        var figure: CGFloat { self == .page ? 38 : 23 }
        var unit: CGFloat { self == .page ? 13 : 11.5 }
    }

    let display: DisplayInfo
    var size = Size.page
    private let brightness = BrightnessController.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var isFocused: Bool
    /// The share under the pointer while dragging; nil for a drag that
    /// began in the middle, where a point says nothing about the angle.
    @State private var dragged: Double?
    @State private var isDragging = false

    private static let lineWidth: CGFloat = 12

    var body: some View {
        let maximum = brightness.maximum(for: display)
        let value = brightness.value(for: display)
        let share = min(1, value / maximum)
        let isLocked = brightness.locked.contains(display.id)
        let figure = Self.figure(value, nits: brightness.nits(for: display))
        ZStack {
            arc(1).stroke(Theme.track, style: stroke)
            if share > 0 {
                arc(share).stroke(Theme.accent, style: stroke)
                // Past 100%, the part XDR boost adds.
                if value > 1 { arc(share, from: 1 / maximum).stroke(Theme.boost, style: stroke) }
            }
            ForEach(0..<HelmDial.ticks, id: \.self) { spoke($0, share: share) }
            if maximum > 1, size == .page {
                Text(verbatim: "100%").font(.system(size: 10, weight: .medium)).foregroundStyle(Theme.faintText)
                    .offset(y: -size.radius + 34)
            }
            knob(share, isLocked: isLocked)
            VStack(spacing: 0) {
                Text(verbatim: figure.number).font(.system(size: size.figure, weight: .bold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(Theme.text)
                Text(verbatim: figure.unit).font(.system(size: size.unit, weight: .medium)).foregroundStyle(Theme.faintText)
            }
        }
        .frame(width: size.side, height: size.side)
        .animation(isDragging || reduceMotion ? nil : .easeOut(duration: 0.2), value: share)
        .contentShape(Circle())
        .gesture(turn(maximum: maximum, share: share))
        .focusable(!isLocked, interactions: .edit)
        .focused($isFocused)
        .focusEffectDisabled()
        .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow, .home, .end], phases: [.down, .repeat]) { press in
            switch press.key {
            case .home: brightness.set(0, for: display)
            case .end: brightness.set(maximum, for: display)
            default:
                brightness.step(display, up: press.key == .rightArrow || press.key == .upArrow, fine: press.modifiers.contains(.shift))
            }
            return .handled
        }
        .disabled(isLocked)
        .help(isLocked ? Text("The reference preset in use holds the brightness in place.") : Text(verbatim: ""))
        .accessibilityRepresentation {
            Slider(value: Binding(get: { value }, set: { brightness.set($0, for: display) }), in: 0...maximum, step: 1.0 / 16) {
                Text("Brightness of \(DisplayManager.shared.name(of: display))")
            }
            .accessibilityValue(Text(verbatim: "\(figure.number) \(figure.unit)"))
            .disabled(isLocked)
        }
    }

    /// The number and its unit.
    static func figure(_ value: Double, nits: Double?) -> (number: String, unit: String) {
        if let nits { return ("\(Int(nits.rounded()))", "nits") }
        return ("\(Int((min(1, value) * 100).rounded()))", "%")
    }

    // MARK: Drawing

    private var stroke: StrokeStyle { StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round) }

    /// A part of the arc. A circle's path starts at three o'clock, a quarter past the top.
    private func arc(_ share: Double, from start: Double = 0) -> some Shape {
        Circle()
            .inset(by: size.side / 2 - size.radius)
            .trim(from: start * HelmDial.sweep / 360, to: max(start, share) * HelmDial.sweep / 360)
            .rotation(.degrees(HelmDial.start - 90))
    }

    private func spoke(_ tick: Int, share: Double) -> some View {
        // Both ends and the middle are longer.
        let length: CGFloat = tick % 4 == 0 ? 10 : 6
        return Capsule()
            .fill(HelmDial.isLit(tick: tick, share: share) ? Theme.accentText : Theme.strongLine)
            .frame(width: 2.5, height: length)
            .offset(y: -(size.radius - 14) + length / 2)
            .rotationEffect(.degrees(HelmDial.angle(of: Double(tick) / Double(HelmDial.ticks - 1))))
    }

    private func knob(_ share: Double, isLocked: Bool) -> some View {
        ZStack {
            // Where the arrow keys go.
            Circle().fill(Theme.accent.opacity(isFocused ? 0.35 : 0)).frame(width: 36, height: 36)
            Circle().fill(.white).overlay(Circle().strokeBorder(Theme.accent, lineWidth: 3)).frame(width: 25, height: 25)
            if isLocked { Image(systemName: "lock.fill").font(.system(size: 10)).foregroundStyle(Theme.onAccent) }
        }
        .rotationEffect(.degrees(-HelmDial.angle(of: share)))
        .offset(y: -size.radius)
        .rotationEffect(.degrees(HelmDial.angle(of: share)))
    }

    // MARK: Dragging

    private func turn(maximum: Double, share: Double) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { drag in
                func offset(_ point: CGPoint) -> CGPoint { CGPoint(x: point.x - size.side / 2, y: point.y - size.side / 2) }
                if !isDragging {
                    isDragging = true
                    let start = offset(drag.startLocation)
                    dragged = hypot(start.x, start.y) > size.radius * 0.6 ? HelmDial.share(x: start.x, y: start.y) : nil
                }
                guard let previous = dragged else { return }
                let point = offset(drag.location)
                let next = HelmDial.dragged(from: previous, to: HelmDial.share(x: point.x, y: point.y))
                dragged = next
                brightness.set(next * maximum, for: display)
            }
            .onEnded { _ in
                isDragging = false
                dragged = nil
            }
    }
}
