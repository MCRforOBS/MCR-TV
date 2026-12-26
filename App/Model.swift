import Foundation
import MCRTVKit

@MainActor
final class Model: ObservableObject {
    enum Page: Equatable {
        case find
        case screens
        case play(Studio, Screen)
    }

    @Published private(set) var page: Page
    @Published private(set) var found: [Studio] = []
    @Published private(set) var list: ScreenList?
    /// The studio didn't answer the last time it was asked.
    @Published private(set) var lost = false
    /// Said under a typed address that didn't work.
    @Published private(set) var typedProblem: String?
    @Published private(set) var checking = false
    /// Goes up when the studio is found at a new address, so a picture
    /// that's waiting starts again there.
    @Published private(set) var moves = 0

    private(set) var remembered: Remembered
    private let finder = Finder()
    private var asking: Task<Void, Never>?
    private static let key = "remembered"

    var tv: String { remembered.tv }
    var studioName: String { remembered.studio?.name ?? "" }

    init() {
        let kept = UserDefaults.standard.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(Remembered.self, from: $0) }
        let r = kept ?? Remembered()
        remembered = r
        if let studio = r.studio, let screen = r.screen {
            page = .play(studio, screen)
        } else {
            page = r.studio == nil ? .find : .screens
        }
        save()
        finder.changed = { [weak self] studios in self?.foundNow(studios) }
    }

    private func save() {
        if let d = try? JSONEncoder().encode(remembered) { UserDefaults.standard.set(d, forKey: Self.key) }
    }

    /// The app came to the front or left it.
    func active(_ on: Bool) {
        asking?.cancel()
        asking = nil
        guard on else { return finder.stop() }
        finder.start()
        asking = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }

    private func foundNow(_ studios: [Studio]) {
        found = studios
        for s in studios where remembered.moved(s) {
            save()
            moves += 1
            if case .play(_, let screen) = page, let now = remembered.studio { page = .play(now, screen) }
        }
    }

    /// Asks the studio for its screens, only while they're being picked.
    private func refresh() async {
        guard page == .screens, let studio = remembered.studio else { return }
        let answer = await Door.screens(studio)
        guard page == .screens, remembered.studio?.host == studio.host else { return }
        // Another studio at the same address isn't this one.
        guard let answer, studio.id.isEmpty || answer.id == studio.id else {
            lost = true
            return
        }
        lost = false
        list = answer
        remembered.learned(answer)
        save()
    }

    func pick(_ studio: Studio) {
        remembered.studio = studio
        remembered.screen = nil
        save()
        list = nil
        lost = false
        typedProblem = nil
        page = .screens
        Task { await refresh() }
    }

    func typed(_ text: String) async {
        guard let host = Studio.host(typed: text) else {
            typedProblem = "That isn't an address. In MCR | Omni, pick a screen to see it, like 192.168.1.10."
            return
        }
        checking = true
        defer { checking = false }
        let studio = Studio(id: "", name: host, host: host)
        guard let answer = await Door.screens(studio) else {
            typedProblem = "No studio answered at \(host). Check that MCR | Core is running and this Apple TV is on the same network."
            return
        }
        pick(Studio(id: answer.id, name: answer.studio, host: host))
    }

    func play(_ screen: Screen) {
        guard let studio = remembered.studio else { return }
        remembered.screen = screen
        save()
        page = .play(studio, screen)
    }

    /// Back from a picture: it won't start by itself again until picked.
    func leave() {
        remembered.screen = nil
        save()
        page = .screens
        Task { await refresh() }
    }

    func changeStudio() {
        typedProblem = nil
        page = .find
    }

    func backToScreens() {
        if remembered.studio != nil { page = .screens }
    }
}
