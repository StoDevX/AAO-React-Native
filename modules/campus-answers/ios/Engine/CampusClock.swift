import Foundation

/// A time of day as the data writes it: `7:15am`.
public struct ClockTime: Decodable, Sendable, Equatable {
	public let hour: Int
	public let minute: Int

	public init(hour: Int, minute: Int) {
		self.hour = hour
		self.minute = minute
	}

	/// Reads `h:mma` strictly, as the app does; anything else is nil.
	public init?(_ text: String) {
		let lowered = text.lowercased()
		let isAfternoon = lowered.hasSuffix("pm")
		guard isAfternoon || lowered.hasSuffix("am") else { return nil }
		let parts = lowered.dropLast(2).split(separator: ":", omittingEmptySubsequences: false)
		guard
			parts.count == 2, (1...2).contains(parts[0].count), parts[1].count == 2,
			let hour = Int(parts[0]), let minute = Int(parts[1]),
			(1...12).contains(hour), (0...59).contains(minute)
		else { return nil }
		self.init(hour: hour % 12 + (isAfternoon ? 12 : 0), minute: minute)
	}

	public init(from decoder: Decoder) throws {
		let container = try decoder.singleValueContainer()
		let text = try container.decode(String.self)
		guard let time = ClockTime(text) else {
			throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not a time of day: \(text)")
		}
		self = time
	}
}

/// The campus's calendar and clock, wherever the phone is.
struct CampusClock: Sendable {
	let calendar: Calendar

	init(timeZone: TimeZone) {
		var calendar = Calendar(identifier: .gregorian)
		calendar.timeZone = timeZone
		self.calendar = calendar
	}

	func weekday(of date: Date) -> Weekday {
		Weekday.allCases[calendar.component(.weekday, from: date) - 1]
	}

	/// The day `date` falls on, as the data writes one: `2026-12-27`.
	func day(of date: Date) -> String {
		let parts = calendar.dateComponents([.year, .month, .day], from: date)
		return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
	}

	/// `time` on the day `date` falls on.
	func date(_ time: ClockTime, onDayOf date: Date) -> Date {
		var parts = calendar.dateComponents([.year, .month, .day], from: date)
		parts.hour = time.hour
		parts.minute = time.minute
		return calendar.date(from: parts) ?? date
	}

	/// Noon `count` days after `date`'s day: noon, so no clock change moves it to another day.
	func noon(daysAfter date: Date, _ count: Int) -> Date {
		let noon = self.date(ClockTime(hour: 12, minute: 0), onDayOf: date)
		return calendar.date(byAdding: .day, value: count, to: noon) ?? noon
	}

	func startOfMinute(_ date: Date) -> Date {
		calendar.dateInterval(of: .minute, for: date)?.start ?? date
	}
}
