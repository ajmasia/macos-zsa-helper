import AppKit
import os
import ZSAHelperCore

let instance = InstanceLock(file: .applicationSupportDirectory.appending(path: "dev.ajmasia.zsa-helper/running.lock"))
guard instance.take() else {
    Logger(subsystem: "dev.ajmasia.zsa-helper", category: "app").notice("Another copy is open: this one closes")
    exit(0)
}

// Version 0.1.0 had another identifier. macOS refuses to open at login a copy with that one in another folder.
if Bundle.main.bundleIdentifier == "dev.ajmasia.macos-zsa-helper" {
    UserDefaults.standard.takeSettings(from: "dev.ajmasia.zsa-helper")
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
// No Dock icon, also when the binary runs outside its bundle.
app.setActivationPolicy(.accessory)
app.run()
