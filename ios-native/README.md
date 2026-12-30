# Zenith for iOS (native)

A SwiftUI + SwiftData rewrite of Zenith. Separate from the web app and the Capacitor wrapper in `ios/`. **Do not submit this to the App Store from this slice.**

Target: **iOS 17+**, iPhone, unsigned Simulator builds. Bundle ID `app.zenith.native` so it can sit next to the Capacitor app (`app.zenith.finance`).

## Why this exists

The Capacitor shell still renders the web UI. This project is a normal iOS app: SF Symbols, Dynamic Type, system grouped backgrounds, sheets with detents, swipe actions, haptics, a Home Screen widget.

Who it’s for: Indian college students who travel. Ad-free. Local-first. Reputation over revenue.

## Open in Xcode

```bash
cd ios-native
xcodegen generate   # optional; Zenith.xcodeproj is committed
open Zenith.xcodeproj
```

Pick an **iPhone Simulator**. Signing is off (`CODE_SIGNING_ALLOWED=NO`, empty `DEVELOPMENT_TEAM`). Do not pick a physical iPhone until a Team ID is set.

## Build & test (unsigned Simulator)

```bash
cd ios-native
xcodebuild \
  -project Zenith.xcodeproj \
  -scheme Zenith \
  -destination 'platform=iOS Simulator,id=<UDID>' \
  -derivedDataPath DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  test
```

`scripts/sim.sh` builds, installs, and launches `app.zenith.native` on the booted Simulator.

## Architecture

```
Views (SwiftUI)  →  SwiftData models  →  LedgerSyncAdapter (no-op)
                      ↑
         ExpenseParser / Settlement / CurrencyMath
                      ↑
              SpeechEngine (Apple v1)
```

- **Storage** — SwiftData on device. Schema stays compatible with the existing ledger: Amount, Date, Category, Payee, Location, Account, Payment, Kind (Everyday / Travel), Notes, plus an optional `Trip`.
- **Sync** — `LedgerSyncAdapter` / `NoOpSyncAdapter`. Push is a no-op. Nothing is written to Notion or the network. Which remote ledger we sync to is still undecided.
- **Voice** — see [docs/SPEECH.md](docs/SPEECH.md). Parser is a Swift port of `lib/parse-expense.js` (21 phrases + split).
- **Trips** — name, dates, INR budget, trip currency, **manual** FX rate (cached), friends by name. Active trip is the default for new entries. Equal / unequal split → who-owes-whom. Recap image via `ShareLink`.
- **Widget** — `Left this month`, App Group `group.app.zenith.native`.

## Signing / TestFlight (later)

| Setting | Value |
|---|---|
| Bundle ID | `app.zenith.native` |
| Display name | Zenith |
| Team | empty |
| Simulator | unsigned (`CODE_SIGN_IDENTITY = "-"`, `CODE_SIGNING_ALLOWED = NO`) |
| Encryption | `ITSAppUsesNonExemptEncryption = false` |

When you have a paid Apple Developer account:

1. Xcode → Zenith target → Signing & Capabilities → Team. Or set `DEVELOPMENT_TEAM` in `project.yml` / the pbxproj and regenerate.
2. Switch `CODE_SIGN_STYLE` to Automatic and `CODE_SIGNING_ALLOWED` to YES.
3. Confirm App Groups (`group.app.zenith.native`) on both the app and the widget.
4. Product → Archive (Any iOS Device, **not** Simulator).
5. Organizer → Distribute → App Store Connect → **TestFlight Internal Only**.
6. **Stop.** Do not submit for App Store review.

If `app.zenith.native` is taken on that team, change it in `project.yml` (`PRODUCT_BUNDLE_IDENTIFIER` for `Zenith` and `ZenithWidget`) and regenerate.

## Known gaps

- TinyASR is not linked; Apple on-device speech is the v1 engine (see SPEECH.md).
- Simulator speech assets are often missing — use **Simulator samples** on the Speak sheet.
- Unequal split UI is settlement-side; logging is equal-N or parsed names. Edit shares later.
- No live FX network. Rates are a starter table + whatever you type.
- Widget App Groups may be ignored on a device until a Team ID exists; Simulator is fine.
- Capacitor `ios/` and the web app are untouched.

## Tests

Parser (21 phrases + split), settlement (equal / unequal / square), currency (THB→INR, round-trip, cache key).
