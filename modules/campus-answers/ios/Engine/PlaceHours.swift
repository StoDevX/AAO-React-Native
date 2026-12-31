import Foundation

// The app's own rules for whether a place is open, from
// source/features/building-hours/lib. A Siri answer runs with no JavaScript,
// so they are written out again here; __fixtures__/hours-parity.json holds the
// answers both must give, and each side has a test that reads it.

/// A stretch of open hours, and the set that posts it.
public struct OpenWindow: Sendable, Equatable {
	public let open: Date
	public let close: Date
	/// What the hours are for, such as Lunch.
	public let title: String
}

/// How a place stands at a moment.
public enum PlaceStatus: Sendable, Equatable {
	case open(OpenWindow)
	/// Open, and about to shut for chapel at `at`.
	case closingForChapel(at: Date)
	/// Shut for chapel, and open again the minute it ends.
	case closedForChapel(reopens: Date)
	/// Shut, and opening again later the same day.
	case opensLater(OpenWindow)
	/// Shut for what is left of the day.
	case closed
	/// No hours are posted, so nothing says whether it is open.
	case noPostedHours(note: String?)
}

/// Every place's hours, and the breaks that change them.
public struct HoursBook: Sendable {
	public let places: [Place]
	let calendar: BreakCalendar?
	let clock: CampusClock

	init(places: [Place], calendar: BreakCalendar?, timeZone: TimeZone) {
		self.places = places
		self.calendar = calendar
		self.clock = CampusClock(timeZone: timeZone)
	}

	/// How far before a change a countdown starts for chapel.
	private static let chapelCountdownMinutes = 10

	/// When chapel meets. Only sets that say they close for chapel follow it.
	private static let chapel: [HoursRow] = [
		HoursRow(days: [.monday, .wednesday, .friday], from: ClockTime(hour: 10, minute: 10), to: ClockTime(hour: 10, minute: 30)),
		HoursRow(days: [.tuesday], from: ClockTime(hour: 11, minute: 10), to: ClockTime(hour: 11, minute: 30)),
		HoursRow(days: [.thursday], from: ClockTime(hour: 11, minute: 0), to: ClockTime(hour: 12, minute: 35)),
	]

	// MARK: Breaks

	/// The hours `place` keeps on `date`'s day: a break's, where it has some for
	/// a break under way, else its usual ones. The shortest break wins, so
	/// Easter's hours beat Spring Break's on Easter.
	func hours(of place: Place, on date: Date) -> [HoursSet] {
		for key in activeBreaks(on: date) {
			if let hours = place.breakSchedule[key] { return hours }
		}
		return place.schedule
	}

	private func activeBreaks(on date: Date) -> [String] {
		guard let calendar else { return [] }
		let today = clock.day(of: date)
		let active = calendar.breaks.compactMap { key, interval -> (key: String, start: String, end: String)? in
			guard
				let start = interval.date ?? interval.start, let end = interval.date ?? interval.end,
				start <= today, today <= end
			else { return nil }
			return (key, start, end)
		}
		// Every active break holds today, so fewer days means a later start or an earlier end.
		return active
			.sorted { (length($0.start, $0.end), $0.key) < (length($1.start, $1.end), $1.key) }
			.map(\.key)
	}

	/// The days from `start` to `end`, both `YYYY-MM-DD`.
	private func length(_ start: String, _ end: String) -> Int {
		func midday(_ day: String) -> Date? {
			let parts = day.split(separator: "-").compactMap { Int($0) }
			guard parts.count == 3 else { return nil }
			return clock.calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
		}
		guard let first = midday(start), let last = midday(end) else { return .max }
		return clock.calendar.dateComponents([.day], from: first, to: last).day ?? .max
	}

	// MARK: Windows

	/// The window `row` opens on `day`. A close before the open runs past
	/// midnight, so it falls on the next day.
	private func window(_ row: HoursRow, openingOn day: Date) -> (open: Date, close: Date) {
		let open = clock.date(row.from, onDayOf: day)
		let close = clock.date(row.to, onDayOf: day)
		guard close < open else { return (open, close) }
		return (open, clock.date(row.to, onDayOf: clock.noon(daysAfter: day, 1)))
	}

