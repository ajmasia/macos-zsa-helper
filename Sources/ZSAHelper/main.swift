import AppKit
import os
import ZSAHelperCore

let instance = InstanceLock(file: .applicationSupportDirectory.appending(path: "dev.ajmasia.zsa-helper/running.lock"))
guard instance.take() else {
    Logger(subsystem: "dev.ajmasia.zsa-helper", category: "app").notice("Another copy is open: this one closes")
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
// No Dock icon, also when the binary runs outside its bundle.
app.setActivationPolicy(.accessory)
app.run()
