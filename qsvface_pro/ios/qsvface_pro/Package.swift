// swift-tools-version: 5.9

import PackageDescription

// Face SDK Pro for Flutter: the plugin bridge and the prebuilt QSVFacePro.xcframework.
let package = Package(
    name: "qsvface_pro",
    platforms: [
        .iOS("16.0")
    ],
    products: [
        .library(name: "qsvface-pro", targets: ["qsvface_pro"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "qsvface_pro",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
                "QSVFacePro",
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy")
            ]
        ),
        .binaryTarget(name: "QSVFacePro", path: "Frameworks/QSVFacePro.xcframework"),
    ]
)
