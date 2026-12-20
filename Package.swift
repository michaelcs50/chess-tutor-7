// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "ChessTutor",
    platforms: [.macOS(.v13), .iOS(.v16)],
    products: [
        .executable(name: "ChessTutor", targets: ["ChessTutor"]),
        .library(name: "ChessCore", targets: ["ChessCore"]),
    ],
    targets: [
        // Pure-Swift rules, engine and tutor logic (no UI). Always optimised so the
        // AI stays quick even in Debug builds.
        .target(
            name: "ChessCore",
            swiftSettings: [.unsafeFlags(["-O"])]
        ),
        // The SwiftUI app with the early-90s Mac look.
        .executableTarget(
            name: "ChessTutor",
            dependencies: ["ChessCore"],
            resources: [.copy("Resources/ChicagoFLF.ttf")]
        ),
        .testTarget(
            name: "ChessCoreTests",
            dependencies: ["ChessCore"]
        ),
    ]
)
