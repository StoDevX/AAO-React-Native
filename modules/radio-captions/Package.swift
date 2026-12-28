// swift-tools-version: 6.0
import PackageDescription

// The captions without React Native, in the layers the app's pods have: the
// logic, and the engine that needs Apple's audio and speech frameworks.
let package = Package(
	name: "RadioCaptions",
	platforms: [.iOS("26.0"), .macOS("26.0")],
	products: [
		.library(name: "CaptionLogic", targets: ["CaptionLogic"])
	],
	targets: [
		.target(name: "CaptionLogic", path: "logic", exclude: ["CaptionLogic.podspec"]),
		.testTarget(name: "CaptionLogicTests", dependencies: ["CaptionLogic"]),
	],
	swiftLanguageModes: [.v5]
)

// Elsewhere, `swift test` runs the logic's tests alone.
#if os(macOS)
	package.products.append(.library(name: "RadioCaptionEngine", targets: ["RadioCaptionEngine"]))
	package.targets += [
		.target(
			name: "RadioCaptionEngine",
			dependencies: ["CaptionLogic"],
			path: "engine",
			exclude: ["RadioCaptionEngine.podspec"]
		),
		.testTarget(
			name: "RadioCaptionEngineTests",
			dependencies: ["CaptionLogic", "RadioCaptionEngine"]
		),
	]
#endif
