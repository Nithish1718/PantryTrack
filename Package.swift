// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PantryTrackCore",
    platforms: [.macOS(.v13)],
    targets: [
        .target(
            name: "PantryTrackCore",
            path: "PantryTrack",
            exclude: [
                "Assets.xcassets", "Info.plist", "PantryTrackApp.swift", "Views",
                "Services/AuthenticationService.swift",
                "ViewModels/AuthViewModel.swift", "ViewModels/PantryViewModel.swift"
            ],
            sources: ["Models", "Services/StorageService.swift", "ViewModels/DashboardViewModel.swift"]
        ),
        .testTarget(name: "PantryTrackCoreTests", dependencies: ["PantryTrackCore"])
    ]
)
