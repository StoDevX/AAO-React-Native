import Speech
import XCTest

/// Skips the test on a machine with no speech recognition at all, such as a virtual Mac, where
/// the engine rightly stops at "not available in this language" before it reads any audio.
func skipWithoutSpeechRecognition() async throws {
	guard await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: "en-US")) != nil else {
		throw XCTSkip("this machine cannot transcribe en-US speech")
	}
}
