# Getting MCR | TV onto an Apple TV

The same way as The Plot Tickens: GitHub's Macs build the app and hand it to
Apple, and TestFlight installs it. All of it happens in a web browser.

GitHub's Macs are free only for **public** repositories. The build refuses to
run while this repository is private.

## Once
1. **App ID.** developer.apple.com/account, Certificates, IDs & Profiles,
   Identifiers, +, App IDs, App. Description `MCR TV`, Bundle ID **Explicit**
   `app.mcrsuite.tv`, no extra capabilities.
2. **The app.** appstoreconnect.apple.com, Apps, +, New App. Platform
   **tvOS**, name `MCR TV` (any free name works), Bundle ID
   `app.mcrsuite.tv`, SKU `mcrtv`.
3. **Four secrets** in this repository: Settings, Secrets and variables,
   Actions. The same names and values as The Plot Tickens: `ASC_KEY_ID`,
   `ASC_ISSUER_ID`, `ASC_KEY_P8`, `APPLE_TEAM_ID`. Apple lets a key file be
   downloaded once; if it's gone, make a new key (App Store Connect, Users
   and Access, Integrations, Admin access). Never paste a key anywhere else.

## Each build
1. Actions, Apple TV app, Run workflow, tick **Send it to TestFlight**.
2. 10 to 30 minutes after it finishes, add the build to an Internal Testing
   group in App Store Connect, TestFlight.
3. On the Apple TV, install **TestFlight** from the App Store, signed in with
   the invited Apple account, and install MCR TV.

A TestFlight build works for 90 days; a new build starts the count again.
