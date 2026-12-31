import Foundation

#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Which campus the app is for and where its data is, as JavaScript hands it
/// over. Siri can ask a question with the app closed and no JavaScript
/// running, so it is kept on disk.
public struct CampusConfiguration: Codable, Equatable, Sendable {
	/// The campus's id, such as `edu.stolaf`.
	public var campus: String
	/// The campus's time zone, such as `America/Chicago`.
	public var timeZone: String
	/// Each feed's address; nil where the campus does not have the feature.
	/// `hours` answers with no break applied, so a saved copy stays right when
	/// one begins; `breaks` says when they are.
	public var hours: URL?
	public var breaks: URL?
	public var dictionary: URL?
	public var buses: URL?
	/// The bus stop on campus, which a trip starts from unless one is named.
	public var homeStop: String?

	public init(
		campus: String, timeZone: String, hours: URL? = nil, breaks: URL? = nil,
		dictionary: URL? = nil, buses: URL? = nil, homeStop: String? = nil
	) {
		self.campus = campus
		self.timeZone = timeZone
		self.hours = hours
		self.breaks = breaks
		self.dictionary = dictionary
		self.buses = buses
		self.homeStop = homeStop
	}

	var zone: TimeZone { TimeZone(identifier: timeZone) ?? .current }
}

/// Data, and whether it is an old copy given because the server did not answer.
public struct Loaded<Value: Sendable>: Sendable {
	public let value: Value
	/// When an old copy was fetched; nil for a current one.
	public let staleSince: Date?
}

public enum CampusStoreError: Error, Equatable {
	/// The app has not been opened since it was installed, or no campus is picked.
	case noCampus
	/// The campus has no such feature.
	case notOffered
	/// The server did not answer, and nothing is saved.
	case unavailable
	/// The server answered with a failing status.
	case status(Int)
}

/// Fetches the campus's data and keeps the last copy of each feed, so an answer
/// needs neither the app open nor, once a feed has been fetched, a connection.
public actor CampusStore {
	public typealias Fetch = @Sendable (URL) async throws -> Data

	/// The app's own store.
	public static let shared = CampusStore(
		directory: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
			.appending(path: "CampusAnswers", directoryHint: .isDirectory),
		fetch: CampusStore.fetchFromServer,
		now: { Date() })

	private struct Copy: Codable {
		/// The address it came from, so another campus's copy is never read as this one's.
		var url: URL
		var fetchedAt: Date
		var body: Data
	}

	private let directory: URL
	private let fetch: Fetch
	private let now: @Sendable () -> Date

	public init(directory: URL, fetch: @escaping Fetch, now: @escaping @Sendable () -> Date) {
		self.directory = directory
		self.fetch = fetch
		self.now = now
	}

	// MARK: Configuration

	/// Saves which campus to answer for; nil answers for none.
	public func configure(_ configuration: CampusConfiguration?) throws {
		let file = directory.appending(path: "configuration.json")
		guard let configuration else {
			try? FileManager.default.removeItem(at: directory)
			return
		}
		guard configuration != self.configuration else { return }
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		try JSONEncoder().encode(configuration).write(to: file, options: .atomic)
	}

	public var configuration: CampusConfiguration? {
		guard let data = try? Data(contentsOf: directory.appending(path: "configuration.json")) else { return nil }
		return try? JSONDecoder().decode(CampusConfiguration.self, from: data)
	}

	private func requireConfiguration() throws -> CampusConfiguration {
		guard let configuration else { throw CampusStoreError.noCampus }
		return configuration
	}

	// MARK: Feeds

	public func hours() async throws -> Loaded<HoursBook> {
		let configuration = try requireConfiguration()
		async let places = load(Envelope<Lossy<Place>>.self, "hours", from: configuration.hours, maxAge: 10 * 60)
		async let calendar = breaks(configuration)
		let (loaded, breaks) = try await (places, calendar)
		return Loaded(
			value: HoursBook(places: loaded.value.data.elements, calendar: breaks, timeZone: configuration.zone),
			staleSince: loaded.staleSince)
	}

	/// The break calendar. A campus that keeps none answers 404, and its usual
	/// hours stand. Any other failure is one: without the calendar, a place
	/// shut for a break would be called open.
	private func breaks(_ configuration: CampusConfiguration) async throws -> BreakCalendar? {
		guard configuration.breaks != nil else { return nil }
		do {
			return try await load(Envelope<BreakCalendar>.self, "breaks", from: configuration.breaks, maxAge: 60 * 60).value.data
		} catch CampusStoreError.status(404) {
			return nil
		}
	}

	public func dictionary() async throws -> Loaded<[DictionaryEntry]> {
		let loaded = try await load(
			Envelope<Lossy<DictionaryEntry>>.self, "dictionary", from: requireConfiguration().dictionary, maxAge: 24 * 60 * 60)
		return Loaded(value: loaded.value.data.elements, staleSince: loaded.staleSince)
	}

	public func buses() async throws -> Loaded<BusBook> {
		let configuration = try requireConfiguration()
		// Read strictly: a line dropped for one bad record would leave a trip out without a word.
		let loaded = try await load(Envelope<[BusLine]>.self, "buses", from: configuration.buses, maxAge: 60 * 60)
		return Loaded(value: BusBook(lines: loaded.value.data, timeZone: configuration.zone), staleSince: loaded.staleSince)
	}

	/// A feed's data: the saved copy while it is younger than `maxAge`, else the
	/// server's, else the saved copy however old it is.
	private func load<Value: Decodable & Sendable>(
		_ type: Value.Type, _ name: String, from url: URL?, maxAge: TimeInterval
	) async throws -> Loaded<Value> {
		guard let url else { throw CampusStoreError.notOffered }
		let file = directory.appending(path: "\(name).json")
		let copy = (try? Data(contentsOf: file))
			.flatMap { try? JSONDecoder().decode(Copy.self, from: $0) }
			.flatMap { $0.url == url ? $0 : nil }
		let saved = copy.flatMap { copy in
			(try? JSONDecoder().decode(type, from: copy.body)).map { (value: $0, fetchedAt: copy.fetchedAt) }
		}

		if let saved, (0..<maxAge).contains(now().timeIntervalSince(saved.fetchedAt)) {
			return Loaded(value: saved.value, staleSince: nil)
		}

		do {
			let body = try await fetch(url)
			// Decoded before it is saved, so an answer nothing can read never replaces one that can be.
			let value = try JSONDecoder().decode(type, from: body)
			if let data = try? JSONEncoder().encode(Copy(url: url, fetchedAt: now(), body: body)) {
				try? data.write(to: file, options: .atomic)
			}
			return Loaded(value: value, staleSince: nil)
		} catch {
			if let saved { return Loaded(value: saved.value, staleSince: saved.fetchedAt) }
			if let known = error as? CampusStoreError { throw known }
			throw CampusStoreError.unavailable
		}
	}

	/// Siri gives an intent little time, so a slow server gives way to the saved copy.
	private static let timeout: TimeInterval = 6

	private static let fetchFromServer: Fetch = { url in
		let (data, response) = try await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: timeout))
		if let status = (response as? HTTPURLResponse)?.statusCode, !(200..<300).contains(status) {
			throw CampusStoreError.status(status)
		}
		return data
	}
}
