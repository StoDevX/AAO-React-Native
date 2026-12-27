import AppIntents
import CoreSpotlight
import CryptoKit
import Foundation
import os
internal import CampusAnswers

/// The campus's entities in Spotlight, where Siri AI finds them. An actor,
/// since Core Spotlight calls using a named index from two threads at once a
/// programming error.
actor CampusIndex {
	static let shared = CampusIndex()

	private static let name = "CampusAnswers"
	private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? name, category: "Spotlight")

	private let index = CSSearchableIndex(name: name)

	/// Lets the module that hears about the campus from JavaScript refresh the
	/// index. AppDelegate calls it at launch.
	static func start() {
		CampusIndexing.refresh = { await shared.refresh() }
	}

	/// Brings the index up to date with the store, touching only the kinds of
	/// entity that changed.
	func refresh() async {
		guard CSSearchableIndex.isIndexingAvailable() else { return }
		await replace(PlaceEntity.self) { entity in [entity.id, entity.category] } with: {
			try await PlaceQuery().suggestedEntities()
		}
		await replace(DictionaryWordEntity.self) { entity in [entity.id, entity.definition] } with: {
			try await DictionaryWordQuery().suggestedEntities()
		}
		await replace(BusStopEntity.self) { entity in [entity.id] + entity.lines } with: {
			try await BusStopQuery().suggestedEntities()
		}
		// The shortcuts' phrases name the entities, so they follow the index.
		CampusShortcuts.updateAppShortcutParameters()
	}

	/// Adds or updates `entities`.
	func add(_ entities: [some IndexedEntity]) async throws {
		try await index.indexAppEntities(entities)
	}

	/// Replaces every entity of one kind, unless this build has already indexed
	/// the same `facts` of them. An update may describe an entity differently, so
	/// each build indexes afresh.
	private func replace<Entity: IndexedEntity>(
		_ type: Entity.Type, facts: (Entity) -> [String], with load: () async throws -> [Entity]
	) async {
		let key = "\(Self.name).indexed.\(Entity.self)"
		do {
			let entities: [Entity]
			do {
				entities = try await load()
			} catch AnswerFailure.noCampus, AnswerFailure.notOffered {
				// This campus has none, so whatever another left goes.
				entities = []
			}
			let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
			let digest = try SHA256.hash(data: JSONEncoder().encode([[build]] + entities.map(facts)))
				.map { String(format: "%02x", $0) }.joined()
			guard UserDefaults.standard.string(forKey: key) != digest else { return }

			// Forgotten first, so a replacement cut short is done again next launch.
			UserDefaults.standard.removeObject(forKey: key)
			try await index.deleteAppEntities(ofType: type)
			if !entities.isEmpty { try await index.indexAppEntities(entities) }
			UserDefaults.standard.set(digest, forKey: key)
		} catch {
			// The last index still stands; the next launch tries again.
			Self.logger.error("Could not index \(String(describing: type)): \(String(describing: error))")
		}
	}
}
