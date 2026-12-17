<p align="center">
  <img src="Resources/AppIcon.png" width="160" alt="Tessera icon">
</p>

<h1 align="center">Tessera</h1>

<p align="center">
  <b>Your notes, cards, passwords and 2FA codes — locked on your own devices, never online.</b><br>
  Apps for Mac, Windows and Android, all with the same bold comic-book look.
</p>

<p align="center">
  <a href="../../releases/latest"><b>⬇ Mac (.dmg)</b></a> &nbsp;·&nbsp;
  <a href="../../releases/latest"><b>⬇ Windows (.msi)</b></a> &nbsp;·&nbsp;
  <a href="../../releases/latest"><b>⬇ Android (.apk)</b></a> &nbsp;·&nbsp;
  iPhone — coming later
</p>

<p align="center">
  <img src="docs/screenshots/home.png" width="900" alt="Tessera Home: live 2FA codes, passwords to fix, vault health, latest note and wallet on one page">
</p>

---

## Why Tessera?

- **No internet, ever.** The Android app doesn't even have permission to use the network. Nothing is uploaded, no account, no cloud.
- **Locked with your fingerprint.** Touch ID on the Mac, Windows Hello on Windows, fingerprint on Android — with your password / PIN as the fallback.
- **Encrypted on disk.** AES-256-GCM. The key is protected by the Mac Keychain, Windows (DPAPI) or the Android Keystore.
- **Computer → phone sync with QR codes only.** No Wi-Fi, no Bluetooth, no cable.

## What's inside

<table>
  <tr>
    <td><img src="docs/screenshots/notes.png" alt="Notes: typewriter paper with a built-in calculator"></td>
    <td><img src="docs/screenshots/cards.png" alt="Wallet: cards stacked like a real wallet"></td>
  </tr>
  <tr>
    <td align="center"><b>Notes</b> — sums answer themselves after <code>=</code></td>
    <td align="center"><b>Wallet</b> — click a card to flip it</td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/passwords.png" alt="Keys: passwords as luggage tags stamped SAFE or WEAK"></td>
    <td><img src="docs/screenshots/codes.png" alt="Codes: 2FA codes as ticket stubs with a countdown"></td>
  </tr>
  <tr>
    <td align="center"><b>Keys</b> — stamped SAFE, WEAK or REUSED</td>
    <td align="center"><b>Codes</b> — live 2FA ticket stubs</td>
  </tr>
</table>

<sub>Screenshots from the Mac app, with made-up sample data.</sub>

| | |
|---|---|
| 📝 **Notes** | A sheet of typing paper with a typewriter font. Type `12*3+4=` and the answer appears after the `=`. |
| 💳 **Wallet** | Your cards as a real wallet stack. Click a card to flip it for the security code. On Android, tap a contactless card on the back of the phone to fill in its number and expiry. |
| 🔑 **Keys** | Passwords as luggage tags, stamped **SAFE**, **WEAK** or **REUSED**. Generate strong passwords, see how long each would take to crack. |
| 🔢 **Codes** | Two-factor (TOTP) codes as ticket stubs with a live countdown. Add them from an `otpauth://` setup link or a setup key. |
| 🏠 **Home** | One page with everything at a glance: live codes, what needs fixing, your latest note, vault health — plus search across everything. |

### On a computer (Mac and Windows)
- One page Home, and every section as a list on the left with the open item on the right.
- **Ctrl/⌘ 1–5** switch sections, **Ctrl/⌘ N** adds.

### Mac extras
- **⌥⌘\ — fill a login anywhere.** Click a site's email field, press ⌥⌘\, pick the login: Tessera types the username and password for you. Nothing touches the clipboard.
- **⌥⌘S — save a login from the page.** On a login or sign-up page, press ⌥⌘S: Tessera reads the site and email, you type the password once (or let it generate a strong one and type it into the page).
- **⌘F** searches.

---

## Install

### 🍎 Mac (macOS 26 or newer)

1. Download **`Tessera-1.0-mac.dmg`** from the [latest release](../../releases/latest) and open it.
2. Drag **Tessera** onto **Applications**.
3. The first time only: Tessera isn't notarised by Apple yet, so macOS shows **"Tessera" Not Opened**. Click **Done** (not *Move to Trash*), then:
   - open **System Settings → Privacy & Security**, scroll down to *"Tessera" was blocked…* and click **Open Anyway**, then enter your Mac password;
   - or, in Terminal: `xattr -dr com.apple.quarantine /Applications/Tessera.app`

   After that it opens normally.
4. Unlock with **Touch ID** (or your Mac password). If macOS asks Tessera to use the Keychain, choose **Always Allow**.
5. For ⌥⌘\ and ⌥⌘S: allow Tessera in **System Settings → Privacy & Security → Accessibility** when asked.

