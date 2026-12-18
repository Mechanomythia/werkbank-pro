// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "WerkbankPro",
    platforms: [.macOS(.v14)],
    dependencies: [
        // Auto-update (EdDSA-signed appcast on the GitHub release).
        .package(url: "https://github.com/sparkle-project/Sparkle", .upToNextMajor(from: "2.6.0")),
    ],
    targets: [
        .executableTarget(
            name: "WerkbankPro",
            dependencies: [.product(name: "Sparkle", package: "Sparkle")],
            path: "Sources/WerkbankPro",
            linkerSettings: [
                // Sparkle.framework ships in WerkbankPro.app/Contents/Frameworks.
                .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"]),
            ]
        ),
    ]
)
