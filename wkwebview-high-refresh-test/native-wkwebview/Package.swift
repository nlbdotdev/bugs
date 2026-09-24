// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "WKWebViewFPSTest",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "WKWebViewFPSTest", targets: ["WKWebViewFPSTest"]),
    ],
    targets: [
        .target(
            name: "PrivateFPSOverride",
            publicHeadersPath: "include",
            linkerSettings: [.linkedFramework("WebKit")]
        ),
        .executableTarget(
            name: "WKWebViewFPSTest",
            dependencies: ["PrivateFPSOverride"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("WebKit"),
            ]
        ),
    ]
)
