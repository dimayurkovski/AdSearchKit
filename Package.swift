// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "AdSearchKit",
    platforms: [
        .iOS(.v15)
    ],
    products: [
        .library(name: "AdSearchKit", targets: ["AdSearchKit"]),
    ],
    targets: [
        .target(name: "AdSearchKit",
                resources: [.process("PrivacyInfo.xcprivacy")]),
        .testTarget(name: "AdSearchKitTests",
                    dependencies: ["AdSearchKit"]),
    ]
)
