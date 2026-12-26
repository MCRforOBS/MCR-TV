import XCTest
@testable import MCRTVKit

final class KitTests: XCTestCase {
    func testAddresses() {
        let s = Studio(id: "c", name: "Riverside", host: "192.168.1.10")
        XCTAssertEqual(s.offerURL("lobby")?.absoluteString, "http://192.168.1.10:8880/lobby/whep")
        XCTAssertEqual(s.steadyURL("lobby")?.absoluteString, "http://192.168.1.10:8888/screen-lobby/index.m3u8")
        XCTAssertEqual(s.pingURL("lobby", tv: "ab12")?.absoluteString, "http://192.168.1.10:8880/ping?d=lobby&id=ab12")
        XCTAssertEqual(Studio(id: "", name: "", host: "fe80::1").screensURL?.absoluteString, "http://[fe80::1]:8880/screens.json")
    }

    func testTypedAddresses() {
        for (typed, host) in [
            (" 192.168.1.10 ", "192.168.1.10"),
            ("http://192.168.1.10:8880/lobby?stage", "192.168.1.10"),
            ("Studio-PC.local", "studio-pc.local"),
            ("[fe80::1]:8880", "fe80::1"),
            ("fe80::1", "fe80::1"),
        ] { XCTAssertEqual(Studio.host(typed: typed), host, typed) }
        for bad in ["", "  ", "not an address", "http://", "a@b", "-x", "[fe80::1"] {
            XCTAssertNil(Studio.host(typed: bad), bad)
        }
    }

    func testTheListFromCore() throws {
        let json = #"{"v":1,"id":"core-1","studio":"Riverside","later":true,"screens":[{"id":"lobby","name":"Lobby TV","on":true},{"id":"../x","name":"Bad","on":true}]}"#
        let l = try XCTUnwrap(ScreenList.read(Data(json.utf8)))
        XCTAssertEqual(l.screens, [Screen(id: "lobby", name: "Lobby TV", on: true)])
        XCTAssertNil(ScreenList.read(Data("<html>".utf8)))
    }

