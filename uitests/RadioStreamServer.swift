import Foundation
import Network

/// A radio station for the tests: it plays KMNK's recording over and over to
/// whoever connects, so that no test depends on a real station being on the air.
///
/// It runs in the test runner, which shares the simulator's network with the
/// app, and stays off every interface but the loopback one. KMNK's stream in
/// `source/features/campus/__fixtures__/example.college/GET-sources.yaml`
/// names its port.
final class RadioStreamServer {
	private static let port: NWEndpoint.Port = 48917

	/// The recording's bit rate, 32 kbps, in bytes.
	private static let bytesPerSecond = 4_000
	/// What a listener gets at once, so the player can start without a wait.
	private static let headStartSeconds = 6

	private enum ServerError: Error { case noRecording, notReady }

	private let listener: NWListener
	private let queue = DispatchQueue(label: "RadioStreamServer")
	private let recording: Data
	/// The connections being played to. Touched only on `queue`.
	private var listeners: [ObjectIdentifier: (connection: NWConnection, timer: DispatchSourceTimer?)] = [:]

	/// Starts the station, and returns once it can be connected to.
	init() throws {
		guard let url = Bundle(for: Self.self).url(forResource: "kmnk", withExtension: "mp3") else {
			throw ServerError.noRecording
		}
		recording = try Data(contentsOf: url)

		let parameters = NWParameters.tcp
		// The last test's connections may still be closing.
		parameters.allowLocalEndpointReuse = true
		parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: Self.port)
		listener = try NWListener(using: parameters)

		let ready = DispatchSemaphore(value: 0)
		listener.stateUpdateHandler = { state in
			if case .ready = state { ready.signal() }
		}
		listener.newConnectionHandler = { [weak self] connection in self?.accept(connection) }
		listener.start(queue: queue)
		guard ready.wait(timeout: .now() + 10) == .success else {
			listener.cancel()
			throw ServerError.notReady
		}
	}

	/// Goes off the air, dropping whoever is listening.
	func stop() {
		queue.sync {
			listener.cancel()
			for id in Array(listeners.keys) { drop(id) }
		}
	}

	private func accept(_ connection: NWConnection) {
		let id = ObjectIdentifier(connection)
		listeners[id] = (connection, nil)
		connection.stateUpdateHandler = { [weak self] state in
			switch state {
			case .failed, .cancelled: self?.drop(id)
			default: break
			}
		}
		connection.start(queue: queue)
		// Every request gets the station, so its text does not matter.
		connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self] data, _, _, _ in
			if data == nil { self?.drop(id) } else { self?.play(to: id) }
		}
	}

	private func play(to id: ObjectIdentifier) {
		guard let connection = listeners[id]?.connection else { return }
		let header = "HTTP/1.1 200 OK\r\nContent-Type: audio/mpeg\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n"
		var position = 0
		let send = { [recording] (count: Int) in
			let bytes = Data((position..<position + count).map { recording[$0 % recording.count] })
			position += count
			connection.send(content: bytes, completion: .contentProcessed { _ in })
		}
		connection.send(content: Data(header.utf8), completion: .contentProcessed { _ in })
		send(Self.bytesPerSecond * Self.headStartSeconds)

		let timer = DispatchSource.makeTimerSource(queue: queue)
		timer.schedule(deadline: .now() + 1, repeating: 1)
		timer.setEventHandler { send(Self.bytesPerSecond) }
		timer.resume()
		listeners[id]?.timer = timer
	}

	private func drop(_ id: ObjectIdentifier) {
		guard let listener = listeners.removeValue(forKey: id) else { return }
		listener.timer?.cancel()
		listener.connection.cancel()
	}
}
