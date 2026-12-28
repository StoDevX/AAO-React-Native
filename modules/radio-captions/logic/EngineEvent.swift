/// What the engine is doing.
public enum EngineState: Sendable, Equatable {
	case downloading, reconnecting, captioning, music
	case unavailable(String)
}

/// What the engine tells whoever shows its captions.
public enum EngineEvent: Sendable, Equatable {
	case caption(CaptionUpdate)
	case state(EngineState)
}

/// A piece of transcribed speech. Until it is final, a newer one may replace it.
public struct CaptionUpdate: Sendable, Equatable {
	public let text: String
	public let isFinal: Bool
	public let startSeconds: Double

	public init(text: String, isFinal: Bool, startSeconds: Double) {
		self.text = text
		self.isFinal = isFinal
		self.startSeconds = startSeconds
	}
}
