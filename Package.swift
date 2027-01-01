// swift-tools-version: 6.0
import Foundation
import PackageDescription

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().path
let lgplPrefix = "\(root)/.build/deps/prefix"
let homebrewPrefix = "/opt/homebrew"
let sparkleFrameworks = "\(root)/.build/deps/sparkle"

// Prefer the LGPL libmpv built by Scripts/build-deps.sh; fall back to Homebrew for quick local builds.
let mpvPrefix = FileManager.default.fileExists(atPath: "\(lgplPrefix)/lib/libmpv.dylib") ? lgplPrefix : homebrewPrefix

let package = Package(
    name: "Lumora",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "Lumora", targets: ["LumoraApp"]),
        // Live TV, downloaded separately by people who want it (Settings › Plugins).
        .library(name: "LumoraLiveTV", type: .dynamic, targets: ["LumoraLiveTV"])
    ],
    targets: [
        .systemLibrary(
            name: "CMPV",
            path: "Sources/CMPV"
        ),
        .target(name: "LumoraPluginAPI", path: "Plugins/API"),
        .target(
            name: "LumoraLiveTV",
            dependencies: ["LumoraPluginAPI"],
            path: "Plugins/LiveTV"
        ),
        .executableTarget(
            name: "LumoraApp",
            dependencies: ["CMPV", "LumoraPluginAPI"],
            path: "Sources/LumoraApp",
            swiftSettings: [
                .unsafeFlags([
                    "-Xcc", "-I\(mpvPrefix)/include",
                    "-F", sparkleFrameworks
                ])
            ],
            linkerSettings: [
                .unsafeFlags([
                    "-L\(mpvPrefix)/lib",
                    "-F", sparkleFrameworks,
                    "-framework", "Sparkle",
                    "-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks",
                    "-Xlinker", "-rpath", "-Xlinker", sparkleFrameworks
                ]),
                .linkedFramework("OpenGL")
            ]
        ),
        .testTarget(
            name: "LumoraTests",
            dependencies: ["LumoraApp", "LumoraLiveTV"],
            path: "Tests/LumoraTests",
            swiftSettings: [.unsafeFlags(["-Xcc", "-I\(mpvPrefix)/include", "-F", sparkleFrameworks])]
        )
    ]
)
