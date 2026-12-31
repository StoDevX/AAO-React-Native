import AppIntents
import CoreSpotlight
import Foundation
internal import CampusAnswers

// What Siri and Spotlight know the campus by. Each entity is indexed by what
// stays true of it: a place's hours and the next bus are never in the index,
// where they would go on being found once they were wrong. The intents in
// CampusIntents.swift look those up when asked.

// MARK: Places

struct PlaceEntity: IndexedEntity {
	static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Campus Place")
	static let defaultQuery = PlaceQuery()

	/// The place's name, which the Hours screens open it by too.
	let id: String

	@Property(title: "Name")
	var name: String

	@Property(title: "Category")
	var category: String

	private let subtitle: String?
	private let abbreviation: String?

	init(_ place: Place) {
		id = place.name
		subtitle = place.subtitle
		abbreviation = place.abbreviation
		name = place.name
		category = place.category
	}

	/// Everything someone might call the place, other than its name.
	private var synonyms: [String] {
		CampusNames.synonyms(for: id) + [abbreviation, subtitle].compactMap { $0 }
	}

	var displayRepresentation: DisplayRepresentation {
		DisplayRepresentation(
			title: "\(id)",
			subtitle: "\(subtitle ?? category)",
			image: DisplayRepresentation.Image(systemName: "building.2"),
			synonyms: synonyms.map { "\($0)" })
	}

	var attributeSet: CSSearchableItemAttributeSet {
		let attributes = CSSearchableItemAttributeSet()
		attributes.contentDescription = [subtitle, "\(category). A place on campus with posted hours."]
			.compactMap { $0 }.joined(separator: ". ")
		attributes.keywords = synonyms + [category, "hours", "open", "closed"]
		return attributes
	}
}

struct PlaceQuery: EntityStringQuery, IndexedEntityQuery {
	private func places() async throws -> [Place] {
		try await answering { try await CampusStore.shared.hours().value.places }
	}

	func entities(for identifiers: [String]) async throws -> [PlaceEntity] {
		try await places().filter { identifiers.contains($0.name) }.map(PlaceEntity.init)
	}

	func entities(matching string: String) async throws -> [PlaceEntity] {
		CampusNames.matches(string, in: try await places()) { place in
			[place.name, place.subtitle, place.abbreviation].compactMap { $0 } + CampusNames.synonyms(for: place.name)
		}
		.map(PlaceEntity.init)
	}

	func suggestedEntities() async throws -> [PlaceEntity] {
		try await places().map(PlaceEntity.init)
	}

	func reindexEntities(for identifiers: [String], indexDescription: CSSearchableIndexDescription) async throws {
		try await CampusIndex.shared.add(entities(for: identifiers))
	}

	func reindexAllEntities(indexDescription: CSSearchableIndexDescription) async throws {
		try await CampusIndex.shared.add(suggestedEntities())
	}
}

// MARK: Dictionary

struct DictionaryWordEntity: IndexedEntity {
	static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Campus Dictionary Word")
	static let defaultQuery = DictionaryWordQuery()

	/// The word, which the Dictionary opens it by too.
	let id: String

	@Property(title: "Word")
	var word: String

	@Property(title: "Definition")
	var definition: String

	init(_ entry: DictionaryEntry) {
		id = entry.word
		word = entry.word
		definition = AnswerWriter().definition(of: entry)
	}

	var displayRepresentation: DisplayRepresentation {
		DisplayRepresentation(
			title: "\(id)",
			subtitle: "\(definition)",
			image: DisplayRepresentation.Image(systemName: "character.book.closed"),
			synonyms: CampusNames.synonyms(for: id).map { "\($0)" })
	}

	var attributeSet: CSSearchableItemAttributeSet {
		let attributes = CSSearchableItemAttributeSet()
		attributes.contentDescription = definition
		attributes.keywords = CampusNames.synonyms(for: id) + ["definition", "campus slang"]
		return attributes
	}
}

struct DictionaryWordQuery: EntityStringQuery, IndexedEntityQuery {
	private func entries() async throws -> [DictionaryEntry] {
		try await answering { try await CampusStore.shared.dictionary().value }
	}

	func entities(for identifiers: [String]) async throws -> [DictionaryWordEntity] {
		try await entries().filter { identifiers.contains($0.word) }.map(DictionaryWordEntity.init)
	}

	func entities(matching string: String) async throws -> [DictionaryWordEntity] {
		CampusNames.matches(string, in: try await entries()) { [$0.word] + CampusNames.synonyms(for: $0.word) }
			.map(DictionaryWordEntity.init)
	}

	func suggestedEntities() async throws -> [DictionaryWordEntity] {
		try await entries().map(DictionaryWordEntity.init)
	}

	func reindexEntities(for identifiers: [String], indexDescription: CSSearchableIndexDescription) async throws {
		try await CampusIndex.shared.add(entities(for: identifiers))
	}

	func reindexAllEntities(indexDescription: CSSearchableIndexDescription) async throws {
		try await CampusIndex.shared.add(suggestedEntities())
	}
}

// MARK: Bus stops

struct BusStopEntity: IndexedEntity {
	static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Bus Stop")
	static let defaultQuery = BusStopQuery()

	/// The stop's name, as the timetables give it.
	let id: String

	@Property(title: "Name")
	var name: String

	@Property(title: "Bus Lines")
	var lines: [String]

	init(name: String, lines: [String]) {
		id = name
		self.name = name
		self.lines = lines
	}

	var displayRepresentation: DisplayRepresentation {
		DisplayRepresentation(
			title: "\(id)",
			subtitle: "\(lines.joined(separator: ", "))",
			image: DisplayRepresentation.Image(systemName: "bus"),
			synonyms: CampusNames.synonyms(for: id).map { "\($0)" })
	}

	var attributeSet: CSSearchableItemAttributeSet {
		let attributes = CSSearchableItemAttributeSet()
		attributes.contentDescription = "A bus stop served by \(lines.joined(separator: ", "))."
		attributes.keywords = CampusNames.synonyms(for: id) + lines + ["bus", "bus stop", "transit"]
		return attributes
	}
}

struct BusStopQuery: EntityStringQuery, IndexedEntityQuery {
	private func stops() async throws -> [BusStopEntity] {
		try await answering { try await CampusStore.shared.buses().value.stops.map(BusStopEntity.init) }
	}

	func entities(for identifiers: [String]) async throws -> [BusStopEntity] {
		try await stops().filter { identifiers.contains($0.id) }
	}

	func entities(matching string: String) async throws -> [BusStopEntity] {
		CampusNames.matches(string, in: try await stops()) { [$0.id] + CampusNames.synonyms(for: $0.id) }
	}

	func suggestedEntities() async throws -> [BusStopEntity] {
		try await stops()
	}

	func reindexEntities(for identifiers: [String], indexDescription: CSSearchableIndexDescription) async throws {
		try await CampusIndex.shared.add(entities(for: identifiers))
	}

	func reindexAllEntities(indexDescription: CSSearchableIndexDescription) async throws {
		try await CampusIndex.shared.add(suggestedEntities())
	}
}
