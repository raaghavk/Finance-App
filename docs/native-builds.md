# Native builds (Capacitor)

Zenith is the same static web app on Vercel / PWA and inside a native WebView. This repo wraps that UI with **Capacitor iOS + Android**. The iOS target in this slice is an **unsigned Simulator build** that runs in Xcode’s iPhone Simulator.

**Do not submit to the App Store yet.** TestFlight is the next iOS step once a team has an Apple Developer account. Play internal testing is the Android target later.

The live iPhone web path is still **Safari → Add to Home Screen** on HTTPS (see the README). Capacitor is the native shell.

## What this wrap includes

- `capacitor.config.json` — `appId` `app.zenith.finance`, `appName` Zenith, `webDir` `www`
- `@capacitor/splash-screen` — cool blue `#2563EB` splash, auto-hide
- `@capacitor/status-bar` — overlays the WebView (`overlaysWebView: true`) so CSS `env(safe-area-inset-*)` plus JS fallbacks own the notch / Dynamic Island / home indicator
- `@capacitor/keyboard` — resizes the WebView body when the software keyboard is up
- `lib/capacitor-bridge.js` — hide splash, force native chrome (never the fake iPhone bezel)
- `resources/icon.png` (1024) and `resources/splash.png` (2732) — white Z on `#2563EB`
- Generated `ios/` and `android/` projects

Vercel is unchanged: `vercel.json` still rewrites `/api/*` and serves static HTML. Do not point Capacitor `webDir` at `api/`.

The ledger stays in `localStorage` (`zenith_v1_store`) inside WKWebView and persists across Simulator relaunches. Notion stays off unless `?notion=1`.

Xcode 27 / iOS 26+ **crashes** a classic `AppDelegate`-only Capacitor app (`UIApplicationEvaluateRuntimeIssueForNoSceneLifecycleAdoption`). `SceneDelegate.swift` plus `UIApplicationSceneManifest` in Info.plist adopt the scene lifecycle. First paint can take ~10s because React and Babel still load from unpkg (same as the web app).

## One-time machine setup

```bash
npm install
npm run cap:ios
cd ios/App && pod install && cd ../..
```

`cap:ios` copies the web app into `www/` then into `ios/App/App/public/`. Re-run it whenever `index.html`, `app.jsx`, `components/`, or `lib/` change.

Open **Xcode** once to accept the license. CocoaPods: Homebrew `brew install cocoapods` (or `gem install cocoapods`). iOS deployment target is **15.0** so Xcode 27 can build for the Simulator (its SDK range is 15.0–27.2).

## Run on the iOS Simulator (no Apple Developer account)

Unsigned Simulator builds do not need a team ID. From the repo root:

```bash
npm run ios:sim
```

That script:

1. Prepares `www/` and `npx cap sync ios`
2. `pod install`
3. `xcodebuild` for the booted (or first available) iPhone Simulator with `CODE_SIGNING_ALLOWED=NO`
4. `simctl install` + `simctl launch` of `app.zenith.finance`

Or by hand:

