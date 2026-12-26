import Foundation
import MCRTVKit
import Network

/// Looks for studios that say their name on the network ("Let TVs find this
/// studio" in MCR | Omni).
@MainActor
final class Finder {
    var changed: (([Studio]) -> Void)?

    private var browser: NWBrowser?
    private var studios: [String: Studio] = [:]
    private var lookups: [String: NWConnection] = [:]

    func start() {
        guard browser == nil else { return }
        let b = NWBrowser(for: .bonjourWithTXTRecord(type: "_mcr-tv._tcp", domain: nil), using: .tcp)
        b.browseResultsChangedHandler = { [weak self] results, _ in
            MainActor.assumeIsolated { self?.update(results) }
        }
        b.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                // Waiting for the network, or permission was just given: a
                // failed browser never recovers by itself, so make a new one.
                guard case .failed = state, let self, self.browser === b else { return }
                self.stop()
                Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .seconds(3))
                    self?.start()
                }
            }
        }
        browser = b
        b.start(queue: .main)
    }

    func stop() {
        browser?.cancel()
        browser = nil
        lookups.values.forEach { $0.cancel() }
        lookups = [:]
        studios = [:]
        changed?([])
    }

    private func update(_ results: Set<NWBrowser.Result>) {
        var seen = Set<String>()
        for r in results {
            guard case .service(let name, _, _, _) = r.endpoint,
                  case .bonjour(let txt) = r.metadata,
                  let id = txt["id"], !id.isEmpty, id.count <= 64
            else { continue }
            seen.insert(id)
            if studios[id] == nil, lookups[id] == nil { look(up: r.endpoint, id: id, name: name) }
        }
        for id in studios.keys where !seen.contains(id) { studios[id] = nil }
        for (id, c) in lookups where !seen.contains(id) {
            c.cancel()
            lookups[id] = nil
        }
        tell()
    }

    /// The service's address, learned by connecting to it.
    private func look(up endpoint: NWEndpoint, id: String, name: String) {
        let p = NWParameters.tcp
        (p.defaultProtocolStack.internetProtocol as? NWProtocolIP.Options)?.version = .v4
        let c = NWConnection(to: endpoint, using: p)
        lookups[id] = c
        c.stateUpdateHandler = { [weak self, weak c] state in
            MainActor.assumeIsolated {
                guard let self, let c, self.lookups[id] === c else { return }
                switch state {
                case .ready:
                    if case .hostPort(.ipv4(let a), _)? = c.currentPath?.remoteEndpoint {
                        // "192.168.1.10%en0" on some networks.
                        let host = "\(a)".split(separator: "%").first.map(String.init) ?? "\(a)"
                        self.studios[id] = Studio(id: id, name: name, host: host)
                        self.tell()
                    }
                    self.end(id)
                case .failed, .cancelled: self.end(id)
                default: break
                }
            }
        }
        c.start(queue: .main)
    }

    private func end(_ id: String) {
        guard let c = lookups.removeValue(forKey: id) else { return }
        c.cancel()
    }

    private func tell() {
        changed?(studios.values.sorted { ($0.name, $0.id) < ($1.name, $1.id) })
    }
}
