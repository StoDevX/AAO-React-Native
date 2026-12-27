import XCTest

@testable import CampusAnswersEngine

final class DictionaryAnswerTests: XCTestCase {
	private func definition(_ json: String) throws -> String {
		writer.definition(of: try decode(json))
	}

	func testMarkdownIsReadAsPlainText() throws {
		XCTAssertEqual(
			try definition(#"{"word": "ASC", "definition": "Call [ext. 3288](tel://5077863288)\nwith **any** questions.\n"}"#),
			"Call ext. 3288 with any questions.")
	}

	func testSeveralSensesAreNumbered() throws {
		XCTAssertEqual(
			try definition(
				#"{"word": "Caf", "senses": [{"definition": "Stav Hall."}, {"definition": "A meal there.", "subsenses": [{"definition": "A date."}]}]}"#),
			"1. Stav Hall.\n2. A meal there. A date.")
	}
}
