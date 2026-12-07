// swift-tools-version: 5.9
// The rules of AMS Dive Log: what a dive, a session, a certificate is; how two copies of the file become one;
// dive numbers, completeness, air use, competition points. No screens here, so
// `swift test --package-path Core` runs anywhere in seconds.
// 🚨 Nothing real ever lives in this repository: every example, test and picture uses invented divers and dives.
import PackageDescription

let package = Package(
    name: "DiveCore",
    defaultLocalization: "en",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [.library(name: "DiveCore", targets: ["DiveCore"])],
    targets: [
        .target(name: "DiveCore"),
        .testTarget(name: "DiveCoreTests", dependencies: ["DiveCore"]),
    ]
)
