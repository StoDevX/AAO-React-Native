import ExpoModulesCore

/// How this module reaches the app's Spotlight index. The entities it holds are
/// compiled into the app target, which a pod cannot import, so the app fills
/// this in at launch.
public enum CampusIndexing {
	/// Brings Spotlight up to date with the store. Set once, before JavaScript starts.
	nonisolated(unsafe) public static var refresh: @Sendable () async -> Void = {}
}

/// A campus's configuration as JavaScript describes it.
struct CampusConfigurationRecord: Record {
	@Field var campus: String = ""
	@Field var timeZone: String = ""
	@Field var hours: URL?
	@Field var breaks: URL?
	@Field var dictionary: URL?
	@Field var buses: URL?
	@Field var homeStop: String?

	var configuration: CampusConfiguration {
		CampusConfiguration(
			campus: campus, timeZone: timeZone, hours: hours, breaks: breaks,
			dictionary: dictionary, buses: buses, homeStop: homeStop)
	}
}

public class CampusAnswersModule: Module {
	public func definition() -> ModuleDefinition {
		Name("CampusAnswers")

		AsyncFunction("configure") { (record: CampusConfigurationRecord?) in
			try await CampusStore.shared.configure(record?.configuration)
			await CampusIndexing.refresh()
		}
	}
}
