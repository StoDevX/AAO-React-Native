import CaptionLogic
import Foundation
import os

/// Reads an engine's events and hands them on through a `CaptionEventCoalescer`, sending a
/// held-back volatile caption once its interval has passed even if nothing newer arrives.
///
/// Taking an event from the coalescer and sending it happen in one critical section, so events
/// reach JavaScript in the order the coalescer produced them, and none is sent once the
/// forwarder is cancelled or its session is no longer the current one.
public final class CaptionForwarder: @unchecked Sendable {
	private struct State {
		var coalescer = CaptionEventCoalescer(now: { ProcessInfo.processInfo.systemUptime })
		var reading: Task<Void, Never>?
		var flushing: Task<Void, Never>?
		var cancelled = false
	}
	private let state = OSAllocatedUnfairLock(initialState: State())
	private let isCurrent: @Sendable () -> Bool
	private let send: @Sendable (EngineEvent) -> Void

	public init(isCurrent: @escaping @Sendable () -> Bool, send: @escaping @Sendable (EngineEvent) -> Void) {
		self.isCurrent = isCurrent
		self.send = send
	}

	public func forward(_ events: AsyncStream<EngineEvent>) {
		let reading = Task { [self] in
			for await event in events { handle(event) }
		}
		state.withLock { $0.reading = reading }
	}

	public func cancel() {
		let tasks = state.withLock { state in
			state.cancelled = true
			return [state.reading, state.flushing]
		}
		tasks.forEach { $0?.cancel() }
	}

	private func handle(_ event: EngineEvent) {
		let wait: Double? = state.withLock { state in
			guard !state.cancelled, isCurrent() else { return nil }
			state.coalescer.accept(event).forEach(send)
			return state.coalescer.dueIn
		}
		if let wait { scheduleFlush(after: wait) }
	}

	/// Starts the task that sends the held-back caption, unless one is already waiting.
	private func scheduleFlush(after delay: Double) {
		state.withLock { held in
			guard held.flushing == nil, !held.cancelled else { return }
			held.flushing = Task { [self] in
				var wait = delay
				while !Task.isCancelled {
					try? await Task.sleep(for: .seconds(wait))
					// Ending and clearing `flushing` happen in the same critical section as
					// the send, so a caption held back just after this one's last check
					// always finds a flusher to wake.
					let next: Double? = self.state.withLock { state in
						if !state.cancelled, isCurrent(), let due = state.coalescer.takeDue() { send(due) }
						let next = state.cancelled ? nil : state.coalescer.dueIn
						if next == nil { state.flushing = nil }
						return next
					}
					guard let next else { return }
					wait = next
				}
				self.state.withLock { $0.flushing = nil }
			}
		}
	}
}
