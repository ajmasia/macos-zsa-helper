import AppKit
import os
import ZSAHelperCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let logger = Logger(subsystem: "dev.ajmasia.zsa-helper", category: "keyboard")
    private let connection = KeyboardConnection(transport: IOKitTransport())
    private var menu: StatusMenu?
    private var lastLink: KeyboardStatus.Link?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = StatusMenu()
        self.menu = menu
        menu.show(connection.status)
        connection.onChange = { [weak self] status in
            menu.show(status)
            self?.log(status)
        }
        connection.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        connection.stop()
    }

    /// Only connection changes are logged, never layers or key presses.
    private func log(_ status: KeyboardStatus) {
        guard status.link != lastLink else { return }
        lastLink = status.link
        logger.notice("Keyboard: \(String(describing: status.link), privacy: .public)")
    }
}
