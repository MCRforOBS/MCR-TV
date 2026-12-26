# MCR | TV

The Apple TV app of **Master Control Room Suite**. It shows one of MCR |
Omni's "Screens on the network" full screen, with sound, and keeps it
playing by itself: lobby TVs, green rooms, overflow halls.

- Finds the studio by name, picks a screen by name; no addresses.
- About 0.2 s behind over WebRTC (measured from the encoder to a decoder on
  one computer; a real TV adds its own picture processing). Networks that
  block that get the steady stream (HLS), several seconds behind.
- Remembers its screen, starts it when the app opens, and comes back by
  itself after a restart or a network drop.
- Only plays. It never records and collects nothing.

Needs an Apple TV with tvOS 17 or later, on the same network as MCR | Core.

`Kit/` holds the logic (tested with `swift test --package-path Kit`, on
Linux too), `App/` the app. `xcodegen generate` makes the Xcode project.
Getting it onto a TV: `docs/TESTFLIGHT.md`.
