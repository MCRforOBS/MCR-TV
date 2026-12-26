import Foundation

/// A studio this TV can play from. The TV remembers it after finding it
/// once; `host` is never shown unless someone typed it.
public struct Studio: Codable, Equatable, Identifiable, Sendable {
    /// Core's permanent ID, empty until the studio has answered once.
    public var id: String
    public var name: String
    /// An address or a name on the network, without a port.
    public var host: String

    public init(id: String, name: String, host: String) {
        self.id = id
        self.name = name
        self.host = host
    }

    /// Core's door for screens.
    public static let port = 8880
    /// The steady stream (HLS).
    public static let steadyPort = 8888

    private func url(_ port: Int, _ path: String) -> URL? {
        let h = host.contains(":") ? "[\(host)]" : host
        return URL(string: "http://\(h):\(port)/\(path)")
    }

    public var screensURL: URL? { url(Self.port, "screens.json") }

    /// Where the low-delay offer for a screen goes.
    public func offerURL(_ screen: String) -> URL? { url(Self.port, "\(screen)/whep") }

    public func steadyURL(_ screen: String) -> URL? {
        url(Self.steadyPort, "screen-\(screen)/index.m3u8")
    }

    /// Tells Core this TV is watching, so the studio can count it.
    public func pingURL(_ screen: String, tv: String) -> URL? {
        url(Self.port, "ping?d=\(screen)&id=\(tv)")
    }

    /// What someone typed, as a host: takes a whole address copied from
    /// MCR | Omni too. Nil when it can't be one.
    public static func host(typed: String) -> String? {
        var s = typed.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        for start in ["http://", "https://"] where s.hasPrefix(start) {
            s.removeFirst(start.count)
        }
        if let end = s.firstIndex(where: { "/?#".contains($0) }) { s = String(s[..<end]) }
        if s.hasPrefix("[") {
            // [IPv6], with or without a port.
            guard let close = s.firstIndex(of: "]") else { return nil }
            s = String(s[s.index(after: s.startIndex)..<close])
        } else if s.filter({ $0 == ":" }).count == 1, let colon = s.firstIndex(of: ":") {
            s = String(s[..<colon])
        }
        let ok = !s.isEmpty && s.count <= 253 && s.unicodeScalars.allSatisfy {
            $0.isASCII && (CharacterSet.alphanumerics.contains($0) || ".-:".unicodeScalars.contains($0))
        }
        return ok && !s.hasPrefix(".") && !s.hasPrefix("-") ? s : nil
    }
}

/// One of Omni's "Screens on the network".
public struct Screen: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var name: String
    /// Whether the studio is sending it now.
    public var on: Bool

    public init(id: String, name: String, on: Bool) {
        self.id = id
        self.name = name
        self.on = on
    }

    /// An id as Omni makes them; anything else is left out, so nothing
    /// strange ends up in an address.
    var good: Bool {
        !id.isEmpty && id.count <= 64 && id.utf8.allSatisfy {
            (97...122).contains($0) || (48...57).contains($0) || $0 == 45 || $0 == 95
        }
    }
}

/// Core's answer to `/screens.json`.
public struct ScreenList: Codable, Equatable, Sendable {
    public var id: String
    public var studio: String
    public var screens: [Screen]

    public static func read(_ data: Data) -> ScreenList? {
        guard var list = try? JSONDecoder().decode(ScreenList.self, from: data) else { return nil }
        list.screens = list.screens.filter(\.good)
        return list
    }
}

/// What this TV keeps between starts.
public struct Remembered: Codable, Equatable, Sendable {
    public var studio: Studio?
    /// The screen it plays by itself when the app opens.
    public var screen: Screen?
    /// A made-up name for this TV, for counting only.
    public var tv: String

    public init(studio: Studio? = nil, screen: Screen? = nil, tv: String = Remembered.newTV()) {
        self.studio = studio
        self.screen = screen
        self.tv = tv
    }

    public static func newTV() -> String {
        String((0..<8).map { _ in "abcdefghijklmnopqrstuvwxyz0123456789".randomElement()! })
    }

    /// The studio answered: learn its ID and name.
    public mutating func learned(_ list: ScreenList) {
        guard var s = studio, s.id.isEmpty || s.id == list.id else { return }
        s.id = list.id
        s.name = list.studio
        studio = s
        if let now = screen, let same = list.screens.first(where: { $0.id == now.id }) { screen = same }
    }

    /// A studio was found on the network. True when it's the one this TV
    /// uses, at a new address.
    public mutating func moved(_ found: Studio) -> Bool {
        guard var s = studio, !s.id.isEmpty, s.id == found.id, s.host != found.host else { return false }
        s.host = found.host
        studio = s
        return true
    }
}
