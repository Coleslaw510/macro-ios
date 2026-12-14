# Macro

A personal food tracker for iPhone. Set daily goals for calories, protein, fat and carbs, then log food three ways: scan a barcode, describe the meal to AI (text or photo), or type the numbers in yourself. Weight and daily intake trends build up over time.

Everything is stored locally on the phone. The only network calls are the barcode lookup (Open Food Facts) and the AI request to OpenAI using your own key.

## Get the app

Every push to `main` builds an **unsigned** IPA on a free GitHub macOS runner.

1. Open the [latest release](../../releases/latest) and download `Macro.ipa`.
2. Sign it with your own Apple ID:
   - **Sideloadly** (Windows or Mac) — drag the IPA in, enter your Apple ID, start. It will set a unique bundle ID for you.
   - **AltStore / SideStore** — add the IPA as a source file and install.
3. On the iPhone, trust the developer certificate under Settings → General → VPN & Device Management.

Free Apple IDs produce a 7-day provisioning profile, so the app needs re-signing weekly. A paid developer account gets a year.

The build runs on `macos-15`. Free macOS runners occasionally sit in a queue and, if capacity is exhausted, GitHub cancels the job before it starts — press **Re-run jobs** on the Actions tab if that happens. The release keeps the last successful IPA.

## First run

1. **Settings → Daily goals** — set calories, protein, fat, carbs. The ring on Today uses them immediately.
2. **Settings → AI food estimation** — choose your provider, paste the key, tap **Test key**.
   - **OpenRouter** — base URL `https://openrouter.ai/api/v1`, keys start with `sk-or-v1-`, models look like `openai/gpt-4o-mini` or `google/gemini-2.0-flash-001`. Pasting an `sk-or-` key switches the provider automatically.
   - **OpenAI** — base URL `https://api.openai.com/v1`, keys start with `sk-`.
   - **Custom** — any OpenAI-compatible endpoint; enter the base URL ending in `/v1`.

   The key is stored in the iOS keychain and only ever sent as the `Authorization` header to the endpoint shown in Settings.
3. Optional: switch body weight between pounds and kilograms.

## Giving it to a friend

There is no App Store listing, so the friend has to end up with a build signed by *some* Apple ID. Three ways, cheapest first.

### 1. They sign it themselves (free, 7 days at a time)

Send them `Macro.ipa` plus these steps. No developer account, no cost.

