// swift-tools-version: 6.0
import PackageDescription

// 層ごとにターゲットを分ける。内側の層が外側を import すると、組み立てに失敗する。
let package = Package(
    name: "KurokoHelper",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "Domain"),
        .target(name: "Ports", dependencies: ["Domain"]),
        .target(name: "UseCases", dependencies: ["Domain", "Ports"]),
        .target(name: "Adapters", dependencies: ["Domain", "Ports"]),
        .executableTarget(name: "KurokoHelper", dependencies: ["Domain", "Ports", "UseCases", "Adapters"]),
        .executableTarget(name: "KurokoWindow", dependencies: ["Domain", "Adapters"]),
        .testTarget(name: "UseCasesTests", dependencies: ["Domain", "Ports", "UseCases"]),
        .testTarget(name: "AdaptersTests", dependencies: ["Adapters", "Ports"]),
    ],
    swiftLanguageModes: [.v5]
)
