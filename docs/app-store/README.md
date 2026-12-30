# Mac App Store submission kit

Everything App Store Connect asks for, ready to paste (or to push with fastlane `deliver`, which reads this same folder layout).

| What | Where |
|---|---|
| Listing text (name, subtitle, promo, description, keywords, URLs, What's New) | `metadata/en-US/*.txt` |
| Copyright and categories | `metadata/copyright.txt`, `metadata/primary_category.txt`, `metadata/secondary_category.txt` |
| Notes and contact for App Review | `metadata/review_information/` |
| Screenshots | `screenshots/en-US/` (none yet, see below) |
| Privacy policy | `../PRIVACY.md`, served at the URL in `metadata/en-US/privacy_url.txt` once pushed |

Anything marked `TODO` in `metadata/` needs a real value before submission.

## Blockers: the app is not sandboxed yet

The Mac App Store requires App Sandbox. Strawberry ships with `com.apple.security.app-sandbox` set to `false` in `Strawberry/Strawberry.entitlements`, and several things assume it. **Do not submit until these are done and tested on a sandboxed build.**

1. **Turn the sandbox on** and add `com.apple.security.files.user-selected.read-write` (and `com.apple.security.files.bookmarks.app-scope` for the bookmarks below).
2. **Folder access needs security-scoped bookmarks.** Rules store `source` and `destination` as plain path strings (`Sync/Models.swift`), and Auto Media Sync stores a destination URL. In a sandbox those paths are unreadable unless the user picked them in an open panel and the app saved a bookmark. Store a bookmark with each rule and call `startAccessingSecurityScopedResource()` around every run (scheduled, on-mount and manual). The `rsync` child inherits the app's access.
3. **Removable cards and drives.** Auto Media Sync reads `DCIM` on a volume the instant it mounts, and `MediaOrganizer` writes into it. The sandbox grants no access to a mounted volume on its own, so an unattended import needs a bookmark to the card or to `/Volumes`, chosen once by the user. Decide how Auto Media Sync is set up (pick the card once and bookmark it, or require the user to confirm on each mount) and describe it truthfully in the listing. `NSRemovableVolumesUsageDescription` is already in `Info.plist`.
4. **rsync.** `Store.swift` prefers `/opt/homebrew/bin/rsync` and `/usr/local/bin/rsync` over `/usr/bin/rsync`, and Preferences lets the user choose a binary. A sandboxed app cannot run a Homebrew binary it cannot read. For the App Store build, pin `/usr/bin/rsync` and remove the "Choose…" rsync control. Check that the flags the app passes (`--delete-during`, `--bwlimit`, `--preallocate`, `--whole-file`, and so on) are all accepted by Apple's `/usr/bin/rsync`, and that `taskpolicy` (`RsyncRunner.swift`) still launches from the sandbox.
5. **Data folder.** `Store.baseDir` is `~/Library/Application Support/Strawberry`. In the sandbox that resolves inside the app container, which is fine for a first release. Existing direct-download users will not carry their rules over, so decide whether the two builds are meant to coexist.
6. **"Reveal in Finder" and "Open Logs Folder"** use `NSWorkspace` on files inside the container and on bookmarked folders. Verify both.
7. **Info.plist and project settings.** `NSHumanReadableCopyright` is empty, `LSApplicationCategoryType` is already `public.app-category.photography`, deployment target is macOS 13.0, `ITSAppUsesNonExemptEncryption` is not set (add it as `false`, the app uses no encryption), and `DEVELOPMENT_TEAM` is not set in the project.

## The listing, field by field

| App Store Connect field | Value | Limit |
|---|---|---|
| Name | Strawberry (see the name note below) | 30 |
| Subtitle | Backups and camera card import | 30 |
| Primary language | English (U.S.) | |
| Bundle ID | `mitera.Strawberry` (from the Xcode project; fixed once the record exists) | |
| SKU | `strawberry-mac` (any unique string; never shown) | |
| Primary category | Photography (matches `LSApplicationCategoryType`) | |
| Secondary category | Utilities | |
| Promotional text | `metadata/en-US/promotional_text.txt` | 170 |
| Description | `metadata/en-US/description.txt` | 4000 |
| Keywords | `metadata/en-US/keywords.txt` | 100 |
| Support URL | TODO | |
| Marketing URL | TODO | |
| Privacy Policy URL | https://github.com/kriogenx0/strawberry/blob/main/docs/PRIVACY.md | |
| What's New | `metadata/en-US/release_notes.txt` | 4000 |
| Copyright | `metadata/copyright.txt` (use the legal name on the developer account) | |
| Version | `MARKETING_VERSION` in the Xcode project (3.0.1 at the time of writing) | |
| Build | `CURRENT_PROJECT_VERSION`; must increase with every upload | |
| Screenshots | 1 to 10 PNGs, e.g. 2880×1800; the menu, Add Sync Rule, Sync History and Organize Media windows work well | |
| App Preview video | none | optional |
| Age rating | every question "None" / "No", result 4+ | |
| App Privacy | Data Not Collected (no data types; nothing leaves the Mac) | |
| Sign-in required | No | |
| Export compliance | answer "No" encryption, or set `ITSAppUsesNonExemptEncryption` to `false` so it is not asked | |
| Content rights | contains no third-party content | |
| Advertising identifier | No | |
| Pricing | your call; Free or a one-time price. Availability: all territories | |
| Release | Automatically after approval, or manual | |
| App Review contact | name, email and **phone number** (required, and not in the repo) | |
| Review notes | `metadata/review_information/notes.txt` | 4000 |

## One-time setup the API cannot do

Do these once in the browser, in this order.

1. **Certificates and profile** (developer.apple.com → Certificates, IDs & Profiles)
   - App ID `mitera.Strawberry` with the App Sandbox capability.
   - An *Apple Distribution* certificate and a *Mac Installer Distribution* certificate.
   - A *Mac App Store* provisioning profile for `mitera.Strawberry`.
   - Optional, for automation: a team-level App Store Connect API key (Users and Access → Integrations) with the *App Manager* role.
2. **App record** (App Store Connect → Apps → +): platform macOS, name, primary language English (U.S.), bundle ID `mitera.Strawberry`, SKU `strawberry-mac`.
3. **App Privacy** on the app's page: "Data Not Collected", then Publish.
4. **Age rating**: answer the questionnaire (all None / No).
5. **Pricing and Availability**: choose the price and territories.
6. **App Review contact phone number** (App Information → App Review Information).
7. Push `docs/PRIVACY.md` to `main` so the privacy policy URL resolves before review starts.

## Building and uploading

Manual route (Xcode):

1. Select the Strawberry target, set the Team under Signing & Capabilities, and confirm App Sandbox is on.
2. Product → Archive.
3. In the Organizer, Distribute App → App Store Connect → Upload.
4. Wait for processing (usually 10 to 30 minutes), then attach the build to the version in App Store Connect and Submit for Review.

Command-line route: `xcodebuild archive -project Strawberry.xcodeproj -scheme Strawberry -configuration Release -archivePath build/Strawberry.xcarchive`, then `xcodebuild -exportArchive` with an `ExportOptions.plist` whose `method` is `app-store-connect`, then `xcrun altool --upload-app -t macos`. (A `make appstore` target and a fastlane `Fastfile` can wrap this; Sizer's are a good model.)

To push only the listing text from this folder, run fastlane `deliver` with `metadata_path: docs/app-store/metadata`, `screenshots_path: docs/app-store/screenshots` and `skip_binary_upload: true`.

## Things to know before you submit

- **The name "Strawberry" is almost certainly taken** on the App Store, and names are unique. If App Store Connect refuses it, use a longer one (for example "Strawberry: Backup and Card Import") and put the same string in `metadata/en-US/name.txt`. The bundle name inside the app can stay "Strawberry".
- **The destructive modes need to be clear to the reviewer.** Mirror and Move delete files. The description says so; keep the in-app wording clear that the source is never touched in Mirror and that Move deletes only after a successful copy.
- **Test the sandboxed build before review.** Install the processed build from TestFlight and confirm that a scheduled rule, a manual run, Organize Media, and an Auto Media Sync import from a real card all work, including after a relaunch and after the card is unplugged and reinserted. That is also what the reviewer will do.
- **Review notes describe the intended design** (user-picked folders with bookmarks, `/usr/bin/rsync`). Update them if the implementation differs.
- **Screenshots are not generated yet.** Capture them from the real app at 2880×1800 (or another size App Store Connect accepts for macOS) and put them in `screenshots/en-US/`, named so file order is display order.
