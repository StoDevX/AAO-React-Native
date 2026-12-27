import AppIntents
import Foundation
import UIKit
internal import CampusAnswers

// The questions Siri can ask the app. Each answers with the app closed: the
// process starts in the background with no JavaScript, so everything it needs
// is in the CampusAnswers module's Swift.
//
// `@AppIntent(.tool)` offers an intent to Siri AI, which picks it from its title
// and descriptions rather than from a fixed phrase. The macro arrived in the
// 27.3 SDK, and an older Xcode builds the app without it. No compiler check
// names an SDK, so plugins/with-app-intents.ts defines CAMPUS_SDK_270300 for
// 27.3 and so on, and the condition lists the three SDKs that lack it.

// MARK: Questions

#if !CAMPUS_SDK_270000 && !CAMPUS_SDK_270100 && !CAMPUS_SDK_270200
@AppIntent(.tool)
#endif
struct CheckHoursIntent: AppIntent {
	static let title: LocalizedStringResource = "Check Campus Hours"
	static let description = IntentDescription(
		"Says whether a place on campus, such as a dining hall, library or office, is open right now, and when it next opens or closes. Given a day, says that day's hours instead. Accounts for college breaks."
	)

	@Parameter(
		title: "Place", description: "The dining hall, library, office or building to check",
		requestValueDialog: "Which place?")
	var place: PlaceEntity

	@Parameter(
		title: "Day", description: "The day to give the hours for. Leave it out to ask about right now.", kind: .date)
	var day: Date?

	static var parameterSummary: some ParameterSummary {
		Summary("Check \(\.$place)’s hours") { \.$day }
	}

	func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
		let loaded = try await answering { try await CampusStore.shared.hours() }
		guard let found = loaded.value.places.first(where: { $0.name == place.id }) else {
			throw AnswerFailure.gone(place.id)
		}
		let writer = AnswerWriter()
		let now = Date()
		let answer =
			if let day {
				writer.hours(of: found, in: loaded.value, onDayOf: day, now: now)
			} else {
				writer.hours(of: found, in: loaded.value, at: now)
			}
		let text = writer.answer(answer, staleSince: loaded.staleSince)
		return .result(value: text, dialog: "\(text)")
	}
}

#if !CAMPUS_SDK_270000 && !CAMPUS_SDK_270100 && !CAMPUS_SDK_270200
@AppIntent(.tool)
#endif
struct DefineCampusWordIntent: AppIntent {
	static let title: LocalizedStringResource = "Define Campus Word"
	static let description = IntentDescription(
		"Explains a campus acronym, nickname, tradition or piece of slang from the college's own dictionary, such as what a student group's initials stand for."
	)

	@Parameter(
		title: "Word", description: "The acronym, nickname or word to explain", requestValueDialog: "Which word?")
	var word: DictionaryWordEntity

	static var parameterSummary: some ParameterSummary {
		Summary("Define \(\.$word)")
	}

	func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
		let text = "\(word.word): \(word.definition)"
		return .result(value: text, dialog: "\(text)")
	}
}

#if !CAMPUS_SDK_270000 && !CAMPUS_SDK_270100 && !CAMPUS_SDK_270200
@AppIntent(.tool)
#endif
struct NextBusIntent: AppIntent {
	static let title: LocalizedStringResource = "Find Next Bus"
	static let description = IntentDescription(
		"Finds the next scheduled bus to a stop near campus, such as a store or the library, with when it leaves and arrives and the buses after it. Times are from the timetable, not live tracking."
	)

	@Parameter(
		title: "Destination", description: "The bus stop to go to", requestValueDialog: "Which stop are you going to?")
	var destination: BusStopEntity

	@Parameter(title: "From", description: "The bus stop to leave from. Leave it out to start from campus.")
	var origin: BusStopEntity?

	static var parameterSummary: some ParameterSummary {
		Summary("Find the next bus to \(\.$destination)") { \.$origin }
	}

	func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
		let loaded = try await answering { try await CampusStore.shared.buses() }
		let homeStop = await CampusStore.shared.configuration?.homeStop
		let writer = AnswerWriter()
		let answer = writer.nextBus(
			to: destination.id, from: origin?.id ?? homeStop, in: loaded.value, at: Date())
		let text = writer.answer(answer, staleSince: loaded.staleSince)
		return .result(value: text, dialog: "\(text)")
	}
}

// MARK: Opening the app