### 🪟 Windows (Windows 10 or 11)

1. Download **`Tessera-1.0-windows.msi`** from the [latest release](../../releases/latest) and open it.
2. If Windows shows **"Windows protected your PC"**, click **More info → Run anyway** (the installer isn't code-signed yet).
3. Follow the installer; Tessera appears in the Start menu.
4. Unlock with **Windows Hello** — fingerprint, face or your Hello PIN. If Windows Hello isn't set up, Tessera asks for your **Windows password** instead.

### 🤖 Android (Android 8 or newer)

1. On your phone, download **`Tessera-1.0-android.apk`** from the [latest release](../../releases/latest).
2. Open it. If Android asks, allow your browser / Files app to **install unknown apps**, then tap **Install**.
3. Open Tessera and unlock with your **fingerprint** (or your phone's PIN, pattern or password).

> Play Protect may warn that the app is from an unknown developer — that's expected for apps installed outside the Play Store. Choose *Install anyway*.

---

## Move your vault from computer to phone

1. **Mac or Windows:** click **SYNC** in the top bar. A QR code starts looping, and an 8-character code is shown.
2. **Phone:** tap the **QR** button on Home (or *Sync from Mac*) and point the camera at the Mac screen until every part is collected.
3. **Phone:** type the 8-character code. Done — the phone now has the same notes, cards, keys and codes.

The QR codes are useless without that code: everything is compressed and encrypted with AES-256-GCM using a key
derived from it (PBKDF2-HMAC-SHA256, 200 000 rounds), and the code itself is never inside a QR.
Syncing **replaces** what's on the phone with what's on the Mac.

---

## Privacy & security, in plain words

| | Mac | Windows | Android |
|---|---|---|---|
| Where data lives | `~/Library/Application Support/Tessera/` | `%APPDATA%\Tessera\` | App's private storage, excluded from backups |
| Encryption key | Login Keychain | Wrapped with Windows DPAPI (only your Windows account can unwrap it) | Android Keystore |
| App lock | Touch ID → Mac password | Windows Hello → Windows password | Fingerprint → PIN / pattern / password |
| Relocks | after 1 min away, or when the screen sleeps | after 1 min away | after 1 min away |
| Network access | none | none | no `INTERNET` permission |
| Clipboard | secrets cleared after 30 s | secrets cleared after 30 s | cleared after 30 s, hidden from clipboard previews |

---

## Build it yourself

**Mac** — needs only the Xcode Command Line Tools:

```bash
./Scripts/make-signing-identity.sh   # optional, once: stable local signature so rebuilds don't re-ask the Keychain
./bundle.sh                          # → build/Tessera.app
.build/release/Tessera --selftest    # crypto, TOTP, sync and calculator checks
.build/release/Tessera --screenshots docs/screenshots   # README screenshots, from sample data (your vault is never read)
```

**Android** — needs JDK 17 and the Android SDK 36:

```bash
cd android
./gradlew assembleRelease            # → app/build/outputs/apk/release/app-release.apk
./gradlew testDebugUnitTest          # includes decoding a QR the Mac app produced
```

**Windows** — needs JDK 17; the installer must be built on Windows (GitHub Actions does it: *Actions → Windows installer*):

```bash
cd windows
./gradlew run                        # try the app (on a Mac/Linux too, without Windows Hello)
./gradlew packageMsi                 # on Windows → build/compose/binaries/main/msi/
```

**Icons** are drawn in code:

```bash
swift Scripts/make-icon.swift && iconutil -c icns Resources/AppIcon.iconset -o Resources/AppIcon.icns
```

### Project layout

```
Sources/Tessera/     Mac app (SwiftUI)
  Comic*.swift         design system, Home, sections, list rows
  Vault.swift          data model, encryption, TOTP, self-test
  Sync.swift           QR sync
  AppLock.swift        Touch ID lock
  AutoType.swift       ⌥⌘\ fill      QuickSave.swift  ⌥⌘S save
  Calc.swift           notes calculator
  Screenshots.swift    renders the README screenshots
android/app/src/     Android app (Jetpack Compose)
  Screens.kt Forms.kt SyncScreen.kt CardReader.kt Vault.kt MainActivity.kt
windows/src/         Windows app (Compose Desktop)
  Main.kt (UI)  Store.kt (DPAPI)  Hello.kt (Windows Hello)
shared/              Kotlin shared by Android and Windows
  core/  models, TOTP, password strength, QR sync, calculator
  ui/    comic components: panels, buttons, note slips, wallet, key tags, code tickets
Scripts/             icon renderer, signing setup
```
