import ProjectDescription

let project = Project(
    name: "Memory",
    packages: [.local(path: "Packages/MemoryKit")],
    settings: .settings(base: [
        "SWIFT_VERSION": "6.0",
        "MARKETING_VERSION": "0.1.0",
        "CURRENT_PROJECT_VERSION": "1"
    ]),
    targets: [
        .target(
            name: "Memory",
            destinations: [.iPhone, .iPad],
            product: .app,
            bundleId: "com.mohamadrezakoohkan.memory",
            deploymentTargets: .iOS("17.0"),
            infoPlist: .extendingDefault(with: [
                "UILaunchScreen": [:],
                "UIApplicationSceneManifest": ["UIApplicationSupportsMultipleScenes": true],
                "UISupportedInterfaceOrientations": [
                    "UIInterfaceOrientationPortrait", "UIInterfaceOrientationLandscapeLeft",
                    "UIInterfaceOrientationLandscapeRight", "UIInterfaceOrientationPortraitUpsideDown"
                ]
            ]),
            sources: ["App/**/*.swift"],
            dependencies: [.package(product: "MemoryKit")]
        ),
        .target(
            name: "MemoryMac",
            destinations: [.mac],
            product: .app,
            bundleId: "com.mohamadrezakoohkan.memory.mac",
            deploymentTargets: .macOS("14.0"),
            infoPlist: .extendingDefault(with: ["CFBundleDisplayName": "Memory"]),
            sources: ["App/**/*.swift"],
            entitlements: .dictionary(["com.apple.security.app-sandbox": true]),
            dependencies: [.package(product: "MemoryKit")]
        )
    ]
)
