// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "zsa-helper",
    platforms: [.macOS(.v15)],
    targets: [
        // Pure logic, with no AppKit or IOKit: everything here is tested without a keyboard.
        .target(name: "ZSAHelperCore"),
        .testTarget(name: "ZSAHelperCoreTests", dependencies: ["ZSAHelperCore"]),
    ]
)
