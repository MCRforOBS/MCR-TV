// swift-tools-version:5.9
import PackageDescription

// Everything in MCR | TV that needs no Apple screen or video library, so it
// can be tested anywhere Swift runs (Linux too).
let package = Package(
    name: "MCRTVKit",
    platforms: [.tvOS(.v17), .macOS(.v13)],
    products: [.library(name: "MCRTVKit", targets: ["MCRTVKit"])],
    targets: [
        .target(name: "MCRTVKit"),
        .testTarget(name: "MCRTVKitTests", dependencies: ["MCRTVKit"]),
    ]
)
