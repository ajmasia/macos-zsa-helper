import SwiftUI
import ZSAHelperCore

// SwiftUI has types with these names; here they are always the ones of the keyboard.
typealias Layout = ZSAHelperCore.Layout
typealias Settings = ZSAHelperCore.Settings

/// `@State` is a macro since the SDK of macOS 27, and only Xcode has what it needs. With this, the Command Line
/// Tools are enough to build the app.
typealias ViewState = SwiftUI.State

extension OverlayPosition.Preset {
    var title: String {
        switch self {
        case .bottomCenter: "Bottom center"
        case .topCenter: "Top center"
        case .bottomLeft: "Bottom left"
        case .bottomRight: "Bottom right"
        case .topLeft: "Top left"
        case .topRight: "Top right"
        }
    }
}
