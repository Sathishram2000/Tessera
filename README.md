<p align="center">
  <img src="Resources/AppIcon.png" width="140" alt="Tessera icon">
</p>

<h1 align="center">Tessera</h1>

<p align="center">
  <b>Your notes, cards, passwords and 2FA codes, locked on your own devices and never online.</b><br>
  A free, open-source vault for Mac, Android and Windows. On the Mac it's called <b>Tessara</b>, and it also remembers everything you copy.
</p>

<p align="center">
  <a href="https://github.com/Sathishram2000/Tessera/releases/latest"><img src="https://img.shields.io/github/v/release/Sathishram2000/Tessera?color=1F5BFF&label=release" alt="Latest release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-D4F53C" alt="MIT License"></a>
  <img src="https://img.shields.io/badge/platforms-macOS%20%7C%20Android%20%7C%20Windows-111111" alt="macOS, Android, Windows">
  <img src="https://img.shields.io/badge/internet-never-111111" alt="Never uses the internet">
</p>

<p align="center">
  <a href="https://github.com/Sathishram2000/Tessera/releases/latest/download/Tessera-2.2-mac.dmg"><b>⬇ Mac</b></a> &nbsp;·&nbsp;
  <a href="https://github.com/Sathishram2000/Tessera/releases/latest/download/Tessera-2.3-android.apk"><b>⬇ Android</b></a> &nbsp;·&nbsp;
  <a href="https://github.com/Sathishram2000/Tessera/releases/latest/download/Tessera-2.3-windows.msi"><b>⬇ Windows</b></a>
</p>

<p align="center">
  <img src="docs/demo/mac.gif" width="900" alt="Moving through Home, Notes, Wallet, Keys, Codes and Clipboard in the Mac app">
</p>

<p align="center">
  <a href="#live-preview">Preview</a> ·
  <a href="#features">Features</a> ·
  <a href="#install">Install</a> ·
  <a href="#use-it">Use it</a> ·
  <a href="#sync-between-mac-and-phone">Sync</a> ·
  <a href="#privacy-and-security">Privacy</a> ·
  <a href="#build-it-yourself">Build</a> ·
  <a href="#contributing">Contributing</a> ·
  <a href="#license">License</a>
</p>

---

## Why Tessera?

- **No internet, ever.** No account, no cloud, no tracking. The Android app doesn't even have permission to use the network.
- **Locked with your fingerprint.** Touch ID, Windows Hello or Android fingerprint, with your password or PIN as the fallback.
- **Encrypted on disk** with AES-256-GCM. The key is protected by the Mac Keychain, the Android Keystore or Windows.
- **Two-way sync with QR codes.** Your Mac and phone swap only what's new, by camera. No Wi-Fi, Bluetooth or cable.

## Live preview

<table>
  <tr>
    <td align="center" width="34%"><img src="docs/demo/android.gif" width="280" alt="Opening a note, a card, a password and the 2FA codes in the Android app"></td>
    <td>
      <b>Watch the full-quality clips</b><br><br>
      🎬 <a href="docs/demo/mac.mp4">Mac app, 15 seconds</a><br>
      🎬 <a href="docs/demo/android.mp4">Android app, 35 seconds</a><br><br>
      Both are recordings of the real apps with made-up sample data.
    </td>
  </tr>
</table>

### On the Mac

<table>
  <tr>
    <td><img src="docs/screenshots/notes.png" alt="Notes with a built-in calculator"></td>
    <td><img src="docs/screenshots/cards.png" alt="Wallet: cards stacked like a real wallet"></td>
  </tr>
  <tr>
    <td align="center"><b>Notes</b>: sums answer themselves after <code>=</code></td>
    <td align="center"><b>Wallet</b>: click a card to flip it</td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/passwords.png" alt="Keys: password strength chart, with weak and reused passwords marked"></td>
    <td><img src="docs/screenshots/codes.png" alt="Codes: live 2FA codes with a countdown"></td>
  </tr>
  <tr>
    <td align="center"><b>Keys</b>: weak and reused passwords stand out</td>
    <td align="center"><b>Codes</b>: live 2FA codes</td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/clip-window.png" alt="Clipboard window with pinned clips, source apps and history"></td>
    <td><img src="docs/screenshots/clips.png" alt="Clipboard section: history on the left, the open clip on the right"></td>
  </tr>
  <tr>
    <td align="center"><b>⇧⌘V</b>: paste anything you copied, in any app</td>
    <td align="center"><b>Clipboard</b>: the full history</td>
  </tr>
</table>

### On Android

<p align="center">
  <img src="docs/screenshots/android.png" width="900" alt="Android app: Home, Wallet, Keys, Codes and Sync with Mac">
</p>

---

## Features

