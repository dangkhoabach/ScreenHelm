import CoreGraphics
import Testing
@testable import ScreenHelmCore

@Suite struct HelmDialTests {
    @Test func theArcRunsFromLowerLeftToLowerRight() {
        #expect(HelmDial.angle(of: 0) == -135)
        #expect(HelmDial.angle(of: 0.5) == 0)
        #expect(HelmDial.angle(of: 1) == 135)
        #expect(HelmDial.angle(of: 1.4) == 135)
    }

    @Test func aPointAsksForTheShareUnderIt() {
        #expect(abs(HelmDial.share(x: 0, y: -80) - 0.5) < 0.0001)
        #expect(abs(HelmDial.share(x: -80, y: 0) - 1.0 / 6) < 0.0001)
        #expect(abs(HelmDial.share(x: 80, y: 0) - 5.0 / 6) < 0.0001)
        // Below, in the opening: the nearer end.
        #expect(HelmDial.share(x: -5, y: 80) == 0)
        #expect(HelmDial.share(x: 5, y: 80) == 1)
    }

    @Test func everyShareComesBackFromItsAngle() {
        for step in 0...20 {
            let share = Double(step) / 20
            let radians = HelmDial.angle(of: share) * .pi / 180
            #expect(abs(HelmDial.share(x: sin(radians) * 50, y: -cos(radians) * 50) - share) < 0.0001)
        }
    }

    @Test func draggingAcrossTheOpeningStaysAtTheEnd() {
        #expect(HelmDial.dragged(from: 0.97, to: 0.02) == 1)
        #expect(HelmDial.dragged(from: 0.03, to: 1) == 0)
        #expect(HelmDial.dragged(from: 0.4, to: 0.45) == 0.45)
    }

    @Test func spokesLightUpToTheValue() {
        #expect((0..<HelmDial.ticks).filter { HelmDial.isLit(tick: $0, share: 0.5) } == [0, 1, 2, 3, 4])
        #expect((0..<HelmDial.ticks).allSatisfy { HelmDial.isLit(tick: $0, share: 1) })
        #expect((0..<HelmDial.ticks).filter { HelmDial.isLit(tick: $0, share: 0) } == [0])
    }
}

@Suite struct DeskLayoutTests {
    private let builtIn = CGRect(x: 0, y: 0, width: 1800, height: 1169)
    private let size = CGSize(width: 1016, height: 330)

    private func fit(_ frames: [CGRect]) -> DeskLayout {
        DeskLayout.fit(frames, in: size, ground: 262, margin: CGSize(width: 48, height: 26), tallest: 212)
    }

    @Test func oneDisplayIsCenteredOnTheGroundAndNotTooTall() {
        let placed = fit([builtIn]).place(builtIn)
        #expect(abs(placed.height - 212) < 0.01)
        #expect(abs(placed.maxY - 262) < 0.01)
        #expect(abs(placed.midX - 508) < 0.01)
    }

    @Test func displaysKeepTheirProportionsAndPlaces() {
        let monitor = CGRect(x: 1800, y: -271, width: 2560, height: 1440)
        let layout = fit([builtIn, monitor])
        let a = layout.place(builtIn), b = layout.place(monitor)
        #expect(abs(b.width / a.width - 2560.0 / 1800) < 0.0001)
        // Side by side as macOS has them, level at the bottom.
        #expect(abs(a.maxX - b.minX) < 0.01)
        #expect(abs(a.maxY - b.maxY) < 0.01 && abs(a.maxY - 262) < 0.01)
    }

    @Test func aStackFitsUnderTheTop() {
        let above = CGRect(x: -380, y: -1440, width: 2560, height: 1440)
        let layout = fit([builtIn, above])
        #expect(layout.place(above).minY >= 25.9)
        #expect(abs(layout.place(builtIn).maxY - 262) < 0.01)
        // The upper one hangs over the lower, which stands on the desk.
        #expect(!DeskLayout.stands(above, among: [builtIn]))
        #expect(DeskLayout.stands(builtIn, among: [above]))
    }

    @Test func nothingConnectedIsNotADivisionByZero() {
        #expect(fit([]).scale == 1)
        #expect(fit([.zero]).scale == 1)
    }
}

@Suite struct ResolutionTileTests {
    private func size(_ width: Int) -> DisplayResolution { DisplayResolution(width: width, height: width / 2, isHiDPI: true) }

    @Test func aShortListIsShownWhole() {
        let steps = [1000, 1200, 1400].map(size)
        #expect(DisplayModes.tiles(of: steps, current: steps[1]) == steps)
    }

    @Test func aLongListKeepsItsEndsAndTheCurrentSize() {
        let steps = stride(from: 1000, through: 2200, by: 100).map(size)
        for current in steps {
            let tiles = DisplayModes.tiles(of: steps, current: current)
            #expect(tiles.count == 5 && Set(tiles).count == 5)
            #expect(tiles.contains(current) && tiles.first == steps.first && tiles.last == steps.last)
            #expect(tiles.map(\.width) == tiles.map(\.width).sorted())
        }
    }
}
