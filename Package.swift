// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "StompClientLib",
    platforms: [.iOS(.v12)],
    products: [
        .library(
            name: "StompClientLib",
            targets: ["StompClientLib"]),
    ],
    dependencies: [
        .package(url: "https://github.com/teendream/SocketRocket", branch: "main")
    ],
    targets: [
        .target(
            name: "StompClientLib",
            dependencies: ["SocketRocket"],
            path: "Sources/StompClientLib"
        ),
        .testTarget(
            name: "StompClientLibTests",
            dependencies: ["StompClientLib"],
            path: "Tests/StompClientLibTests"
        ),
    ]
)