/// Opens a place tapped in Spotlight.
struct OpenPlaceIntent: OpenIntent {
	static let title: LocalizedStringResource = "Open Campus Place"

	@Parameter(title: "Place", requestValueDialog: "Which place?")
	var target: PlaceEntity

	@MainActor
	func perform() async throws -> some IntentResult {
		openRoute("hours", "detail", target.id)
		return .result()
	}
}

/// Opens a dictionary entry tapped in Spotlight.
struct OpenDictionaryWordIntent: OpenIntent {
	static let title: LocalizedStringResource = "Open Dictionary Word"

	@Parameter(title: "Word", requestValueDialog: "Which word?")
	var target: DictionaryWordEntity

	@MainActor
	func perform() async throws -> some IntentResult {
		openRoute("dictionary", "entry", target.id)
		return .result()
	}
}

/// Opens the bus timetables for a stop tapped in Spotlight.
struct OpenBusStopIntent: OpenIntent {
	static let title: LocalizedStringResource = "Open Bus Times"

	@Parameter(title: "Stop", requestValueDialog: "Which stop?")
	var target: BusStopEntity

	@MainActor
	func perform() async throws -> some IntentResult {
		openRoute("transit")
		return .result()
	}
}

/// Opens an in-app route, whose parts are encoded here: a name can hold a slash.
@MainActor
private func openRoute(_ parts: String...) {
	var allowed = CharacterSet.alphanumerics
	allowed.insert(charactersIn: "-._~")
	let href = parts.map { $0.addingPercentEncoding(withAllowedCharacters: allowed) ?? $0 }.joined(separator: "/")
	(UIApplication.shared.delegate as? AppDelegate)?.openRoute(href)
}

// MARK: Shortcuts

/// Fixed phrases, for Siri without Siri AI, the Shortcuts app and the Action
/// button. Siri AI goes by the tools above and ignores these. Every phrase must
/// hold the app's name, which the campus's can stand in for (`spokenNames` in
/// app.config.ts), so each question has a wording that suits a place: "at St.
/// Olaf". Apple caps an app at 1,000 phrases, counting one for each entity a
/// phrase can name.
struct CampusShortcuts: AppShortcutsProvider {
	static var appShortcuts: [AppShortcut] {
		AppShortcut(
			intent: CheckHoursIntent(),
			phrases: [
				"Is \(\.$place) open at \(.applicationName)",
				"Is \(\.$place) open in \(.applicationName)",
				"Check \(\.$place) hours in \(.applicationName)",
				"Check hours in \(.applicationName)",
			],
			shortTitle: "Check Hours",
			systemImageName: "clock")
		AppShortcut(
			intent: NextBusIntent(),
			phrases: [
				"Next bus to \(\.$destination) from \(.applicationName)",
				"When is the next bus to \(\.$destination) from \(.applicationName)",
				"Next bus to \(\.$destination) in \(.applicationName)",
				"Next bus in \(.applicationName)",
			],
			shortTitle: "Next Bus",
			systemImageName: "bus")
		AppShortcut(
			intent: DefineCampusWordIntent(),
			phrases: [
				"What is \(\.$word) at \(.applicationName)",
				"What is \(\.$word) in \(.applicationName)",
				"Define a word in \(.applicationName)",
			],
			shortTitle: "Define a Word",
			systemImageName: "character.book.closed")
	}
}

// MARK: Failures

/// Why there is no answer, in words Siri can say.
enum AnswerFailure: Error, CustomLocalizedStringResourceConvertible {
	case noCampus
	case notOffered
	case unavailable
	/// What was asked about is no longer in the data.
	case gone(String)

	var localizedStringResource: LocalizedStringResource {
		switch self {
		case .noCampus: "Open the app and pick a college first."
		case .notOffered: "The app doesn’t have that for your college."
		case .unavailable: "I couldn’t reach the server. Try again in a little while."
		case .gone(let name): "\(name) isn’t listed any more."
		}
	}
}

/// Runs `body`, giving a failure of the store's in words Siri can say.
func answering<Value>(_ body: () async throws -> Value) async throws -> Value {
	do {
		return try await body()
	} catch CampusStoreError.noCampus {
		throw AnswerFailure.noCampus
	} catch CampusStoreError.notOffered {
		throw AnswerFailure.notOffered
	} catch is CampusStoreError {
		throw AnswerFailure.unavailable
	}
}
