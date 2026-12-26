import Foundation
import MCRTVKit

/// What this TV asks MCR | Core: the screens' names, a picture, and "I'm
/// watching". It never sends anything else.
enum Door {
    private static let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 5
        c.waitsForConnectivity = false
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: c)
    }()

    static func screens(_ studio: Studio) async -> ScreenList? {
        guard let url = studio.screensURL,
              let (data, response) = try? await session.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200
        else { return nil }
        return ScreenList.read(data)
    }

    enum Answer {
        case sdp(String)
        case trouble(Watch.Trouble)
    }

    static func offer(_ sdp: String, _ studio: Studio, _ screen: String) async -> Answer {
        guard let url = studio.offerURL(screen) else { return .trouble(.noAnswer) }
        var r = URLRequest(url: url)
        r.httpMethod = "POST"
        r.setValue("application/sdp", forHTTPHeaderField: "Content-Type")
        r.httpBody = Data(sdp.utf8)
        guard let (data, response) = try? await session.data(for: r) else { return .trouble(.noAnswer) }
        switch (response as? HTTPURLResponse)?.statusCode {
        case 201: return .sdp(String(decoding: data, as: UTF8.self))
        case 404: return .trouble(.notSending)
        default: return .trouble(.noAnswer)
        }
    }

    /// Whether the steady stream is there; nil when it is.
    static func steady(_ url: URL) async -> Watch.Trouble? {
        guard let (_, response) = try? await session.data(from: url) else { return .noAnswer }
        return (response as? HTTPURLResponse)?.statusCode == 200 ? nil : .notSending
    }

    static func ping(_ studio: Studio, _ screen: String, tv: String) async {
        guard let url = studio.pingURL(screen, tv: tv) else { return }
        _ = try? await session.data(from: url)
    }
}