1. Install [Sideloadly](https://sideloadly.io) on a Windows PC or Mac.
2. Plug in the iPhone, drag `Macro.ipa` into Sideloadly, enter their Apple ID.
3. On the phone: Settings → General → VPN & Device Management → trust the developer certificate.

The install lasts 7 days, then they re-run Sideloadly. A free Apple ID can hold 3 sideloaded apps at a time. Sideloadly will assign a unique bundle ID, so their log stays separate from yours. If they own a Mac with Xcode, they can instead clone this repo and run it straight to their phone with their free account.

### 2. TestFlight (needs the $99/yr Apple Developer Program)

The only route that feels like a real app: no computer, no cables, no weekly refresh.

1. Enrol in the Developer Program, create the App ID `com.coleslaw.macro` in Certificates, Identifiers & Profiles.
2. Create the app record in App Store Connect, then upload a build signed with an Apple Distribution certificate (Xcode → Product → Archive → Distribute, or `xcodebuild -exportArchive` with an `app-store-connect` export options plist).
3. App Store Connect → TestFlight → **External testing** → create a group, add the build, submit for Beta App Review (usually a day or two for a first build). Share the public link.
4. The friend installs TestFlight, opens the link, taps Install.

Builds expire after 90 days and you push a new one. Internal testing (up to 100 people) skips review, but each tester must be added to your App Store Connect team, which gives them account access — fine for a close friend, not for strangers.

### 3. Ad hoc install (also $99/yr, one year per device)

Best if you'd rather hand over a finished file than run TestFlight.

1. Collect the friend's device UDID (they can read it from Finder/iTunes, or you can use a service like [udid.tech](https://udid.tech)).
2. Register the device in the developer portal, then make an **Ad Hoc** provisioning profile that includes it.
3. Archive and export with that profile; send them the signed IPA to install with Apple Configurator, Finder, or Sideloadly.

The profile lasts a year. You get 100 devices per product family per membership year, and each new friend needs a new profile (re-export, no code changes).

### What does not work

Signing once with your certificate and sending the IPA around — the provisioning profile is bound to the devices registered in it, so anyone else's phone refuses to install. An Enterprise certificate would technically install anywhere, but it is only licensed for an organisation's own employees and Apple revokes it when abused.

The unsigned IPA in [releases](../../releases/latest) is exactly what routes 1 and 3 start from; it is not signed at all, which is why it can be re-signed by whoever installs it.

## Logging food

- **Barcode** — camera scan (EAN-8/13, UPC-E, Code 128) or type the digits. Product name and per-serving macros come from Open Food Facts; you can correct them before saving.
- **AI** — type a description, attach a photo, or both. The model returns one row per food with a serving guess and macros. Uncheck anything you don't want, pick the meal, then add.
- **Manual** — name, serving, servings eaten, and the four numbers.

Tap any logged row to edit servings or macros; long-press for delete.

## Progress

- **Weight** — log a weigh-in and the line chart shows the trend with the change over the last 30 days.
- **Daily intake** — 7 / 14 / 30 day bars for calories or protein against your goal, plus streak and average.
- **Recent days** — tap a day to see exactly what was logged.

## Backups

Settings → **Export backup** writes a JSON file you can save to Files or iCloud Drive. **Restore from backup** reads it back. The file contains your entries, weigh-ins and goals.

## Apple Watch

The repo includes a watchOS companion app. On the wrist you get today's remaining calories in a ring, protein / fat / carbs against your goals, your streak, and a **Log again** list of recent foods — tap one and it is added to today's log on the phone, with a haptic confirmation. The watch holds no data of its own; it mirrors the phone over WatchConnectivity and sends quick-log requests back.

### It has to be installed from Xcode

Sideloading tools cannot deliver a watch app. Sideloadly detects the embedded `Watch/` bundle, logs `Watch apps will be stripped from the IPA`, and installs only the iPhone shell — the watch app never appears. AltStore behaves the same way. Xcode is the only free path.

1. On a Mac: `git clone https://github.com/Coleslaw510/macro-ios.git && cd macro-ios && ./scripts/setup-mac.sh`
2. Select the **Macro** target → Signing & Capabilities → set **Team** to your personal team. Repeat for the **MacroWatch** target.
3. On the iPhone, turn on Settings → Privacy & Security → **Developer Mode** and reboot.
4. On the Apple Watch, open Settings → Privacy & Security → **Developer Mode**. If the toggle is missing, connect the watch to the Mac with Xcode open once, then look again.
5. Plug in the iPhone, pick it as the run destination, and press Run. The watch app installs alongside it; if it doesn't appear, choose the **MacroWatch** scheme with the watch as destination and run that.
6. Free Apple ID: re-run from Xcode every 7 days. Paid account: a year.

**Your existing log:** a Sideloadly install usually has a modified bundle ID, so the Xcode build (`com.coleslaw.macro`) is a separate app with an empty log. Export a backup in the old app first, then Restore from backup in the Xcode build. Your goals and key need re-entering once.

WatchConnectivity needs both apps installed from the same team with matching bundle IDs, so the watch only syncs with the Xcode-installed phone app.

### If your Mac is older than the required macOS

The watch install needs Xcode 26, which needs macOS Sequoia 15.6 or newer. A 2017 MacBook Air officially stops at Monterey, so out of the box the newest Xcode it can run is 14.2 — too old to talk to a current iPhone or Watch, regardless of this project.

Three ways around it:

1. **OpenCore Legacy Patcher** — installs Sequoia (and Xcode 26) on unsupported Macs. `MacBookAir7,2` is supported by OCLP 2.x. It works, but it is an unsupported OS: back up first, expect a slow build on 8 GB of RAM, and keep ~50 GB free for Xcode.
2. **Borrow any supported Mac once, then pay the $99** — one archive upload to TestFlight gives you and your friend 90 days of one-tap installs with no Mac involved. This is the least fragile option if a modern Mac is reachable even briefly.
3. **Skip the watch** — the phone app keeps working exactly as it does now through Sideloadly on any Windows PC or Mac.

## Build it yourself

Requirements: macOS with Xcode 16, plus [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
brew install xcodegen
xcodegen generate
open Macro.xcodeproj
```

Set your team in the target's Signing settings to run on a device.

To reproduce the CI build locally:

```sh
xcodebuild -project Macro.xcodeproj -scheme Macro -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath build \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO build

mkdir Payload && cp -R build/Build/Products/Release-iphoneos/Macro.app Payload/
zip -qry Macro.ipa Payload
```

## Layout

```
Macro/
  MacroApp.swift        app entry + tab shell
  Models.swift          entries, goals, weight, chart helpers
  Store.swift           JSON persistence and derived totals
  Keychain.swift        API key storage
  Theme.swift           palette and card styling
  Components.swift      ring, macro rows, camera picker, share sheet
  TodayView.swift       daily dashboard
  AddFoodSheet.swift    method chooser + recent foods
  ManualEntryView.swift manual add/edit form
  BarcodeFlowView.swift scan or type a code, then confirm
  ScannerView.swift     AVFoundation barcode capture
  OpenFoodFacts.swift   product lookup
  AIEntryView.swift     describe/photo flow
  OpenAIService.swift   chat completions with vision
  TrendsView.swift      weight and intake charts, history
  SettingsView.swift    goals, key, units, backup
project.yml             XcodeGen definition (project file is generated)
.github/workflows/      unsigned IPA build
```

Barcode data © Open Food Facts contributors, licensed under the Open Database License.
