import Foundation

/// Writes answers as sentences, for Siri to say or show.
public struct AnswerWriter: Sendable {
	/// Times are given on the phone's clock, as the app's screens give them.
	let timeZone: TimeZone
	let locale: Locale

	public init(timeZone: TimeZone = .current, locale: Locale = .current) {
		self.timeZone = timeZone
		self.locale = locale
	}

	/// `answer`, saying so when it rests on an old copy of the data.
	public func answer(_ answer: String, staleSince: Date?) -> String {
		guard let staleSince else { return answer }
		let style = Date.FormatStyle(locale: Locale(identifier: "en_US"), timeZone: timeZone)
		let day = staleSince.formatted(style.month(.wide).day())
		return "\(answer) I couldn’t reach the server, so this is from \(day)."
	}

	// MARK: Hours

	/// Whether `place` is open at `now`, and when that next changes.
	public func hours(of place: Place, in book: HoursBook, at now: Date) -> String {
		let name = place.name
		switch book.status(of: place, at: now) {
		case .open(let window):
			return "\(name) is open until \(time(window.close))\(service(window, of: place, in: book))."
		case .closingForChapel(let start):
			return "\(name) is open, and closes for chapel at \(time(start))."
		case .closedForChapel(let end):
			return "\(name) is closed for chapel. It reopens at \(time(end))."
		case .opensLater(let window):
			return "\(name) is closed. It opens at \(time(window.open))\(service(window, of: place, in: book))."
		case .noPostedHours(let note):
			return ["\(name) has no posted hours.", note.map(sentence)].compactMap { $0 }.joined(separator: " ")
		case .closed:
			let wasOpen = !book.windows(of: place, on: now).isEmpty
			let note = book.closureNote(for: place, on: now)
			let next = book.nextOpening(of: place, after: now).map { window in
				"It next opens \(day(window.open, from: now, clock: book.clock)) at \(time(window.open))"
					+ "\(service(window, of: place, in: book))."
			}
			return ["\(name) is closed\(wasOpen ? " for the rest of today" : " today").", note.map(sentence), next]
				.compactMap { $0 }.joined(separator: " ")
		}
	}

	/// The hours `place` keeps on `date`'s day.
	public func hours(of place: Place, in book: HoursBook, onDayOf date: Date, now: Date) -> String {
		let windows = book.windows(of: place, on: date)
		let when = day(date, from: now, clock: book.clock)
		guard !windows.isEmpty else {
			if case .noPostedHours = book.status(of: place, at: date) {
				return hours(of: place, in: book, at: date)
			}
			let note = book.closureNote(for: place, on: date).map { " " + sentence($0) } ?? ""
			return "\(place.name) is closed \(when).\(note)"
		}
		let ranges = windows.map { "\(time($0.open)) to \(time($0.close))\(service($0, of: place, in: book))" }
		return "\(place.name)’s hours \(when): \(list(ranges))."
	}

	/// What a window is for, in brackets, where a place posts more than one set of hours.
	private func service(_ window: OpenWindow, of place: Place, in book: HoursBook) -> String {
		let titles = Set(book.hours(of: place, on: window.open).filter { !$0.hours.isEmpty }.map(\.title))
		return titles.count > 1 && window.title != "Hours" ? " (\(window.title))" : ""
	}

	// MARK: Buses

	/// The next buses to `destination`, boarding at `origin` where one is given.
	public func nextBus(to destination: String, from origin: String?, in book: BusBook, at now: Date) -> String {
		let origin = origin == destination ? nil : origin
		let today = book.trips(to: destination, from: origin, today: now)
		if let first = today.first {
			let after = today.dropFirst().filter { $0.boards > first.boards }.prefix(2)
			let more = after.isEmpty ? "It’s the last one today." : "After that: \(list(after.map(brief)))."
			return "\(trip(first, to: destination, from: origin)) \(more)"
		}

		if let first = book.laterTrips(to: destination, from: origin, after: now).first {
			let when = day(first.boards, from: now, clock: book.clock)
			return "There are no more buses to \(destination)\(origin.map { " from \($0)" } ?? "") today. "
				+ trip(first, to: destination, from: origin, on: when)
		}

		// No round calls at one and then the other, so say when a bus gets there at all.
		if let origin {
			return "There’s no direct trip listed from \(origin) to \(destination). "
				+ nextBus(to: destination, from: nil, in: book, at: now)
		}
		return "No buses to \(destination) are scheduled in the next two weeks."
	}