	/// The window `row` is running at `now`. A row's days name when it opens, so
	/// Friday's 9 PM to 2 AM is still running on Saturday at 1 AM.
	private func runningWindow(_ row: HoursRow, at now: Date) -> (open: Date, close: Date)? {
		for daysBack in [0, 1] {
			let day = clock.noon(daysAfter: now, -daysBack)
			guard row.days.isEmpty || row.days.contains(clock.weekday(of: day)) else { continue }
			let window = window(row, openingOn: day)
			if window.open <= now, now < window.close { return window }
		}
		return nil
	}

	/// The windows `place` opens on `day`, soonest first.
	public func windows(of place: Place, on day: Date) -> [OpenWindow] {
		let weekday = clock.weekday(of: day)
		return hours(of: place, on: day)
			.filter(\.isPhysicallyOpen)
			.flatMap { set in
				set.hours.filter { $0.days.contains(weekday) }.map { row in
					let window = window(row, openingOn: day)
					return OpenWindow(open: window.open, close: window.close, title: set.title)
				}
			}
			.sorted { $0.open < $1.open }
	}

	// MARK: Status

	public func status(of place: Place, at moment: Date) -> PlaceStatus {
		let now = clock.startOfMinute(moment)
		let sets = hours(of: place, on: now)

		if !sets.contains(where: { !$0.hours.isEmpty }), sets.isEmpty || !sets.allSatisfy({ !$0.isPhysicallyOpen }) {
			return .noPostedHours(note: sets.lazy.compactMap(\.notes).first)
		}

		let chapelNow = chapelWindow(at: now)
		for set in sets where set.isPhysicallyOpen && !(set.closedForChapelTime && chapelNow != nil) {
			for row in set.hours {
				guard let window = runningWindow(row, at: now) else { continue }
				if let pause = chapelPause(for: set, at: now) { return .closingForChapel(at: pause) }
				return .open(OpenWindow(open: window.open, close: window.close, title: set.title))
			}
		}

		if let chapelNow {
			let resumes = sets.contains { set in
				set.isPhysicallyOpen && set.closedForChapelTime
					&& set.hours.contains { (runningWindow($0, at: now)?.close ?? .distantPast) > chapelNow.close }
			}
			if resumes { return .closedForChapel(reopens: chapelNow.close) }
		}

		if let next = windows(of: place, on: now).first(where: { now < $0.open }) { return .opensLater(next) }
		return .closed
	}

	/// The note saying why `place` is shut, such as "Closed for Winter Break". A
	/// bare "Closed" says nothing the answer does not.
	public func closureNote(for place: Place, on day: Date) -> String? {
		hours(of: place, on: day).lazy
			.filter { !$0.isPhysicallyOpen && $0.hours.isEmpty }
			.compactMap(\.notes)
			.first { $0.lowercased() != "closed" }
	}

	/// The first window to open after `now`'s day, looking three weeks ahead,
	/// which outlasts every break but summer.
	public func nextOpening(of place: Place, after now: Date) -> OpenWindow? {
		(1...21).lazy
			.compactMap { windows(of: place, on: clock.noon(daysAfter: now, $0)).first }
			.first
	}

	// MARK: Chapel

	private func chapelWindow(at now: Date) -> (open: Date, close: Date)? {
		Self.chapel.lazy.compactMap { runningWindow($0, at: now) }.first
	}

	/// When chapel is about to shut `set` partway through a window it is running.
	private func chapelPause(for set: HoursSet, at now: Date) -> Date? {
		guard set.closedForChapelTime else { return nil }
		let weekday = clock.weekday(of: now)
		let next = Self.chapel.lazy
			.filter { $0.days.contains(weekday) }
			.map { window($0, openingOn: now).open }
			.first { now < $0 }
		guard let next, next.timeIntervalSince(now) < Double(Self.chapelCountdownMinutes + 1) * 60 else { return nil }
		let interrupted = set.hours.contains { (runningWindow($0, at: now)?.close ?? .distantPast) > next }
		return interrupted ? next : nil
	}
}
