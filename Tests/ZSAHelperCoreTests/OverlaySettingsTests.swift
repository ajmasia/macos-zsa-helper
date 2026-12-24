import Testing
@testable import ZSAHelperCore

/// How the overlay follows the settings.
extension OverlayModelTests {
    @Test func quietLayersDoNotShowTheOverlay() {
        model.settings.setQuiet(true, layer: 6, in: layout.id)
        rest(on: 0)
        rest(on: 6)
        #expect(!model.isVisible)
        hold(1)
        scheduler.advance(by: .seconds(1))
        #expect(shownLayer?.index == 1)
        // From a layer that shows it to one that does not.
        letGo(to: 6)
        scheduler.advance(by: .seconds(1))
        #expect(!model.isVisible)
        model.togglePin()
        #expect(shownLayer?.index == 6)
    }

    @Test func aChangeAppliesToTheActiveLayer() {
        rest(on: 0)
        rest(on: 6)
        #expect(model.isVisible)
        model.settings.setQuiet(true, layer: 6, in: layout.id)
        scheduler.advance(by: .seconds(1))
        #expect(!model.isVisible)
        model.settings.setQuiet(false, layer: 6, in: layout.id)
        scheduler.advance(by: .seconds(1))
        #expect(model.isVisible)
        model.settings.showsAutomatically = false
        scheduler.advance(by: .seconds(1))
        #expect(!model.isVisible)
        model.togglePin()
        #expect(model.isVisible)
    }

    @Test func usesTheChosenDelays() {
        model.settings.showDelay = 500
        model.settings.hideDelay = 0
        rest(on: 0)
        hold(1)
        scheduler.advance(by: .milliseconds(499))
        #expect(!model.isVisible)
        scheduler.advance(by: .milliseconds(1))
        #expect(model.isVisible)
        letGo(to: 0)
        scheduler.advance(by: .zero)
        #expect(!model.isVisible)
    }

    @Test func usesTheChosenBaseLayer() {
        model.settings.setBaseLayer(4, in: layout.id)
        rest(on: 4)
        #expect(!model.isVisible)
        #expect(model.currentBase == 4)
        rest(on: 0)
        #expect(shownLayer == OverlayLayer(layout: layout, index: 0, base: 4))
        model.settings.setBaseLayer(nil, in: layout.id)
        scheduler.advance(by: .seconds(1))
        #expect(!model.isVisible)
        #expect(model.currentBase == 0)
    }

    /// Another revision of the layout may have fewer layers.
    @Test func ignoresAChosenBaseLayerThatIsGone() {
        model.settings.setBaseLayer(30, in: layout.id)
        rest(on: 4)
        #expect(model.currentBase == 4)
        #expect(!model.isVisible)
        // What the settings window shows as chosen.
        #expect(model.settings.baseLayer(of: layout) == nil)
        model.settings.setBaseLayer(2, in: layout.id)
        #expect(model.settings.baseLayer(of: layout) == 2)
    }

    @Test func previewsWithoutPinning() {
        rest(on: 0)
        model.preview(true, from: .settingsWindow)
        #expect(shownLayer?.index == 0)
        #expect(!model.isPinned)
        model.preview(false, from: .settingsWindow)
        #expect(!model.isVisible)
    }

    @Test func closingThePanelKeepsThePreviewOfTheSettingsWindow() {
        rest(on: 0)
        model.preview(true, from: .settingsWindow)
        model.preview(true, from: .menuBarPanel)
        model.preview(false, from: .menuBarPanel)
        #expect(model.isVisible)
        model.preview(false, from: .menuBarPanel)
        #expect(model.isVisible)
        model.preview(false, from: .settingsWindow)
        #expect(!model.isVisible)
    }

    /// The settings window names the base layer while the overlay is hidden.
    @Test func tellsWhenTheBaseLayerChanges() {
        rest(on: 0)
        var bases: [Int?] = []
        model.onChange = { [model] in bases.append(model.currentBase) }
        toggle(to: 4)
        #expect(!model.isVisible)
        #expect(bases == [4])
    }
}