	private func trip(_ trip: BusTrip, to destination: String, from origin: String?, on day: String? = nil) -> String {
		let when = day.map { "\($0) at" } ?? "at"
		guard let origin, let departs = trip.departs else {
			return "The next bus to stop at \(destination) is the \(trip.line), \(when) \(time(trip.arrives))."
		}
		return "The next bus to \(destination) is the \(trip.line). It leaves \(origin) \(when) \(time(departs))"
			+ " and arrives at \(time(trip.arrives))."
	}

	private func brief(_ trip: BusTrip) -> String {
		"\(time(trip.boards)) (\(trip.line))"
	}

	// MARK: Dictionary

	/// An entry's definition as plain text, numbered where the word has several senses.
	public func definition(of entry: DictionaryEntry) -> String {
		let senses = entry.senses.map(text(of:))
		guard senses.count > 1 else { return senses.first ?? "" }
		return senses.enumerated().map { "\($0 + 1). \($1)" }.joined(separator: "\n")
	}

	private func text(of sense: DictionarySense) -> String {
		let own = Self.plainText(sense.definition)
		let under = (sense.subsenses ?? []).map(text(of:))
		return ([own] + under).filter { !$0.isEmpty }.joined(separator: " ")
	}

	/// Markdown without its marks: a link keeps its words, and lines run together.
	static func plainText(_ markdown: String) -> String {
		markdown
			.replacingOccurrences(of: #"\[([^\]]*)\]\([^)]*\)"#, with: "$1", options: .regularExpression)
			.replacingOccurrences(of: "**", with: "")
			.split(whereSeparator: \.isWhitespace)
			.joined(separator: " ")
	}

	// MARK: Words

	/// `8 PM`, `4:30 PM`, `noon` or `midnight`; `20:00` where the phone keeps a 24-hour clock.
	func time(_ date: Date) -> String {
		var calendar = Calendar(identifier: .gregorian)
		calendar.timeZone = timeZone
		let parts = calendar.dateComponents([.hour, .minute], from: date)
		if parts.minute == 0, parts.hour == 0 { return "midnight" }
		if parts.minute == 0, parts.hour == 12 { return "noon" }

		var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: timeZone)
			.hour(.defaultDigits(amPM: .abbreviated))
		let twelveHour = [.oneToTwelve, .zeroToEleven].contains(locale.hourCycle)
		if parts.minute != 0 || !twelveHour { style = style.minute(.twoDigits) }
		return date.formatted(style)
	}

	/// `today`, `tomorrow`, `on Monday`, or `on Monday, January 4` once a week or more away.
	private func day(_ date: Date, from now: Date, clock: CampusClock) -> String {
		let start = clock.noon(daysAfter: now, 0)
		let end = clock.noon(daysAfter: date, 0)
		let distance = clock.calendar.dateComponents([.day], from: start, to: end).day ?? 0
		if distance == 0 { return "today" }
		if distance == 1 { return "tomorrow" }
		let style = Date.FormatStyle(locale: Locale(identifier: "en_US"), calendar: clock.calendar, timeZone: clock.calendar.timeZone)
		let weekday = date.formatted(style.weekday(.wide))
		if (2...6).contains(distance) { return "on \(weekday)" }
		return "on \(weekday), \(date.formatted(style.month(.wide).day()))"
	}

	private func sentence(_ text: String) -> String {
		let plain = Self.plainText(text)
		return plain.last.map { ".!?".contains($0) } == true ? plain : plain + "."
	}

	private func list(_ items: [String]) -> String {
		items.count < 3
			? items.joined(separator: " and ")
			: items.dropLast().joined(separator: ", ") + " and " + (items.last ?? "")
	}
}
