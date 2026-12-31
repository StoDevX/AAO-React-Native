import Foundation

// The campus server's answers, holding only the fields an answer needs. Each
// list drops an element it cannot read rather than failing whole, so one bad
// record in published data costs that record and not every answer.

/// `{"data": …}`, the envelope every endpoint answers in.
struct Envelope<Value: Decodable>: Decodable {
	let data: Value
}

extension Envelope: Sendable where Value: Sendable {}

/// A list that leaves out the elements it cannot read.
struct Lossy<Element: Decodable>: Decodable {
	var elements: [Element] = []

	private struct Skipped: Decodable {}

	init(from decoder: Decoder) throws {
		var container = try decoder.unkeyedContainer()
		while !container.isAtEnd {
			if let element = try? container.decode(Element.self) {
				elements.append(element)
			} else {
				_ = try container.decode(Skipped.self)
			}
		}
	}
}

extension Lossy: Sendable where Element: Sendable {}

// MARK: Hours

public enum Weekday: String, Decodable, Sendable, CaseIterable {
	case sunday = "Su"
	case monday = "Mo"
	case tuesday = "Tu"
	case wednesday = "We"
	case thursday = "Th"
	case friday = "Fr"
	case saturday = "Sa"
}

/// One row of hours: the days it opens on, and its times on the campus clock.
public struct HoursRow: Decodable, Sendable {
	public let days: [Weekday]
	public let from: ClockTime
	public let to: ClockTime
}

/// A named set of hours, such as Stav Hall's Lunch.
public struct HoursSet: Decodable, Sendable {
	public let title: String
	public let notes: String?
	public let isPhysicallyOpen: Bool
	public let closedForChapelTime: Bool
	public let hours: [HoursRow]

	private enum CodingKeys: String, CodingKey {
		case title, notes, isPhysicallyOpen, closedForChapelTime, hours
	}

	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		title = try container.decode(String.self, forKey: .title)
		notes = try container.decodeIfPresent(String.self, forKey: .notes)
		isPhysicallyOpen = try container.decodeIfPresent(Bool.self, forKey: .isPhysicallyOpen) ?? true
		closedForChapelTime = try container.decodeIfPresent(Bool.self, forKey: .closedForChapelTime) ?? false
		// Read strictly: a set missing one of its rows would say "closed" while the doors are open.
		hours = try container.decode([HoursRow].self, forKey: .hours)
	}
}

/// A place with posted hours: a dining hall, an office, a building.
public struct Place: Decodable, Sendable {
	public let name: String
	public let subtitle: String?
	public let abbreviation: String?
	public let category: String
	/// The hours on a day outside any break.
	public let schedule: [HoursSet]
	/// The hours that replace `schedule` during a break, by the break's key.
	let breakSchedule: [String: [HoursSet]]

	private enum CodingKeys: String, CodingKey {
		case name, subtitle, abbreviation, category, schedule, breakSchedule
	}

	/// A break's hours as the server resolves them. Older feeds send a bare
	/// list, which the app does not read either.
	private struct BreakHours: Decodable {
		let schedule: [HoursSet]
	}

	private struct BreakHoursByKey: Decodable {
		var hours: [String: [HoursSet]] = [:]

		private struct Key: CodingKey {
			let stringValue: String
			var intValue: Int? { nil }
			init?(stringValue: String) { self.stringValue = stringValue }
			init?(intValue: Int) { nil }
		}

		init(from decoder: Decoder) throws {
			let container = try decoder.container(keyedBy: Key.self)
			for key in container.allKeys {
				hours[key.stringValue] = (try? container.decode(BreakHours.self, forKey: key))?.schedule
			}
		}
	}

	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		name = try container.decode(String.self, forKey: .name)
		subtitle = try container.decodeIfPresent(String.self, forKey: .subtitle)
		abbreviation = try container.decodeIfPresent(String.self, forKey: .abbreviation)
		category = try container.decodeIfPresent(String.self, forKey: .category) ?? "Other"
		schedule = try container.decodeIfPresent([HoursSet].self, forKey: .schedule) ?? []
		breakSchedule = (try? container.decodeIfPresent(BreakHoursByKey.self, forKey: .breakSchedule))??.hours ?? [:]
	}
}

/// The campus's breaks, by key. Dates are `YYYY-MM-DD` on the campus calendar,
/// and both ends are inside the break.
struct BreakCalendar: Decodable, Sendable {
	struct Interval: Decodable, Sendable {
		let date: String?
		let start: String?
		let end: String?
	}

	let breaks: [String: Interval]
}

// MARK: Dictionary

/// One sense of a word.
public struct DictionarySense: Decodable, Sendable {
	let definition: String
	let examples: [String]?
	let subsenses: [DictionarySense]?
}

/// A word in the campus dictionary.
public struct DictionaryEntry: Decodable, Sendable {
	public let word: String
	let senses: [DictionarySense]

	private enum CodingKeys: String, CodingKey {
		case word, definition, senses
	}

	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		word = try container.decode(String.self, forKey: .word)
		senses =
			try container.decodeIfPresent([DictionarySense].self, forKey: .senses)
			?? [DictionarySense(definition: container.decode(String.self, forKey: .definition), examples: nil, subsenses: nil)]
	}
}

// MARK: Buses

/// A departure on the campus clock, or nil where a round skips the stop.
struct StopTime: Decodable, Sendable {
	let time: ClockTime?

	init(from decoder: Decoder) throws {
		let container = try decoder.singleValueContainer()
		// `false` marks a stop the round skips. A time that cannot be read is
		// just as absent.
		time = (try? container.decode(String.self)).flatMap(ClockTime.init)
	}
}

/// A bus line's timetable for some days of the week.
struct BusTimetable: Decodable, Sendable {
	struct Closure: Decodable, Sendable {
		let date: String
	}

	let days: [Weekday]
	let stops: [String]
	/// Each round's times, one per stop.
	let times: [[StopTime]]
	let closures: [Closure]?
}

public struct BusLine: Decodable, Sendable {
	public let line: String
	/// A retired line stays in the feed for older versions of the app.
	let hidden: Bool?
	let schedules: [BusTimetable]
	/// The zone the times are read in; the campus's when absent.
	let timezone: String?
}
