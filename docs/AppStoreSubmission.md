# App Store submission notes — Bread or Butter

Bread or Butter ships as an **iPhone app with an Apple Watch app**. Copy the
review notes verbatim; use the rest as a checklist.

## App Review notes (paste into App Store Connect → App Review Information → Notes)

> Bread or Butter is an iPhone app with an Apple Watch app. It reads your heart
> data from Apple Health (read‑only) and shows an estimated fat‑vs‑carbohydrate
> fuel mix and heart‑rate zones.
>
> New in this version (1.1): (a) optional Bluetooth heart‑rate strap support —
> the app can read a standard BLE strap (e.g. Polar H10) directly over
> CoreBluetooth (Heart Rate Service 0x180D, read‑only), giving a live reading
> with no workout required, on either the watch or the iPhone. It is strictly
> opt‑in (a toggle/button), so users without a strap are never prompted for
> Bluetooth. (b) An optional tip jar — three Consumable in‑app purchases that
> unlock nothing; they are purely a thank‑you, with no content gated behind them.
>
> Fastest way to review — the iPhone app (no workout, no strap needed):
> 1. Launch Bread or Butter on iPhone and allow the Health permission prompt.
> 2. It shows your resting and estimated max heart rate and a "Your zones" card
>    (Zones 1–5 with the butter/bread fat‑carb split per zone). If Health has a
>    recent heart‑rate sample, the gauge reflects it.
> 3. The "Leave a tip" button opens the tip jar (three consumable tips). Buying
>    one shows a thank‑you and unlocks nothing — there is no content to restore.
>
> Optional Bluetooth strap (physical device + a BLE strap required): tap
> "Connect heart‑rate strap" on iPhone (or enable it in the watch's Settings).
> With a strap like a Polar H10 nearby, the gauge updates live with no workout.
> This path can't be exercised in the Simulator (no Bluetooth radio).
>
> The Apple Watch app (live gauge without a strap — requires a workout, physical
> device only):
> 1. On the watch, start any workout in Apple's Workout app (e.g. Outdoor Walk)
>    so the watch records heart rate.
> 2. Open Bread or Butter on the watch; within a few seconds the butter/baguette
>    gauge, percentages, BPM, and zone appear and update live. Live heart rate
>    requires the watch's sensor (during a workout) or a Bluetooth strap — neither
>    is available in the Simulator.
>
> About the iPhone app: it is a real companion (heart‑rate zones, tip jar, and a
> live strap gauge) and also serves as the iOS container that lets the watch app
> reach the App Store — Xcode 26 cannot distribute a bare watch‑only build (a
> known Apple bug), so the watch app ships embedded in this iPhone app.
>
> The app is on‑device only: read‑only HealthKit access, direct Bluetooth to the
> user's own strap, no network, no account, no analytics, no data collection.
> Tips are handled entirely by Apple's in‑app purchase; we receive no personal
> data. The optional "Stimulant offset" on the watch simply subtracts a
> user‑chosen bpm value before computing the zone — a display adjustment, not
> medical functionality. All figures are labeled estimates and are not medical
> advice.

## Privacy details ("nutrition label") — suggested answers

Data collection: **No, we do not collect data from this app.** Health data is
read on‑device only, never leaves the device, and is not linked to the user or
used for tracking. (If App Store Connect makes you list Health & Fitness anyway,
mark it Not Linked to the user and Not Used for Tracking.)

- Tracking: **No.**
- Third‑party SDKs: **None.**

## HealthKit specifics

- Read‑only types (iPhone and Apple Watch): `heartRate`, `restingHeartRate`,
  `dateOfBirth`. No write access.
- Usage strings (set): `NSHealthShareUsageDescription` (why data is read) and
  `NSHealthUpdateUsageDescription`. The update string is required by App Store
  validation whenever the HealthKit entitlement is present, even though the app
  never writes — its text says so plainly.
- Entitlement: `com.apple.developer.healthkit` on both targets. No Clinical
  Health Records.
- `ITSAppUsesNonExemptEncryption = NO` is set, so no export‑compliance question.

## Pre‑submission checklist

- [x] Apple Developer Program enrollment.
- [x] Privacy policy hosted; put the URL in the listing **and** app metadata.
- [x] App Store Connect record created (iOS, bundle id `com.matsoukis.bread-and-butter`).
- [x] Build uploaded and processing in TestFlight.
- [ ] Screenshots: iPhone → `docs/screenshots/ios-1-companion-6.7.png` (1284×2778);
      Apple Watch → `docs/screenshots/1-4`.
- [ ] Category: Health & Fitness. Set age rating.
- [ ] Complete the App Privacy nutrition label (see above).
- [ ] Attach the processed build, paste the review notes above, submit for review.

## 1.1 update checklist

- [x] On‑device test: BLE strap (Polar H10) connects and the gauge tracks live —
      on both the watch and the iPhone.
- [x] Simulator test: tip jar via the bundled `.storekit` config (buy each tier,
      confirm the thank‑you state).
- [x] Create the three Consumable tip IAPs in App Store Connect (exact Product
      IDs above, underscores) with display name, description, and a review screenshot each.
- [x] Bump the build number (2) and set `MARKETING_VERSION` to 1.1.
- [x] Merge `v2` → `main` (release commit).
- [ ] Archive + upload (`./xcode-task2.sh`).  ← run this next
- [ ] Attach the build **and** the three IAPs to the 1.1 version; paste the
      updated review notes; add the 1.1 "What's New"; submit.

## In-App Purchase specifics (1.1 — tip jar)

- Three **Consumable** IAPs, iPhone only. Create in App Store Connect → your app
  → **In-App Purchases**, with these exact Product IDs (must match `TipJar.swift`):
  - `com.matsoukis.bread_and_butter.tip.small` → $0.99 (Tier — "A pat of butter")
  - `com.matsoukis.bread_and_butter.tip.medium` → $2.99 ("A warm slice")
  - `com.matsoukis.bread_and_butter.tip.large` → $4.99 ("The whole loaf")
- They unlock nothing — the app finishes the transaction and shows a thank‑you.
  No restore flow is needed (consumables aren't restorable, and nothing is gated).
- New IAPs are reviewed **with the 1.1 build** in the same submission; attach all
  three to the version. Each needs a display name, description, and a review
  screenshot (a shot of the tip‑jar sheet works).
- Paid Applications agreement + tax/banking are already active.
- Simulator testing before the IAPs exist: the repo bundles
  `Bread or Butter iOS/BreadOrButter.storekit`. Enable it via Edit Scheme → Run →
  Options → StoreKit Configuration.

## Bluetooth specifics (1.1 — heart-rate strap)

- Central role only, over the standard Heart Rate Service (`0x180D`, measurement
  characteristic `0x2A37`). Read‑only; the app never advertises or writes.
- `NSBluetoothAlwaysUsageDescription` set on both targets (via `INFOPLIST_KEY_*`).
- No CoreBluetooth background mode — foreground use only, so no extra entitlement
  or background‑mode review questions.
- Opt‑in and persisted (`UserDefaults` key `strapEnabled`), so the Bluetooth
  permission prompt only appears for users who turn a strap on.

## v2 ideas (not blockers)

- DONE in 1.1: dripping‑butter / steam animations, BLE strap support, tip jar.
- Remaining: a richer iPhone experience beyond the zones card (history, trends).
