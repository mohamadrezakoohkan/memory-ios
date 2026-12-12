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
                "NSMicrophoneUsageDescription": "Record a voice note for this memory.",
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
            infoPlist: .extendingDefault(with: ["CFBundleDisplayName": "Memory", "NSMicrophoneUsageDescription": "Record a voice note for this memory."]),
            sources: ["App/**/*.swift"],
            entitlements: .dictionary([
                "com.apple.security.app-sandbox": true,
                "com.apple.security.device.audio-input": true,
                "com.apple.security.files.user-selected.read-write": true
            ]),
            dependencies: [.package(product: "MemoryKit")]
        ),
        .target(
            name: "MemoryUITests",
            destinations: [.iPhone, .iPad],
            product: .uiTests,
            bundleId: "com.mohamadrezakoohkan.memory.ui-tests",
            deploymentTargets: .iOS("17.0"),
            sources: ["UITests/**/*.swift"],
            dependencies: [.target(name: "Memory")]
        ),
        .target(
            name: "MemoryMacUITests",
            destinations: [.mac],
            product: .uiTests,
            bundleId: "com.mohamadrezakoohkan.memory.mac.ui-tests",
            deploymentTargets: .macOS("14.0"),
            sources: ["UITests/**/*.swift"],
            dependencies: [.target(name: "MemoryMac")]
        )
    ],
    schemes: [
        .scheme(name: "MobileFlow", buildAction: .buildAction(targets: ["Memory"]),
                testAction: .targets(["MemoryUITests"])),
        .scheme(name: "MacFlow", buildAction: .buildAction(targets: ["MemoryMac"]),
                testAction: .targets(["MemoryMacUITests"]))
    ]
)
