import Foundation

/// The low-delay (WebRTC) offer.
public enum Offer {
    /// Asks for stereo: without it, players mix the sound down to mono.
    public static func stereo(_ sdp: String) -> String {
        let newline = sdp.contains("\r\n") ? "\r\n" : "\n"
        var lines = sdp.components(separatedBy: newline)
        let opus = lines.compactMap { line -> String? in
            guard line.hasPrefix("a=rtpmap:"), line.lowercased().contains(" opus/48000") else { return nil }
            return line.dropFirst("a=rtpmap:".count).split(separator: " ").first.map(String.init)
        }
        for payload in opus {
            let start = "a=fmtp:\(payload) "
            if let i = lines.firstIndex(where: { $0.hasPrefix(start) }) {
                if !lines[i].contains("stereo=1") { lines[i] += ";stereo=1" }
            } else if let i = lines.firstIndex(where: { $0.hasPrefix("a=rtpmap:\(payload) ") }) {
                lines.insert(start + "stereo=1", at: i + 1)
            }
        }
        return lines.joined(separator: newline)
    }
}
