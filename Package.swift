// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AgeAssuranceKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "AgeAssuranceKit", targets: ["AgeAssuranceKit"])],
    targets: [
        .target(name: "AgeAssuranceKit"),
        .testTarget(name: "AgeAssuranceKitTests", dependencies: ["AgeAssuranceKit"])
    ],
    swiftLanguageModes: [.v6]
)
