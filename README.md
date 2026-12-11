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
