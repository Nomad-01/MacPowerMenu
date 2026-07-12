// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "MacPowerMenu",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "MacPowerMenu", targets: ["MacPowerMenu"])
    ],
    targets: [
        .executableTarget(
            name: "MacPowerMenu",
            exclude: ["Info.plist"],
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .testTarget(
            name: "MacPowerMenuTests",
            dependencies: ["MacPowerMenu"]
        )
    ]
)
