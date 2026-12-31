import Foundation

/// A bus reaching a stop, and the ride there when it was asked for from another.
public struct BusTrip: Sendable, Equatable {
	public let line: String
	/// When it leaves the stop the rider boards at; nil without one.
	public let departs: Date?
	/// When it reaches the stop asked about.
	public let arrives: Date

	/// The time a rider has to be at a stop.
	public var boards: Date { departs ?? arrives }
}

/// The bus lines, read on the campus clock.
public struct BusBook: Sendable {
	/// The lines the Transit screen shows; a hidden one is retired.
	public let lines: [BusLine]
	let campusZone: TimeZone
	let clock: CampusClock

	init(lines: [BusLine], timeZone: TimeZone) {
		self.lines = lines.filter { $0.hidden != true }
		self.campusZone = timeZone
		self.clock = CampusClock(timeZone: timeZone)
	}

	/// Every stop, with the lines that serve it, in the lines' own order.
	public var stops: [(name: String, lines: [String])] {
		var order: [String] = []
		var servedBy: [String: [String]] = [:]
		for line in lines {
			for stop in line.schedules.flatMap(\.stops) {
				if servedBy[stop] == nil { order.append(stop) }
				if servedBy[stop]?.contains(line.line) != true { servedBy[stop, default: []].append(line.line) }
			}
		}
		return order.map { ($0, servedBy[$0] ?? []) }
	}

	/// The trips to `destination` on `now`'s day that have not left yet, soonest
	/// first. With an `origin`, only rides that board there and reach
	/// `destination` later in the same round.
	func trips(to destination: String, from origin: String?, today now: Date) -> [BusTrip] {
		let minute = clock.startOfMinute(now)
		return trips(to: destination, from: origin, onDayOf: now).filter { minute <= $0.boards }
	}

	/// The first later day, within two weeks, with a trip to `destination`, and
	/// that day's trips.
	func laterTrips(to destination: String, from origin: String?, after now: Date) -> [BusTrip] {
		(1...14).lazy
			.map { trips(to: destination, from: origin, onDayOf: clock.noon(daysAfter: now, $0)) }
			.first { !$0.isEmpty } ?? []
	}

	private func trips(to destination: String, from origin: String?, onDayOf day: Date) -> [BusTrip] {
		lines
			.flatMap { line -> [BusTrip] in
				guard let timetable = timetable(of: line, on: day) else { return [] }
				let lineClock = CampusClock(timeZone: line.timezone.flatMap(TimeZone.init(identifier:)) ?? campusZone)
				return timetable.times.flatMap { round -> [BusTrip] in
					let calls = zip(timetable.stops, round).compactMap { stop, call in
						call.time.map { (stop: stop, at: lineClock.date($0, onDayOf: day)) }
					}
					guard let origin else {
						return calls.filter { $0.stop == destination }.map {
							BusTrip(line: line.line, departs: nil, arrives: $0.at)
						}
					}
					return calls.indices.compactMap { index in
						guard
							calls[index].stop == origin,
							let arrival = calls[(index + 1)...].firstIndex(where: { $0.stop == destination }),
							// A loop calls at a stop twice. The rider boards at its last
							// call before the destination, not the one that goes the long way round.
							!calls[(index + 1)..<arrival].contains(where: { $0.stop == origin })
						else { return nil }
						return BusTrip(line: line.line, departs: calls[index].at, arrives: calls[arrival].at)
					}
				}
			}
			.sorted { ($0.boards, $0.arrives) < ($1.boards, $1.arrives) }
	}

	/// The timetable `line` runs on `day`, or nil when it does not run. A closure
	/// on any of a line's timetables stops the whole line, as on the Transit screen.
	private func timetable(of line: BusLine, on day: Date) -> BusTimetable? {
		let date = clock.day(of: day)
		if line.schedules.contains(where: { $0.closures?.contains { $0.date == date } == true }) { return nil }
		let weekday = clock.weekday(of: day)
		return line.schedules.first { $0.days.contains(weekday) }
	}
}
