// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "RemoteBonjour",
    platforms: [.iOS(.v15)],
    products: [.library(name: "RemoteBonjour", type: .static, targets: ["RemoteBonjour"])],
    targets: [.target(name: "RemoteBonjour", path: ".", sources: ["BonjourDiscovery.swift"])]
)
