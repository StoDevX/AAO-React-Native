import Foundation

/// Matches what someone said to the names in the data: "stav" to Stav Hall,
/// "target" to Cub/Target, "rolvaag" to Rølvaag Library.
public enum CampusNames {
	/// The other ways someone might say `name`, for Siri to listen for.
	public static func synonyms(for name: String) -> [String] {
		var found: [String] = []
		func add(_ candidate: some StringProtocol) {
			let trimmed = candidate.trimmingCharacters(in: .whitespaces)
			if trimmed.count > 1, trimmed != name, !found.contains(trimmed) { found.append(trimmed) }
		}

		// One stop named for two places, such as Cub/Target.
		let parts = name.split(separator: "/")
		if parts.count > 1 { parts.forEach(add) }

		var short = name
		if short.hasPrefix("The ") { short.removeFirst(4) }
		for ending in [" Hall", " College"] where short.hasSuffix(ending) { short.removeLast(ending.count) }
		add(short)
		add(plain(name))
		add(plain(short))
		return found
	}

	/// The candidates `query` names, best first. Only the best kind of match is
	/// kept, so "Skoglund" finds Skoglund and not Skoglund Pool beside it.
	public static func matches<Candidate>(
		_ query: String, in candidates: [Candidate], names: (Candidate) -> [String]
	) -> [Candidate] {
		let wanted = words(query)
		guard !wanted.isEmpty else { return [] }
		let ranked = candidates.compactMap { candidate -> (rank: Int, candidate: Candidate)? in
			names(candidate).compactMap { rank(wanted, against: words($0)) }.min().map { ($0, candidate) }
		}
		guard let best = ranked.map(\.rank).min() else { return [] }
		return ranked.filter { $0.rank == best }.map(\.candidate)
	}

	/// How well `wanted` names something called `name`: 0 is the name itself, 1
	/// starts each of its words, and 2 holds the whole name among others, as
	/// "stav dining hall" does Stav.
	private static func rank(_ wanted: [String], against name: [String]) -> Int? {
		guard !name.isEmpty else { return nil }
		if wanted == name { return 0 }
		if wanted.allSatisfy({ word in name.contains { $0.hasPrefix(word) } }) { return 1 }
		if name.allSatisfy(wanted.contains) { return 2 }
		return nil
	}

	private static func words(_ text: String) -> [String] {
		plain(text).lowercased()
			.replacingOccurrences(of: "'", with: "")
			.split { !$0.isLetter && !$0.isNumber }
			.map(String.init)
			.filter { $0 != "the" }
	}

	/// `text` in the letters of a plain keyboard. Unicode gives ø and æ no accent to drop.
	private static func plain(_ text: String) -> String {
		[("ø", "o"), ("Ø", "O"), ("æ", "ae"), ("Æ", "Ae"), ("’", "'")]
			.reduce(text) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
			.folding(options: .diacriticInsensitive, locale: nil)
	}
}
