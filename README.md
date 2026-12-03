# Tessera

A fully offline vault for **notes, payment cards, passwords and two-factor codes**, with a native
macOS app (SwiftUI, Liquid Glass) and an Android app (Jetpack Compose) that share the same look.
Nothing ever touches a network.

## What's inside

| | macOS (`Sources/Tessera`) | Android (`android/`) |
|---|---|---|
| UI | SwiftUI, Liquid Glass, macOS 26+ | Jetpack Compose, Android 8+ |
| Storage | AES-GCM, key in the login Keychain | AES-GCM, key in the Android Keystore |
| Notes | Typewriter editor with per-letter strike animation | Same, Courier Prime font |
| Codes | RFC 6238 TOTP, otpauth:// links | Same |
| Extras | Auto-type (⌥⌘\\) into any app; quick-save a login from the page (⌥⌘S) | Tap a contactless card to fill its number; Google Wallet hand-off |
| Network | none | no `INTERNET` permission at all |

### Sync: Mac → phone with QR codes only

The Mac shows the whole vault as a looping sequence of QR codes (`Sync to phone`); the phone scans
them (`Sync from Mac`) and you type an 8-character one-time code shown on the Mac. The payload is
DEFLATE-compressed and sealed with AES-256-GCM using a key derived from that code
(PBKDF2-HMAC-SHA256, 200 000 rounds); the code is never inside a QR. Format details are in
`Sources/Tessera/Sync.swift`.

## Build

**macOS** (Command Line Tools are enough):

```bash
./bundle.sh                     # builds build/Tessera.app (ad-hoc signed)
.build/release/Tessera --selftest
```

**Android** (JDK 17 + Android SDK 36):

```bash
cd android
./gradlew assembleDebug         # app/build/outputs/apk/debug/app-debug.apk
./gradlew testDebugUnitTest     # includes decoding a QR the Mac app produced
```

**Icons** (Mac `.icns` and Android launcher icons) are rendered from code:

```bash
swift Scripts/make-icon.swift && iconutil -c icns Resources/AppIcon.iconset -o Resources/AppIcon.icns
```