    func testRemembering() {
        var r = Remembered(studio: Studio(id: "", name: "192.168.1.10", host: "192.168.1.10"),
                           screen: Screen(id: "lobby", name: "Old name", on: false))
        XCTAssertTrue(r.tv.count == 8 && r.tv.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) })
        r.learned(ScreenList(id: "core-1", studio: "Riverside", screens: [Screen(id: "lobby", name: "Lobby TV", on: true)]))
        XCTAssertEqual(r.studio, Studio(id: "core-1", name: "Riverside", host: "192.168.1.10"))
        XCTAssertEqual(r.screen?.name, "Lobby TV")
        // Another studio at this address never takes its place.
        r.learned(ScreenList(id: "core-2", studio: "Other", screens: []))
        XCTAssertEqual(r.studio?.name, "Riverside")
        // The same studio at a new address does; another one doesn't.
        XCTAssertFalse(r.moved(Studio(id: "core-2", name: "Other", host: "10.0.0.9")))
        XCTAssertTrue(r.moved(Studio(id: "core-1", name: "Riverside", host: "10.0.0.9")))
        XCTAssertFalse(r.moved(Studio(id: "core-1", name: "Riverside", host: "10.0.0.9")))
        XCTAssertEqual(r.studio?.host, "10.0.0.9")
    }

    func testStereo() {
        let sdp = "v=0\r\nm=audio 9 UDP/TLS/RTP/SAVPF 111 9\r\na=rtpmap:111 opus/48000/2\r\na=fmtp:111 minptime=10;useinbandfec=1\r\na=rtpmap:9 G722/8000\r\n"
        let out = Offer.stereo(sdp)
        XCTAssertTrue(out.contains("a=fmtp:111 minptime=10;useinbandfec=1;stereo=1\r\n"))
        XCTAssertEqual(Offer.stereo(out), out)
        XCTAssertEqual(out.components(separatedBy: "\r\n").count, sdp.components(separatedBy: "\r\n").count)
        XCTAssertTrue(Offer.stereo("a=rtpmap:96 opus/48000/2\n").contains("a=fmtp:96 stereo=1"))
    }

    /// Runs the clock until something is asked for.
    private func next(_ w: inout Watch, from: Double, within: Double) -> (Double, [Watch.Do])? {
        var t = from
        while t <= from + within {
            let d = w.tick(t)
            if !d.isEmpty { return (t, d) }
            t += 0.5
        }
        return nil
    }

    func testLowDelayComesBackAfterAStall() {
        var w = Watch()
        XCTAssertEqual(w.begin(0), [.start(.live)])
        for i in 0..<100 { w.picture(Double(i) * 0.1) }
        XCTAssertEqual(w.showing, .playing(.live))
        // Pictures stop at 9.9: noticed, and playing again soon after.
        let (t, d) = next(&w, from: 10, within: 10)!
        XCTAssertEqual(d, [.stop])
        XCTAssertLessThanOrEqual(t, 14)
        let (t2, d2) = next(&w, from: t, within: 5)!
        XCTAssertEqual(d2, [.start(.live)])
        XCTAssertLessThanOrEqual(t2 - t, 1.5)
    }

    func testAStallAfterPlayingNeverLeadsToTheSteadyStream() {
        var w = Watch()
        _ = w.begin(0)
        var t = 0.0
        for _ in 0..<6 {
            w.picture(t)
            XCTAssertEqual(w.failed(.broke, t + 1), [.stop])
            XCTAssertEqual(w.way, .live)
            (t, _) = next(&w, from: t + 1, within: 6)!
        }
    }

    func testABlockedNetworkGetsTheSteadyStream() {
        var w = Watch()
        _ = w.begin(0)
        let (a, _) = next(&w, from: 0, within: 20)!
        let (b, again) = next(&w, from: a, within: 20)!
        XCTAssertEqual(again, [.start(.live)])
        let (c, _) = next(&w, from: b, within: 20)!
        let (d, steady) = next(&w, from: c, within: 20)!
        XCTAssertEqual(steady, [.start(.steady)])
        XCTAssertLessThanOrEqual(d, 20, "a picture is on its way within 20 s")
        w.picture(d + 5)
        XCTAssertEqual(w.showing, .playing(.steady))
        // Playing well: left alone, however long.
        for i in 1..<2000 {
            w.picture(d + 5 + Double(i))
            XCTAssertEqual(w.tick(d + 5 + Double(i)), [])
        }
        // It breaks by itself much later: low delay gets another chance.
        let late = d + 2100
        _ = w.failed(.broke, late)
        XCTAssertEqual(next(&w, from: late, within: 6)!.1, [.start(.live)])
    }

    func testOnlyTheSecondTryMayUseTCP() {
        var w = Watch()
        _ = w.begin(0)
        XCTAssertFalse(w.anyRoad)
        _ = w.tick(8)
        XCTAssertTrue(w.anyRoad)
        XCTAssertEqual(w.tick(9.5), [.start(.live)])
        w.picture(10)
        XCTAssertFalse(w.anyRoad)
    }

    func testAStudioStartingUpStaysOnLowDelay() {
        var w = Watch()
        _ = w.begin(0)
        for t in stride(from: 1.0, to: 100, by: 10) {
            _ = w.failed(.noAnswer, t)
            XCTAssertEqual(w.showing, .lost)
            XCTAssertEqual(w.tick(t + 6), [.start(.live)])
        }
    }

    func testAScreenThatIsntSentWaitsAndNeverGivesUp() {
        var w = Watch()
        var t = 0.0
        _ = w.begin(t)
        for _ in 0..<500 {
            XCTAssertEqual(w.failed(.notSending, t), [.stop])
            XCTAssertEqual(w.showing, .waiting)
            let (n, d) = next(&w, from: t, within: 6)!
            XCTAssertEqual(d, [.start(.live)])
            XCTAssertLessThanOrEqual(n - t, 5.5)
            t = n
        }
        XCTAssertEqual(w.failed(.noAnswer, t), [.stop])
        XCTAssertEqual(w.showing, .lost)
    }

    func testLateNewsIsIgnored() {
        var w = Watch()
        _ = w.begin(0)
        _ = w.failed(.noAnswer, 1)
        w.picture(1.1)
        XCTAssertEqual(w.showing, .lost)
        XCTAssertEqual(w.failed(.broke, 1.2), [])
    }
}
