// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "MemoryKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "MemoryKit", targets: ["MemoryCore", "MemorySQLite"])
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift.git", exact: "7.12.1")
    ],
    targets: [
        .target(name: "MemoryCore"),
        .target(name: "MemorySQLite", dependencies: [
            "MemoryCore", .product(name: "GRDB", package: "GRDB.swift")
        ]),
        .testTarget(name: "MemoryKitTests", dependencies: ["MemoryCore", "MemorySQLite"])
    ]
)
