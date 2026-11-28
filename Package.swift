// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "BluePair",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "BluePair",
            linkerSettings: [
                .linkedFramework("IOBluetooth"),
                .linkedFramework("CoreBluetooth"),
                .linkedFramework("ServiceManagement"),
            ]
        )
    ]
)
