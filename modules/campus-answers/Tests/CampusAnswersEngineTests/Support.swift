import Foundation
import XCTest

@testable import CampusAnswersEngine

let chicago = TimeZone(identifier: "America/Chicago")!

/// A moment on the campus clock, such as `2026-12-28 16:45`.
func at(_ text: String, file: StaticString = #filePath, line: UInt = #line) -> Date {
	let formatter = DateFormatter()
	formatter.locale = Locale(identifier: "en_US_POSIX")
	formatter.timeZone = chicago
	formatter.dateFormat = "yyyy-MM-dd HH:mm"
	guard let date = formatter.date(from: text) else {
		XCTFail("Not a moment: \(text)", file: file, line: line)
		return .distantPast
	}
	return date
}

let writer = AnswerWriter(timeZone: chicago, locale: Locale(identifier: "en_US"))

/// `text` with the narrow spaces a locale puts before AM and PM made plain.
func plainSpaces(_ text: String) -> String {
	text.replacingOccurrences(of: "\u{202F}", with: " ").replacingOccurrences(of: "\u{00A0}", with: " ")
}

func decode<Value: Decodable>(_ json: String, as type: Value.Type = Value.self) throws -> Value {
	try JSONDecoder().decode(type, from: Data(json.utf8))
}

extension PlaceStatus {
	/// The status line the app's Hours screens give for this status, from
	/// source/features/building-hours/lib/contextual-status.ts.
	func appWords(at moment: Date) -> String {
		func minutes(to date: Date) -> Int {
			Int(date.timeIntervalSince(CampusClock(timeZone: chicago).startOfMinute(moment)) / 60)
		}
		func words(_ verb: String, _ date: Date, joined: String, within limit: Int) -> String {
			let left = minutes(to: date)
			return left <= limit ? "\(verb) in \(left) min" : "\(joined) \(plainSpaces(writer.time(date)))"
		}
		switch self {
		case .open(let window): return words("Closes", window.close, joined: "Open until", within: 30)
		case .closingForChapel(let start):
			let left = minutes(to: start)
			return "Closes for chapel in \(left) \(left == 1 ? "minute" : "minutes")"
		case .closedForChapel(let end): return words("Reopens", end, joined: "Reopens at", within: 10)
		case .opensLater(let window): return words("Opens", window.open, joined: "Opens at", within: 30)
		case .closed, .noPostedHours: return "Closed"
		}
	}
}
