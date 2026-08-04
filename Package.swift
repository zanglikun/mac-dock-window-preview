// swift-tools-version: 5.10

import PackageDescription

let package = Package(
    name: "DockWindowPreview",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "DockWindowPreview", targets: ["DockWindowPreview"])
    ],
    targets: [
        .executableTarget(
            name: "DockWindowPreview",
            path: "Sources/DockWindowPreview"
        )
    ],
    swiftLanguageVersions: [.v5]
)