| | |
|---|---|
| 📝 **Notes** | Type `12*3+4=` and the answer appears after the `=`. |
| 💳 **Wallet** | Your cards in a stack. Flip one for the security code. On Android, tap a contactless card on the back of the phone to fill in its number and expiry. |
| 🔑 **Keys** | Passwords, with weak and reused ones marked and an estimate of how long each would take to crack. Generates strong ones. |
| 🔢 **Codes** | Two-factor (TOTP) codes with a live countdown. On Android, scan the QR code a website shows; anywhere, paste an `otpauth://` link or a setup key. |
| 🏠 **Home** | Live codes, what needs fixing and your latest items on one page, plus search across everything. |
| 🔄 **Sync** | Mac to phone or phone to Mac over QR codes. Only new and newer items move. |
| 📋 **Clipboard** (Mac) | Remembers what you copy. Search it, pin clips and paste from any app with ⇧⌘V. |
| ⌨️ **Fill and save logins** (Mac) | ⌥⌘\ types a login into any app or site. ⌥⌘S saves one from the page you're on. |

**What each app has**

| | Mac | Android | Windows |
|---|:---:|:---:|:---:|
| Notes, Wallet, Keys, Codes | ✅ | ✅ | ✅ |
| Fingerprint / face lock | ✅ | ✅ | ✅ |
| Send to another device | ✅ | ✅ | ✅ (to a phone) |
| Receive from another device | ✅ | ✅ | not yet |
| Clipboard history, fill and save logins | ✅ | no | no |
| Read a contactless card | no | ✅ | no |
| New design shown above | ✅ | ✅ | not yet, it has the earlier comic-book look |

---

## Install

