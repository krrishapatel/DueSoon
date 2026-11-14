# DueSoon

Every deadline, zero typing. Students paste one calendar-feed link from Canvas, Blackboard, Moodle or Brightspace; DueSoon pulls in every assignment, reminds them before it's due, and puts the next deadline on the home and lock screen.

No school login: it uses the LMS's public calendar feed (.ics), so it works at any school without admin approval.

## Run it
```bash
open DueSoon.xcodeproj        # then pick an iPhone simulator and press Run
```
Command line (Xcode isn't the active developer dir on this Mac):
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project DueSoon.xcodeproj -scheme DueSoon -destination 'platform=iOS Simulator,name=iPhone 16 Pro' -derivedDataPath build build
```
After editing `project.yml`, regenerate with `xcodegen generate`.

Launch arguments (Product → Scheme → Edit Scheme → Arguments; already listed, unchecked):
- `-demo`: load a realistic sample semester
- `-pro`: unlock Pro without purchasing
- `-tab upnext|courses|grades|settings`: open on a tab (for screenshots)

## Test purchases (no developer account needed)
`DueSoon.storekit` is attached to the Run scheme. Run from Xcode, then buy in the paywall; manage test transactions in Debug → StoreKit → Manage Transactions. (Purchases don't work when launched with `simctl`, only via Xcode Run.)

## Free vs Pro
| Free | Pro ($1.99/mo or $14.99/yr with a 1-week trial) |
|---|---|
| 1 feed, any LMS | Unlimited feeds |
| 1 reminder per assignment | Stacked reminders |
| Small + lock-screen widgets | Medium & large widgets |
| | Final-grade calculator |

The lock-screen widget is free on purpose: it's what classmates see and ask about.

## Layout
- `Shared/`: models, ICS parser, feed fetcher, App Group storage, theme (used by the app and the widget)
- `DueSoon/Services`: store, reminders (60-notification cap), StoreKit 2, demo data
- `DueSoon/Views`: onboarding, Up Next, Courses, grade calculator, Settings, paywall
- `DueSoonWidget/`: WidgetKit (small/medium/large + 3 lock-screen styles); refreshes feeds itself when stale
- `Tests/sample-canvas.ics`: sample feed covering UTC, all-day, TZID and folded lines

## To ship
1. Apple Developer Program ($99/yr), then set your Team in Signing for both targets.
2. Register the App Group `group.com.duesoon.shared` (or rename it in `SharedStorage.swift` and both entitlements files).
3. Create the subscription group and `duesoon.pro.monthly` / `duesoon.pro.yearly` products in App Store Connect.
4. Pick a final name (can't contain "Canvas"; that's Instructure's trademark), plus a privacy policy URL.

## v2 ideas
Grade/announcement alerts via an optional Canvas access token (checked on-device), Live Activity countdown, study-block scheduling into Apple Calendar, share-a-deadline links for group projects.
