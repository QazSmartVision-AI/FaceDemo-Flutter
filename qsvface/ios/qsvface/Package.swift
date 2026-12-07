// swift-tools-version: 5.9

import PackageDescription

// Face SDK for Flutter: the plugin bridge and the prebuilt QSVFace.xcframework.
let package = Package(
    name: "qsvface",
    platforms: [
        .iOS("16.0")
    ],
    products: [
        .library(name: "qsvface", targets: ["qsvface"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "qsvface",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
                "QSVFace",
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy")
            ]
        ),
        .binaryTarget(name: "QSVFace", path: "Frameworks/QSVFace.xcframework"),
    ]
)
