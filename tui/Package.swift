// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "kernel-tui",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(url: "https://github.com/rensbreur/SwiftTUI", branch: "main")
    ],
    targets: [
        .executableTarget(
            name: "kernel-tui",
            dependencies: ["SwiftTUI"],
            path: ".",
            sources: ["main.swift"]
        )
    ]
)
