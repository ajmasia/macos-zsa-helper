import Foundation

/// Lets only one copy of the app run at a time. macOS does it for one copy, but not for two in different folders,
/// which would show two icons and compete for the keyboard.
///
/// The system frees the lock when the app ends, also after a crash: the file that stays behind means nothing.
public final class InstanceLock {
    private let file: URL
    private var descriptor: Int32 = -1

    public init(file: URL) {
        self.file = file
    }

    deinit {
        if descriptor >= 0 { close(descriptor) }
    }

    /// Whether this copy can run. False only when another one is open: a file that cannot be made stops nobody.
    public func take() -> Bool {
        let folder = file.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        descriptor = open(file.path, O_RDWR | O_CREAT | O_CLOEXEC, 0o600)
        guard descriptor >= 0 else { return true }
        return flock(descriptor, LOCK_EX | LOCK_NB) == 0 || errno != EWOULDBLOCK
    }
}
