# DueSoon

**Every class deadline from one link.**

Students paste one calendar-feed link from Canvas, Blackboard, Moodle or Brightspace; DueSoon pulls in every assignment, reminds them before it's due, and puts the next deadline on the home and lock screen.

No school login: it uses the LMS's public calendar feed (.ics), so it works at any school without admin approval.

<p>
  <img src="screenshots/upnext.png" width="31%" alt="Up Next: the next deadline with a countdown">
  <img src="screenshots/courses.png" width="31%" alt="Courses with their next due dates">
  <img src="screenshots/grades.png" width="31%" alt="Final grade calculator">
</p>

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
- `-pro`: unlock Pro without purchasing (when tiers are on)
- `-tab upnext|courses|grades|settings`: open on a tab (for screenshots)

## Test purchases (no developer account needed)
`DueSoon.storekit` is attached to the Run scheme. Run from Xcode, set `Pricing.everythingFree` to `false`, then buy in the paywall; manage test transactions in Debug → StoreKit → Manage Transactions. (Purchases don't work when launched with `simctl`, only via Xcode Run.)

## Pricing
Every feature is free: unlimited feeds, stacked reminders, all widget sizes and the final-grade calculator.

The StoreKit subscription code is in place. Set `Pricing.everythingFree` to `false` in `Shared/Models.swift` to turn on the free and Pro tiers.

## Layout
- `Shared/`: models, ICS parser, feed fetcher, App Group storage, theme (used by the app and the widget)
- `DueSoon/Services`: store, reminders (60-notification cap), StoreKit 2, demo data
- `DueSoon/Views`: onboarding, Up Next, Courses, grade calculator, Settings, paywall
- `DueSoonWidget/`: WidgetKit (small/medium/large + 3 lock-screen styles); refreshes feeds itself when stale
- `Tests/sample-canvas.ics`: sample feed covering UTC, all-day, TZID and folded lines

## To ship
1. Apple Developer Program ($99/yr), then set your Team in Signing for both targets.
2. Register the App Group `group.com.duesoon.shared` (or rename it in `SharedStorage.swift` and both entitlements files).
3. Pick a final name (can't contain "Canvas"; that's Instructure's trademark), plus a privacy policy URL.

## v2 ideas
Grade/announcement alerts via an optional Canvas access token (checked on-device), Live Activity countdown, study-block scheduling into Apple Calendar, share-a-deadline links for group projects.
