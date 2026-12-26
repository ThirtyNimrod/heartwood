# Heartwood (`v0.1.0`)

A private, offline Android app that helps you stop smoking by showing your recovery as a single living tree. Each smoke-free day helps it grow, each craving you get through makes it bloom, and a slip brings weather, never destruction.

- **Offline & Encrypted.** All history stays on your phone in an AES-256 SQLCipher database with the key stored in Android Keystore. No accounts, no ads, no analytics.
- **No AI.** A deterministic pure-Dart engine, anchored to published cessation evidence, replays your log into the living tree.
- **Smoking only, no outs.** Cigarettes, bidis, vapes, hookah, joints, and a single drag all count as a slip. Nicotine gum or patches used for a craving do not.
- **Never shame.** Every slip comes with practical support and never erases the heartwood you have grown.

## Features

- **2.5D Hybrid Botanical Tree:** 4 species (`Neem`, `Bamboo`, `Banyan`, `Bonsai`), 3-order subterranean root networks, healed scars, craving blossoms, real-time sky phases (`dawn`, `day`, `dusk`, `night`), and 60 fps physics.
- **Calm, Numberless Home Screen:** Tap to log a smoke-free day, press and hold to breathe through a craving, pull down to log a slip, and swipe up to inspect **Your roots** (heartwood ring, 5 recovery clocks, interactive calendar, milestones, and L12 life-years estimate).
- **Optional City Air (Zero Location Permission):** Built-in city list with seasonal PM2.5 fallbacks, optional Open-Meteo Copernicus CAMS fetch (`0.1°` city coordinates only), manual presets, and indoor purifier / N95 mitigations.
- **Evening Check-In Notification:** Daily reminder with a one-tap **Smoke-free today** action (never asks about slips).
- **Encrypted Backups:** Export and restore passphrase-locked `.heartwood` archives (`state.json` + `logs.csv`, PBKDF2-HMAC-SHA256 + AES-256-GCM).
- **Android Home-Screen Widgets:** 2×2 and 4×2 widgets with zero numbers and one-tap clean-day logging.

## Repository

| Path | Description |
|---|---|
| [`app/`](app/) | Flutter Android application (`v0.1.0+1`) |
| [`packages/heartwood_engine/`](packages/heartwood_engine/) | Pure-Dart deterministic recovery engine |

## Build & Test

### 1. Run Engine & App Tests
```bash
cd packages/heartwood_engine
dart pub get
dart analyze
dart test

cd ../../app
flutter pub get
flutter analyze
flutter test
```

### 2. Build Release APK
```bash
cd app
flutter build apk --release --split-per-abi
# or universal APK:
flutter build apk --release
```
