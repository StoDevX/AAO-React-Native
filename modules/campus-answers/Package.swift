// swift-tools-version: 6.0
import PackageDescription

let package = Package(
	name: "CampusAnswers",
	platforms: [.iOS("26.0"), .macOS("26.0")],
	products: [
		.library(name: "CampusAnswersEngine", targets: ["CampusAnswersEngine"])
	],
	targets: [
		// The same files the Expo module's pod compiles, so the answers are tested on the Mac
		// without React Native.
		.target(name: "CampusAnswersEngine", path: "ios/Engine"),
		.testTarget(
			name: "CampusAnswersEngineTests",
			dependencies: ["CampusAnswersEngine"],
			path: "Tests/CampusAnswersEngineTests"
		),
	],
	swiftLanguageModes: [.v5]
)
