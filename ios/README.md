# LASEN Stock Control — iOS app

SwiftUI app, iOS 26+. Build spec: `../LASEN-Stock-Control-handoff/SPEC.md`.

## Layout
- `project.yml` — XcodeGen project definition. The `.xcodeproj` is generated, not committed.
- `LasenCore/` — Swift package with the pure business rules (trading day, permissions, quantities, stepper, display text). No Firebase, no UI. Unit-tested.
- `LasenStock/` — the app: `App/` (entry, Firebase setup, navigation), `Design/` (colour tokens and shared components), `Model/`, `Services/` (session, sync status, live restaurant data), `Features/` (screens).
- `../firebase/` — Firestore/Storage security rules, emulator config, demo seed data and rule tests.

## Run it locally (no real Firebase project needed)
One-time tools: `brew install xcodegen openjdk@21` and `npm install -g firebase-tools`.

```sh
# 1. Build the Cloud Functions once, then start the Firebase emulator (keep it running)
cd firebase/functions && npm install && npm run build && cd ..
export PATH=/opt/homebrew/opt/openjdk@21/bin:$PATH
firebase emulators:start --only auth,firestore,storage,functions

# 2. In another terminal: seed the demo restaurant (first time, or after restarting the emulator)
cd firebase/scripts && npm install && npm run seed

# 3. Generate the project and open it
cd ios && xcodegen && open LasenStock.xcodeproj
```
Run on an iPhone simulator. Debug builds in the Simulator talk to the emulator at 127.0.0.1; on a real iPhone every build (Debug or Release) uses the live project `lasen-superapp`.

Demo PINs for shared-device mode: Mai 2468, Linh 2580, Minh 1357.
Demo sign-ins (password `lasen-demo-2026`): `mai@demo.lasen.au` (Owner), `linh@demo.lasen.au`, `minh@…`, `thao@…` (Staff). `hung@…` is removed (shows "can't open the app"). Emulator UI: http://127.0.0.1:4000.

## Tests
Every change ships with unit tests. Keep logic out of views so it can be tested:
pure rules go in `LasenCore`, app logic (loading records, stores, error messages) is tested in `LasenStockTests`.

```sh
cd ios/LasenCore && swift test                 # business rules only (fast, no simulator)
cd ios && xcodebuild test -project LasenStock.xcodeproj -scheme LasenStock \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'   # business rules + app tests
cd firebase/scripts && npm run test:rules      # security rules (emulator must be running)
cd firebase/functions && npm test              # server: invoices, Square, trading days, accounts, PINs
cd firebase/scripts && npm run test:import     # old web app export → new data model
cd firebase/scripts && npm run seed && npm run test:integration   # functions + rules end to end (emulator running)
```

## Importing the real data
`firebase/scripts/import-web-export.mjs` loads the old web app's export (one JSON file per document,
like `data/`) into a restaurant: categories, items, recipes, prices, and old counts if present.
Recipe ingredients missing from the export become NEW placeholder items in "Check after import".
It refuses to overwrite a restaurant that already has items (use `--replace` deliberately).

    node import-web-export.mjs --dir ../../data --restaurant lasen                  # emulator
    node import-web-export.mjs --dir <fresh-export> --restaurant lasen --project <id>   # real project

Invoice reading in the emulator: without an `ANTHROPIC_API_KEY` the `readInvoice` function uses a
clearly-labelled fake reading (model "fake (emulator)"), so the whole flow can be tested for free.
To try real reading locally, put `ANTHROPIC_API_KEY=...` in `firebase/functions/.secret.local` (never commit it).
The integration tests cover the invoice pipeline, duplicates, account guardrails and PIN unlock.
Integration tests (the app against the emulator) and UI tests come at the end of the build.

## Notes
- Quantities and money are `Qty` (Decimal) in the app. Firestore stores numbers as doubles, so values are rounded to 4 decimal places when read.
- All data lives under `restaurants/{id}`. `userIndex/{uid}` says which restaurant a person belongs to. Prices and sales are in owner-only collections that Staff sessions can never read.
- Release builds need the real `GoogleService-Info.plist` (not committed) and a Development Team in `project.yml`.
