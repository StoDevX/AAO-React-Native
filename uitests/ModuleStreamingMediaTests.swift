import XCTest

/// Tags: campus:example.college
class ModuleStreamingMediaTests: UITestCase {
	/// The radio's mini-player is behind dev mode, which a cleared app starts without.
	override func setUpWithError() throws {
		try super.setUpWithError()
		HomeScreen(app: app).checkHomescreenExists().enableDevMode()
	}

	/// The bar on Home opens the sheet on KMNK, Wiki Monkeys' one station. The
	/// player's controls are buttons VoiceOver can name.
	func testTheBarOpensTheSheetOnTheStation() throws {
		let ids = TestIdentifiers.StreamingMedia.self
		StreamingMediaScreen(app: app)
			.openSheetFromBar(expecting: ids.playKmnk)
			.checkButtons([ids.playKmnk] + ids.kmnkActions)
			.closeSheet(expectingBar: ids.idleBar)
	}

	/// Play puts KMNK on the air, which the bar on Home says once there is
	/// sound, and Pause stops it with the station still loaded.
	func testTheStationPlaysAndPauses() throws {
		let ids = TestIdentifiers.StreamingMedia.self
		let station = try RadioStreamServer()
		addTeardownBlock { station.stop() }
		StreamingMediaScreen(app: app)
			.openSheetFromBar(expecting: ids.playKmnk)
			.press(ids.playKmnk, expecting: ids.pauseKmnk)
			.closeSheet(expectingBar: ids.kmnkPlayingBar)
			.press(ids.pauseKmnk, expecting: ids.playKmnk)
			.checkShows(ids.kmnkPausedBar)
	}

	/// Turning Customize's Radio Player off takes the idle bar off Home, but
	/// Streaming Media keeps its own, so the radio is still a tap away.
	func testSwitchOffHidesOnlyHomesBar() throws {
		let ids = TestIdentifiers.StreamingMedia.self
		let screen = StreamingMediaScreen(app: app)
			.checkShows(ids.idleBar)
			.toggleShowRadioPlayer()
			.checkGone(ids.idleBar)
		keepStateForNextLaunch(adding: [])
		screen
			.navigate()
			.checkShows(ids.idleBar)
	}

	/// Following a show raises the app's own sheet, explaining reminders,
	/// before iOS asks anything; Not Now asks nothing and leaves the bell off.
	func testFollowingAShowAsksInTheAppFirst() throws {
		let ids = TestIdentifiers.StreamingMedia.self
		StreamingMediaScreen(app: app)
			.openSheetFromBar(expecting: ids.playKmnk)
			.openFullSchedule()
			.followShowExpectingReminderSheet()
			.declineReminderSheetLeavingBellOff()
	}

	/// A drag across the record turns it, leaving the logo as it was: the
	/// scrub must not count as a tap on the logo. Whether the sheet also
	/// moves is UIKit's, and only a device shows it: a synthetic drag never
	/// closes this sheet over React Native content.
	func testTheRecordCanBeScratchedWithoutChangingTheLogo() throws {
		let ids = TestIdentifiers.StreamingMedia.self
		StreamingMediaScreen(app: app)
			.openSheetFromBar(expecting: ids.playKmnk)
			.checkScrubKeepsLogo(ids.kmnkFirstLogo)
			.closeSheet(expectingBar: ids.idleBar)
	}
}
