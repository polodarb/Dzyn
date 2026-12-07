// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Dzyn",
    platforms: [.macOS(.v15)],
    targets: [
        .systemLibrary(name: "CTinyASR"),
        .target(
            name: "DzynCore",
            dependencies: ["CTinyASR"],
            linkerSettings: [
                .unsafeFlags(["-L\(Context.packageDirectory)/vendor/lib"]),
                .linkedLibrary("tinyasr"),
            ]
        ),
        .executableTarget(
            name: "Dzyn", dependencies: ["DzynCore"],
            // SwiftPM records the deployment target as the SDK version, which keeps AppKit on its pre-Liquid Glass look.
            linkerSettings: [.unsafeFlags(["-Xlinker", "-platform_version", "-Xlinker", "macos",
                                           "-Xlinker", "15.0", "-Xlinker", "27.0"])]
        ),
        .executableTarget(name: "dzyn-probe", dependencies: ["DzynCore"]),
        .testTarget(name: "DzynCoreTests", dependencies: ["DzynCore"]),
    ],
    swiftLanguageModes: [.v5]
)