```bash
npm run cap:ios
cd ios/App && pod install && cd ../..
xcodebuild \
  -workspace ios/App/App.xcworkspace \
  -scheme App \
  -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  -derivedDataPath ios/DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Open `ios/App/App.xcworkspace` (the **workspace**, not the `.xcodeproj`) if you prefer Run in Xcode. Pick an iPhone Simulator. Do not pick a physical device until a team ID is set.

First launch still loads React / Babel from unpkg (same as the web app), so the Simulator needs network. After that, Home / Activity / Plan / You use the on-device ledger.

## Signing / bundle ID (drop in a team later)

| Setting | Value | Where |
| --- | --- | --- |
| Bundle ID | `app.zenith.finance` | `PRODUCT_BUNDLE_IDENTIFIER` in `ios/App/App.xcodeproj/project.pbxproj`, `appId` in `capacitor.config.json` |
| Display name | Zenith | `CFBundleDisplayName` in `ios/App/App/Info.plist` |
| Team | **empty** | `DEVELOPMENT_TEAM = ""` in the App target Debug/Release configs |
| Style | Automatic | `CODE_SIGN_STYLE = Automatic` |
| Simulator | ad-hoc / unsigned | `CODE_SIGN_IDENTITY[sdk=iphonesimulator*] = "-"` and `CODE_SIGNING_REQUIRED[sdk=iphonesimulator*] = NO` |

`DEVELOPMENT_TEAM` is left blank on purpose. No Apple Developer account is required for Simulator.

To run on a plugged-in iPhone or to Archive for TestFlight:

1. Apple Developer → Membership → copy the **Team ID** (10 characters).
2. Xcode → `App` target → Signing & Capabilities → Team → your team.  
   Or set `DEVELOPMENT_TEAM = YOURTEAMID;` in both App target build configurations in `project.pbxproj`.
3. If `app.zenith.finance` is taken on that team, change the bundle ID in **both** `project.pbxproj` and `capacitor.config.json`, then `npx cap sync ios`.
4. Keep Automatic signing. Do not check in `.mobileprovision`, `.p12`, or a filled-in team ID unless the team wants that in git.

## TestFlight (later — not this PR)

When you have a paid Apple Developer account and want internal iOS testers:

1. Set `DEVELOPMENT_TEAM` as above.
2. Xcode → Product → Archive (Any iOS Device, not Simulator).
3. Organizer → Distribute App → **App Store Connect** → **TestFlight Internal Only** (or “Upload”).
4. In App Store Connect: create the app record if needed, wait for processing, add internal testers.
5. **Stop there.** Do not submit for App Store review.

Public-store leftovers (not done here):

- Unique public name — `store/app-store-listing.json` warns that **Zenith** / **Zenit** collide with live Finance apps
- Privacy nutrition labels, screenshots, review notes
- Push / IAP / associated domains if those ship later

`ITSAppUsesNonExemptEncryption` is already `false` in Info.plist so App Store Connect export-compliance is pre-answered for a local ledger app.

## Icons and splash

Source art lives in `resources/`:

| File | Size | Use |
| --- | --- | --- |
| `resources/icon.png` | 1024×1024 | App icon (iOS / Android / adaptive foreground) |
| `resources/splash.png` | 2732×2732 | Launch splash, `#2563EB` + Z |

Regenerate platform copies after changing those files:

```bash
npx capacitor-assets generate
npm run cap:sync
```

PWA icons in `icons/` (180 / 192 / 512) stay the web/Add to Home Screen set.

## Safe areas and keyboard

Native mode is the default (`html[data-zenith-chrome="native"]`):

- `viewport-fit=cover`
- `--zenith-inset-top` / `--zenith-inset-bottom` = `max(env(safe-area-inset-*), JS fallback)`
- Tab bar, FAB, Add, and sheets use `--zenith-inset-bottom` so the home indicator is clear even if WKWebView reports `env()` as 0
- Status bar overlays the WebView; iOS `contentInset` is `never` so WKWebView does not double-pad
- Focused inputs scroll into view; `visualViewport` drives `--zenith-keyboard`

The fake iPhone frame never shows in Capacitor.

## Voice (on-device TinyASR)

The Simulator app transcribes expense dictation **on the device** with [Telegram TinyASR](https://huggingface.co/TelegramMessenger/TinyASR) (Apache 2.0, WASM). Audio is not sent to a server. Sarvam remains an optional fallback if WASM cannot run.

- `NSMicrophoneUsageDescription` is set in `ios/App/App/Info.plist`
- WASM runtime is vendored (`vendor/tinyasr/tinyasr.wasm`, ~0.9 MB)
- Language packs (~32 MB gzipped Hindi `hi-mr-ur.tzf.gz` and English `en-ru-uk.tzf.gz`) download from Hugging Face on first mic/clip use and cache in Cache Storage
- iOS Simulator often has no usable mic: Voice shows **Simulator test clips** (English / Hindi / Hinglish 16 kHz WAV) plus a type-in parser
- Capacitor serves `.wav` as a non-HTTP media response (`fetch` status 0). `prepare-www` also copies clips as `.bin` and embeds base64 so WKWebView can inject them
- Language packs can be placed in `vendor/tinyasr/models/` (gitignored) so the Simulator build does not download ~32 MB on first use
- TinyASR needs WKWebView WASM SIMD (iOS **16.4+**). This project’s Simulator SDK is far newer; iOS 15 devices fall back to type-in / Sarvam

## Android (scaffold only)

`android/` is the Capacitor Android project from the earlier scaffold. This slice does not claim an emulator run. `npx cap open android` is the later path.

## What not to do yet

- Do not submit to the **App Store**
- Do not submit to **Play production**
- Do not change the live Vercel/PWA path as part of native work
- Do not enable Notion in the native shell by default — local-first still applies
