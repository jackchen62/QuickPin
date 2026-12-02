// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "QuickPin",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "QuickPin", targets: ["QuickPin"])
    ],
    targets: [
        .target(
            name: "QuickPinCore",
            path: "Sources/QuickPinCore",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("Carbon")
            ]
        ),
        .executableTarget(
            name: "QuickPin",
            dependencies: ["QuickPinCore"],
            path: "Sources/QuickPin"
        ),
        .executableTarget(
            name: "QuickPinSelfTest",
            dependencies: ["QuickPinCore"],
            path: "Tests/QuickPinSelfTest"
        )
    ]
)
