import Foundation

/// What Spotlight was last given for one kind of entity, and when.
public struct IndexStamp: Codable, Equatable, Sendable {
	/// A digest of the build and of the entities' facts.
	public let digest: String
	public let indexedAt: Date

	public init(digest: String, indexedAt: Date) {
		self.digest = digest
		self.indexedAt = indexedAt
	}

	/// How long an index stands. Spotlight drops an item a month after it was
	/// indexed, and a restored backup can bring back this stamp without the
	/// index, so the same facts are indexed again well inside the month.
	static let lifetime: TimeInterval = 14 * 24 * 60 * 60

	/// Whether Spotlight still holds what `digest` describes.
	public func covers(_ digest: String, at now: Date) -> Bool {
		self.digest == digest && (0..<Self.lifetime).contains(now.timeIntervalSince(indexedAt))
	}
}
