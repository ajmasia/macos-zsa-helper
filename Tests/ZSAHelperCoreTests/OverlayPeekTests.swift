import Testing
@testable import ZSAHelperCore

/// The key that shows a quiet layer for a moment.
extension OverlayModelTests {
    private var peekKey: MatrixPosition { VoyagerGeometry.keys[38].matrix }

    /// Layer 6 is the auto-mouse one: it stays without holding a key.
    private func startOnAQuietLayer() {
        model.settings.setQuiet(true, layer: 6, in: layout.id)
        model.settings.setPeekKey(38, in: layout.id)
        rest(on: 0)
        rest(on: 6)
    }

    private func tapPeekKey() {
        press(peekKey)
        release(peekKey)
    }

    @Test func showsAQuietLayerForAMoment() {
        startOnAQuietLayer()
        #expect(!model.isVisible)
        tapPeekKey()
        #expect(shownLayer?.index == 6)
        scheduler.advance(by: .milliseconds(2999))
        #expect(shownLayer?.index == 6)
        scheduler.advance(by: .milliseconds(1))
        #expect(!model.isVisible)
    }

    @Test func pressingAgainStartsTheTimeAgain() {
        startOnAQuietLayer()
        model.settings.peekTime = 5
        tapPeekKey()
        scheduler.advance(by: .seconds(4))
        tapPeekKey()
        scheduler.advance(by: .milliseconds(4999))
        #expect(model.isVisible)
        scheduler.advance(by: .milliseconds(1))
        #expect(!model.isVisible)
    }

    @Test func leavingTheLayerHidesItAtOnce() {
        startOnAQuietLayer()
        tapPeekKey()
        report(0)
        #expect(!model.isVisible)
        // What it showed stays while it fades.
        #expect(model.content == .layer(OverlayLayer(layout: layout, index: 6, base: 0)))
        report(6)
        #expect(!model.isVisible)
    }

    @Test func losingTheKeyboardHidesIt() {
        startOnAQuietLayer()
        tapPeekKey()
        report(nil, link: .searching)
        #expect(!model.isVisible)
    }

    @Test func onlyTheChosenKeyShowsIt() {
        startOnAQuietLayer()
        press(VoyagerGeometry.keys[39].matrix)
        #expect(!model.isVisible)
        model.settings.setPeekKey(nil, in: layout.id)
        press(peekKey)
        #expect(!model.isVisible)
    }

    @Test func doesNothingOnTheBaseLayer() {
        startOnAQuietLayer()
        rest(on: 0)
        tapPeekKey()
        #expect(!model.isVisible)
    }

    @Test func doesNothingOnALayerThatShowsOnItsOwn() {
        startOnAQuietLayer()
        rest(on: 0)
        hold(1)
        tapPeekKey()
        #expect(!model.isVisible)
        scheduler.advance(by: .milliseconds(150))
        #expect(shownLayer?.index == 1)
        scheduler.advance(by: .seconds(5))
        #expect(shownLayer?.index == 1)
    }

    @Test func doesNothingWhilePinned() {
        startOnAQuietLayer()
        model.togglePin()
        tapPeekKey()
        model.togglePin()
        #expect(!model.isVisible)
    }

    @Test func pinningTakesOver() {
        startOnAQuietLayer()
        tapPeekKey()
        model.togglePin()
        scheduler.advance(by: .seconds(5))
        #expect(shownLayer?.index == 6)
        model.togglePin()
        #expect(!model.isVisible)
    }

    /// With the overlay never showing on its own, every layer is like a quiet one.
    @Test func showsAnyLayerWhenNoneShowsOnItsOwn() {
        model.settings.showsAutomatically = false
        model.settings.setPeekKey(38, in: layout.id)
        rest(on: 0)
        hold(1)
        tapPeekKey()
        #expect(shownLayer?.index == 1)
    }

    /// The overlay was hiding, still with the layer before.
    @Test func showsTheActiveLayerWhileAnotherOneHides() {
        startOnAQuietLayer()
        rest(on: 0)
        hold(1)
        scheduler.advance(by: .seconds(1))
        letGo(to: 6)
        #expect(shownLayer?.index == 1)
        tapPeekKey()
        #expect(shownLayer?.index == 6)
        scheduler.advance(by: .seconds(1))
        #expect(shownLayer?.index == 6)
    }
}
