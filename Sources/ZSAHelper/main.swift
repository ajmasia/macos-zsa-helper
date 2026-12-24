import AppKit

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
// No Dock icon, also when the binary runs outside its bundle.
app.setActivationPolicy(.accessory)
app.run()
