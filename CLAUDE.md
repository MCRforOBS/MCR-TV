# MCR | TV

The Apple TV app of **Master Control Room Suite** (Swift, SwiftUI): plays
MCR | Omni's "Screens on the network" full screen. Suite-wide decisions live
in the MCR-Manager repo: `docs/DESIGN.md` §13.1 ("MCR | TV"), §7.3 for Core,
§7.5 for Omni. Read them before starting work.

## Working with the product owner
- The owner does not code. Explain in plain language; Claude does the implementation.
- Ask before major architectural choices; record answers in MCR-Manager `docs/DESIGN.md`.
- When the owner has to run commands or click through steps, give **one step at
  a time** and wait for the result before the next.
- Daily rhythm and batch list: MCR-Manager `docs/DESIGN.md` §8.2 and §13.1.

## Rules
- Super basic on purpose (owner, 2026-12-26). It plays; it never controls.
- Talks only to MCR | Core's screens door (port 8880: `/screens.json`,
  `/<screen>/whep`, `/ping`) and the steady stream (8888). Any change there
  is made in MCR-Core `screen_page.rs` first.
- Names, never addresses. Core says its name on the network only for five
  minutes after someone presses "Let TVs find this studio" in Omni
  (DESIGN.md §10.8); the TV remembers the studio by Core's ID and follows it
  to a new address. Typing the address is the way out, not the way in.
- Low delay first (WebRTC, picture and Opus sound; UDP only, then TCP too),
  HLS only after two failed tries. What to do when is decided in `Kit/.../Watch.swift` (no I/O,
  unit tested); the app only carries it out.
- Never a frozen picture: when it isn't playing, the picture is hidden and
  the screen says why. It never gives up trying.
- Anything that can be tested without Apple's libraries goes in `Kit`.
- The app can't be compiled on Linux; `swiftc -frontend -parse` only checks
  the grammar. Say so when a change hasn't been built on a Mac.
- Permissive dependencies only. Nothing is collected or logged.
- Naming: `MCR | <Name>`.

## Builds
- `.github/workflows/tvos.yml`, by hand only. It refuses to run on a private
  repository, because Mac time there costs money (owner: no GitHub budget).

## Branches
- Ongoing work goes on `dev`: branch from it and open pull requests against it.
- Merge pull requests with a merge commit (not squash).

## Checks
- `swift test --package-path Kit`
- `swiftc -frontend -parse` on every file in `App/`
