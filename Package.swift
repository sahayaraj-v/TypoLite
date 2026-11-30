// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "TypoLite",
    platforms: [
        .macOS(.v12)
    ],
    products: [
        .executable(name: "TypoLite", targets: ["TypoLite"])
    ],
    targets: [
        .executableTarget(
            name: "TypoLite",
            path: "Sources/TypoLite",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("UniformTypeIdentifiers")
            ]
        )
    ]
)
