import ZSAHelperCore

// SwiftUI has types with these names; here they are always the ones of the keyboard.
typealias Layout = ZSAHelperCore.Layout
typealias Settings = ZSAHelperCore.Settings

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