Everything is on the **[latest release](https://github.com/Sathishram2000/Tessera/releases/latest)** page. The apps aren't registered with Apple, Microsoft or
Google Play yet, so each system shows a warning the first time.

### 🍎 Mac (macOS 14 or newer, Apple Silicon and Intel)

1. Download **[Tessera-2.2-mac.dmg](https://github.com/Sathishram2000/Tessera/releases/latest/download/Tessera-2.2-mac.dmg)** and open it.
2. Drag **Tessara** onto **Applications**, then open it.
3. macOS says the app was **Not Opened**. Click **Done** (not *Move to Trash*), go to **System Settings → Privacy & Security**, scroll down
   and click **Open Anyway**. You only do this once.
4. Unlock with **Touch ID** or your Mac password. If macOS asks about the Keychain, choose **Always Allow**.
5. For ⌥⌘\, ⌥⌘S and pasting with ⇧⌘V, allow Tessara in **System Settings → Privacy & Security → Accessibility** when asked.

**Coming from 1.0?** The Mac app was called Tessera then. Your vault is picked up automatically; quit the old app and move it to the Trash.

### 🤖 Android (Android 8 or newer)

1. On your phone, download **[Tessera-2.3-android.apk](https://github.com/Sathishram2000/Tessera/releases/latest/download/Tessera-2.3-android.apk)** and open it.
2. If Android asks, allow your browser or Files app to **install unknown apps**, then tap **Install**. Play Protect may warn about an unknown developer.
3. Open Tessera and unlock with your fingerprint, PIN, pattern or password.

### 🪟 Windows (Windows 10 or 11)

1. Download **[Tessera-2.3-windows.msi](https://github.com/Sathishram2000/Tessera/releases/latest/download/Tessera-2.3-windows.msi)** and open it.
2. If you see **Windows protected your PC**, click **More info → Run anyway**.
3. Open Tessera from the Start menu and unlock with **Windows Hello** or your Windows password.

---

## Use it

**Add something:** press **+**, or **⌘N** / **Ctrl N** on a computer. **Switch sections** with **⌘ 1–6** / **Ctrl 1–5**.

### Mac shortcuts

| Press | What happens |
|---|---|
| **⇧⌘V** | Opens your clipboard history over any app |
| ↩ | Pastes the selected clip (⌘↩ only copies it) |
| ⌘1–9 | Pastes that clip straight away |
| ⌘P · ⌘⌫ · ⇥ | Pin · delete · show pinned only |
| **⌥⌘\\** | Click a site's email field first, then pick a login: Tessara types it without using the clipboard |
| **⌥⌘S** | On a login or sign-up page, saves the login, or makes a strong password and types it in |
| ⌘F · ⌘, | Search · Settings |

In **Settings** you choose how many clips to remember (5 to 2000), the clipboard shortcut and whether Tessara opens at login.
Closing the window keeps it in the menu bar so the shortcuts keep working.

## Sync between Mac and phone

The **sender** shows looping QR codes and an 8-character code. The **receiver** scans them and asks for the code. Use version 2.2 or newer on both.

| | Mac → phone | Phone → Mac |
|---|---|---|
| **1. Sender** | Mac: click **Sync**, stay on *Send to phone* | Phone: tap the **QR** button on Home, then *Send to Mac* |
| **2. Receiver** | Phone: tap the **QR** button on Home and point the camera at the Mac | Mac: click **Sync**, then *Get from phone*, and hold the phone up to the Mac's camera |
| **3. Receiver** | Type the code | Type the code |

- **Only new data moves.** The receiver adds what it doesn't have, and replaces an item only if the sender's copy was changed later.
- **Nothing is deleted.** An item you deleted on one device comes back if the other still has it, so delete it on both.
- **Keep the screen private.** The QR codes are encrypted, but the code to open them is on the same screen. Don't let anyone film it.

---

## Privacy and security

| | Mac | Android | Windows |
|---|---|---|---|
| Where data lives | `~/Library/Application Support/Tessera/` | The app's private storage, left out of backups | `%APPDATA%\Tessera\` |
| Encryption key | Login Keychain | Android Keystore | Windows DPAPI, tied to your Windows account |
| Unlock | Touch ID, or Mac password | Fingerprint, or PIN / pattern / password | Windows Hello, or Windows password |
| Locks again | After 1 minute away, or when the screen sleeps | After 1 minute away | After 1 minute away |
| Internet | Not used | No permission for it | Not used |
| Copied secrets | Cleared after 30 seconds | Cleared after 30 seconds, hidden from previews | Cleared after 30 seconds |

- **Sync** data is compressed, then encrypted with AES-256-GCM. The key comes from the 8-character code (PBKDF2-HMAC-SHA256, 200,000 rounds).
- **Clipboard history** is encrypted on disk, but ⇧⌘V opens it **without** Touch ID so it stays quick. Passwords copied from password managers or
  from Tessara are never kept.
- **There is no recovery.** Nobody can reset your vault for you. Sync to a second device so you have another copy.
- **Not audited.** Tessera is a personal project and no outside security expert has reviewed it. The code is here for you to check.

---

## Build it yourself

**Mac**: needs only the Xcode Command Line Tools.

```bash
./Scripts/make-signing-identity.sh   # optional, once: rebuilds then stop asking for the Keychain
./bundle.sh                          # makes build/Tessara.app
build/Tessara.app/Contents/MacOS/Tessera --selftest                       # runs the checks
build/Tessara.app/Contents/MacOS/Tessera --screenshots docs/screenshots   # sample data only, never your vault
```

**Android**: needs JDK 17 and Android SDK 36.

```bash
cd android
./gradlew testDebugUnitTest assembleRelease   # makes app/build/outputs/apk/release/app-release.apk
```

**Windows**: needs JDK 17. The installer has to be built on Windows; GitHub Actions does that for every version tag.

```bash
cd windows
./gradlew run          # try it, also on a Mac or Linux (without Windows Hello)
./gradlew packageMsi   # on Windows: makes build/compose/binaries/main/msi/
```

<details>
<summary><b>Project layout</b></summary>

```
Sources/Tessera/     Mac app (SwiftUI)
  App.swift  AppDelegate.swift              start-up, main window, menu bar, shortcuts
  Design.swift  Icons.swift                 colours, type, buttons, fields, line icons
  Motion.swift  Loops.swift                 entrances, page slides, endless loops
  Overlays.swift  Chart.swift               sheets, delete dialog, line chart
  Home.swift  Pages.swift  Rows.swift       Home, sections, forms, list rows
  Clip.swift  ClipStore.swift  ClipPanel.swift   clipboard history and the ⇧⌘V window
  Vault.swift                               data, encryption, TOTP, self-test
  Sync.swift                                QR sync, both ways
  AppLock.swift                             Touch ID lock
  AutoType.swift  QuickSave.swift           ⌥⌘\ fill, ⌥⌘S save
  SettingsView.swift  System.swift  Calc.swift  Screenshots.swift
android/             Android app (Jetpack Compose)
windows/             Windows app (Compose Desktop)
shared/              Kotlin used by both: models, TOTP, password strength, sync, calculator
Resources/           icon and font
Scripts/             icon renderer, signing setup
docs/                screenshots and demo clips
```

</details>

---

## Contributing

Bug reports, ideas and pull requests are welcome.

1. For anything bigger than a small fix, [open an issue](https://github.com/Sathishram2000/Tessera/issues) first so we can agree on it.
2. Fork the repository and make your change on a branch.
3. Run the checks: `--selftest` for the Mac app, `./gradlew testDebugUnitTest` for Android.
4. Open a pull request that says what changed, with a screenshot if it's visible.

**Good places to start:** receiving sync on Windows, bringing the new design to Windows, an iPhone app.

**Two rules:** Tessera never uses the internet, and a change to the vault or sync format has to work on every platform.

Please never put real passwords, cards or codes in an issue or a screenshot. Every picture here uses made-up data.

## License

**[MIT](LICENSE)**, for both the code and the interface. You can use, change, share and sell it, as long as you keep the copyright notice.

The Urbanist font and the libraries inside the Android and Windows apps keep their own licences, listed in [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
