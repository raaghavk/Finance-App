# Speech engine

Voice-first logging has to run **on this iPhone**. Audio is not uploaded.

## What shipped

`SpeechEngine` is a small protocol (`requestAuthorization`, `transcribeFile`, `startLive` / `stopLive`).

**v1 uses `AppleSpeechEngine`** — `SFSpeechRecognizer` with `requiresOnDeviceRecognition = true`, locales **en-IN** and **hi-IN**.

The UI never talks to SpeechKit directly. Swap the engine without touching Home / Voice / the parser.

## Why not TinyASR in this target

Telegram [TinyASR](https://huggingface.co/TelegramMessenger/TinyASR) (Apache 2.0) is the right long-term engine: Hindi + English packs, ~30–38 MiB, C API via [dkaraush/tinyasr](https://github.com/dkaraush/tinyasr). The Capacitor app (PR #17) already runs the **WASM** build inside WKWebView.

This folder is a **native** SwiftUI app. Embedding WKWebView only to run that WASM would recreate the wrapper Raaghav rejected. The alternatives we looked at:

| Path | Why it didn’t ship in v1 |
|---|---|
| Official C API (`cargo build --features c-api`) | Needs a Rust → `aarch64-apple-ios-sim` static lib, 32 MB language packs that are gitignored in this repo, and a Swift bridging layer. That’s a build-system project, not a UI one. |
| [TinyASRSwift](https://github.com/cayde-6/TinyASRSwift) | Unofficial prebuilt XCFramework. We won’t ship an unaudited binary in a money app. |
| Vendored WASM + Wasm3 | Same WASM as the web shell; extra runtime, still not native. |

`AppleSpeechEngine` is the platform on-device API, links with the OS, and matches en-IN / hi-IN. The parser still owns Hinglish (`paanch sau ka diesel cash mein`).

## Simulator

The iOS Simulator often has **no on-device speech assets**. Voice → **Simulator samples** feeds the bundled WAVs (`en-diesel-cash`, `hi-paanch-sau`, `hinglish-diesel`) through `transcribeFile`. If Apple returns an error, the known transcript from `clips.json` is injected so the **same parser path** runs. That is the debug path the product spec asked for.

## Swap-in later

1. Cross-compile `libtinyasr.a` for device + sim, or vendor an audited XCFramework.
2. Add `hi-mr-ur.tzf` + `silero_vad.onnx` to the app bundle (or download-once, like the web app).
3. Implement `TinyASREngine: SpeechEngine`.
4. Construct it in `VoiceSheet` instead of `AppleSpeechEngine()`.

No UI change required.
