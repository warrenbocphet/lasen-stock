# LASEN Stock Control

A phone-friendly stock-control app for LASEN, a Vietnamese restaurant in Australia (Melbourne). The name is written **LASEN** (no apostrophe; not "LA'SEN").
The owner speaks Vietnamese; **the app UI must stay in English**. Talk to the owner in Vietnamese, write code, comments and UI text in English.

## What the app does
- **Open / Close** stock counts per day, FOH and BOH sections, with categories inside each.
- **Order** = par level − closing count. Items marked "low" without a count also go on the order list. Share/copy button.
- **Prep**: closing staff plan tomorrow's prep; opening staff tick tasks done. Suggestions come from par levels.
- **Recipes**: ingredients with quantities, `out` item and `outQty` yield. Recipes link to each other through the output item (sub-recipes cascade, shortfalls turn into extra batches).
- **Items** tab is the edit screen: collapsible categories, drag-and-drop reorder (SortableJS, ▲▼ fallback), inline rename/unit/par/delete, "+" to add categories/items, "Count stock" toggle (off = staff just mark it low).
- **Opening stock = last closing count (up to 7 days back) + deliveries.** `autoOpen()` fills it; the field `recv` on a count doc records the delivered quantity and `setRecv()` adds it to `open`. Cost usage is `open − close` (delivery is already inside open).
- **Today's invoices** (button on the Open tab only): scan an invoice photo with the camera, Claude reads and matches lines to items, staff confirm, quantities are added to that day's Opening stock; managers also update prices. Every scan is saved (photo + lines) under the delivery date; tapping a saved invoice shows its confirmed items grouped FOH/BOH › category, plus the photo. "Save invoice only" stores it without changing stock.
- **Not counted items**: items with "Count stock" off are not counted; staff mark them **low** in the Not counted list (Open/Close) and they appear on the Order list until cleared or delivered.
- **Cost tab (owner/Editor only)**: daily food cost = (opening + received − closing) × price, split Kitchen / Bar / Packaging, food cost % from entered sales, price editor, invoice price updates. (The Team roster was removed on 2026-12-07; scope is food stock and food cost only.)
- Search bar on every list tab.

## Files
- `kiem-kho.html` — the whole app, single file, vanilla JS, innerHTML re-render pattern, Be Vietnam Pro font, light/dark tokens (FOH blue `--foh`, BOH amber `--boh`).
- `data/` — export of the database (items, cats, recipes, prices) taken on 2026-11-30 (see Open questions). Doc id = file name. `prices/all.json` holds `{p:{itemId: pricePerUnit}}` and is sensitive (owner only).
- `docs/` — `design-brief.md` (brief for Claude Design, iOS app) and `competitor-research.md` (competitors, user sentiment, iOS design rules; Part 3 is a list of proposals still waiting for the owner's Yes/Later/No).
- `scripts/` — Python used for the one-off imports from the Google Sheet "Lasen_Food Cost" (items, prices, recipes). They contain absolute paths of the old scratchpad; treat them as reference, not as runnable tools.

## Runtime — important
The app was built as a **claude.ai Artifact** and talks to `window.claude`:
- `claude.use('db')` — shared document database (collections below), `onSnapshot`, `add/set/update/delete`.
- `claude.use('user')` — `isOwner()`, `canEdit()` (Editor), used to show Cost.
- `claude.use('sample')` with images — invoice reading (runs on the viewer's own Claude account).
Capabilities declared on publish:
`{db:{rules:[{path:"prices",read:"admin",write:"admin"},{path:"fin",read:"admin",write:"admin"},{path:"pricelog",read:"admin",write:"admin"}]}, user:{}, sample:{images:true}, assets:{upload:"interact"}}`
Access is controlled by the artifact's Share menu: Contributor = staff, Editor = manager (sees Cost), Owner = owner.
**`kiem-kho.html` only works inside that runtime.** Opening it from disk shows "Cannot connect to the data".
**Direction (decided 2026-12-07): a native iOS app (owner has an Apple Developer account) with a cloud-hosted database and login with owner/staff privilege levels. No web app / PWA route.** Backend: **Firebase** (Firestore, Firebase Auth, Cloud Functions; chosen over AWS 2026-12-07 for built-in offline + realtime sync). Decisions: a **new** Firebase project just for LASEN; **email + password** login; two roles only, **Staff** and **Owner** (Manager role later if needed; Owner sees Cost/prices/sales). The Owner adds and removes staff accounts inside the app (invite by email, change role, remove access): this is access control, not the removed roster. Design brief for the iOS app: `docs/design-brief.md`. Also decided 2026-12-07: minimum iOS 26; no in-app theme setting; a `supplier` per item with one order message per supplier; in-app account deletion and a first-scan AI notice (Apple rules); all data under a restaurant ID so a demo restaurant can exist for App Review/testing; no storage-area count order. Counts use a trading day that changes at 4 am (owner-adjustable); FOH/BOH colour goes in the content, bars stay neutral. Research decisions (2026-12-07, full list in `docs/competitor-research.md` Part 3, folded into `docs/design-brief.md`): count checks are fixed rules, not AI; invoice reading runs in the background (Cloud Function → Claude, push notification when ready, always confirmed by a person; the Claude API key lives only in Cloud Functions secrets, never in the app, and the function only runs for signed-in members of the restaurant, with App Check and a per-restaurant daily scan limit), multi-page document scanner + PDF; one store-wide price-change threshold, default 5%; supplier order cut-off default 4 pm daily with a reminder; prep "Raise issue" and "How many can I make?" in v1; no torch button; item photos and "also called" names; shared-device mode with 4-digit PIN only (v1); system font SF Pro; Xero not now; no storage locations. **Square** (Orders API, server-side token) feeds sales and Expected-vs-actual usage in v1: the Square account has two locations (LASEN `LQ85ZC5CQS2A4` and another business), so always filter by location; orders carry `catalog_object_id`, quantity and modifiers, so menu items/modifiers must be linked to dish recipes (needs the "Giá bán" dishes import). It needs this new data/auth/AI layer and a server-side call to a Claude API key for invoice reading. Keep the data model below so the existing export can be imported.

## iOS build spec (Claude Design handoff, received 2026-12-07)
`LASEN-Stock-Control-handoff/SPEC.md` is the build spec (with `design-reference/` screens and icon); build in its §15 milestone order. Owner decisions on it (2026-12-07):
- **Backend stays Firebase**, not the spec's Supabase. Map its Postgres model to Firestore under `restaurants/{id}`; keep its sync rules (§7). Prices (incl. invoice-line prices) live in owner-only docs so Staff never receive them.
- Staff-confirmed invoices with price changes go to an "Owner to check" list in Cost › Price updates.
- Opening pre-fill = last closing within 7 days (LASEN is closed weekends), not just yesterday's.
- Import real data from a fresh export of the live claude.ai app before switching over (`data/` is stale).
- §19 defaults accepted: Staff can edit items (behind `canEditItems`), one Order list for FOH+BOH, missing-close alert 1:00 am, red days above 31% food cost, FOH › Packaging counts as packaging.
- One section colour for FOH and BOH, LASEN blue `#004AAD` for buttons (owner's choice); keep separate FOH/BOH tokens in code.
- Build started 2026-12-09. Code: `ios/` (XcodeGen + SwiftUI app, `LasenCore` package for pure rules) and `firebase/` (rules, emulator, demo seed, rule tests); how to run is in `ios/README.md`. Milestones 1–8 done and milestone 9 mostly done (2026-12-09): everything runs against the Firebase emulator (demo restaurant, fake invoice reader without an API key). Server code is in `firebase/functions` (invoice reading with Claude, Square OAuth/sync, accounts/PINs/shared devices, reminders). `firebase/scripts/import-web-export.mjs` imports the old web app's export (the 30 Nov `data/` export lacks 27 items that recipes use). Real Firebase project: **`lasen-superapp`** (alias `prod` in `firebase/.firebaserc`; `default` stays `demo-lasen` so commands hit the emulator unless `--project prod` is given). Blaze plan; Firestore `(default)` and Storage bucket `lasen-superapp.firebasestorage.app` both in australia-southeast1 (location pinned in `firebase.json`; an unpinned deploy once auto-created the database in US nam5). Rules and indexes deployed 2026-12-14. iOS app registered (bundle `au.lasen.stock`, Team ID `43QHU5F5NK`, Firebase app `1:276976993595:ios:7aa0c3d10bff3623dde31e`); Email/Password sign-in enabled via `auth` in `firebase.json`; `ios/LasenStock/GoogleService-Info.plist` is downloaded with `firebase apps:sdkconfig IOS <app id> --project prod` (gitignored). Signed Release build verified 2026-12-14. APNs key uploaded. App Check: App Attest registered; callables enforce it (`enforceAppCheck` global option, off in the emulator); Firestore/Storage enforcement still OFF until a real build shows valid tokens. Secrets set: `ANTHROPIC_API_KEY`, `SQUARE_CLIENT_SECRET` (owner set them himself). Non-secret prod params in `firebase/functions/.env.lasen-superapp` (Square app id `sq0idp-NVwOqDmolp-KlYhs5gpQEw`, redirect `https://australia-southeast1-lasen-superapp.cloudfunctions.net/squareOAuthCallback`). All 19 functions deployed 2026-12-14 (artifact cleanup policy 1 day). Prod restaurant id `lasen` imported 2026-12-14 from the stale 30 Nov `data/` export (11 cats, 182 items, 37 recipes, 183 prices, 27 placeholder items); first Owner `lasen.kitchen.mel@gmail.com` created with `firebase/scripts/create-owner.mjs` (scripts use gcloud application-default credentials, quota project lasen-superapp). A later fresh export needs `--replace` or care. Hosting (`firebase/hosting`) serves a placeholder page and `.well-known/apple-app-site-association` on both lasen-superapp.web.app and .firebaseapp.com (Firebase's password page needs a deployed Hosting site). Firebase refuses all email-template/callback changes on this project (`EMAIL_TEMPLATE_UPDATE_NOT_ALLOWED`), so the password email keeps Firebase's default link; the app claims it as a universal link (`applinks:…firebaseapp.com`, path `/__/auth/action?mode=resetPassword`) and opens SetPasswordView, and `webcredentials` on both domains gives Password AutoFill. Firebase's own emails went to spam, so invite and password emails are sent by the server from `lasen.kitchen.mel@gmail.com` via Gmail SMTP (nodemailer, secret `GMAIL_APP_PASSWORD` = a Google App Password, param `MAIL_FROM`; `firebase/functions/src/mail`): `inviteStaff` emails the link, `requestPasswordEmail` (signed out, never reveals accounts, 1/min and 5/day per person) serves Forgot password and the Owner's resend. In the emulator emails go to the server-only `devOutbox` collection. Still to do: connect Square, enforce App Check on Firestore/Storage, TestFlight upload. Test suites: LasenCore (`swift test`), app tests (`xcodebuild test`), functions (`npm test`), rules/import/integration (`firebase/scripts`). Xcode 26.6 is used until Xcode 27 is installed. Needed during the build: privacy policy URL, Xcode 27.

## Data model (collections)
- `items`: `{name, unit, par, section:'FOH'|'BOH', cat:catId, ord?, off?:true (not counted), low?:true (marked low)}`
- `cats`: `{name, section, ord?}`
- `counts`: id `YYYY-MM-DD_itemId` → `{date, itemId, open?, close?, recv?}` (`open` already includes `recv`)
- `invoices`: `{date, supplier, invDate, at, pic?, lines:[{text, item, qty, done}]}`; `invoicepics/<same id>`: `{assetId, url}` (photo stored with the assets capability)
- `recipes`: `{name, section, ings:[{item, qty}], out:itemId, outQty, outEst?, note?, ord?}` (ids `rc_*`)
- `prep`: id `date_recipeId` or auto → `{date, section, recipe|null, title, batches, done}`
- `prices/all`: `{p:{itemId: price per item unit, ex GST}}` (admin only)
- `fin/<date>`: `{date, sales}` (admin only); `pricelog`: invoice price updates (admin only).
- `team` (old roster) is no longer used by the app; leave it out of the rebuild.
Ids: `boh_*` / `foh_*` original items, `boh_i_*`/`foh_i_*` raw/intermediate, `s_*` items imported from the sheet.

## Core logic (search these in kiem-kho.html)
- `haveQty(id,d)` = opening of d, else last closing within 7 days. `autoOpen()` writes opening counts.
- `calcPlan(d)` cascades sub-recipe shortfalls; `suggestions(D)` = par − have, rounded up to ¼ batch.
- `unitCost(id)` = price from `prices/all`, else recipe cost ÷ `outQty` (recursive).
- `costView()` usage × price; packaging cat id `kil68wmitdmndhqwthdi` is reported separately.
- `scanFile()` / `SCAN_PROMPT` — invoice reading; results are always reviewed before saving.
- `ordCmp` sorts by `ord` then name; `applyOrder` writes `ord`.

## Open questions / next steps
- Beef brisket and similar: raw (kg) and cooked bags are separate items; to avoid double-counting cost, price only one stage (suggested: set raw price $0 and let the bag price derive from a recipe). Waiting for yield numbers from the owner.
- Sheet recipes still missing: `Sliced Beef Marinated` and `Pickled Water` yields; Soy Sauce price/qty discrepancy between sheet and earlier prep doc; Pho/Veggies stock units were changed to `portion`.
- Not yet imported: the dishes and selling prices from the sheet's "Giá bán" tab (would give per-dish food cost).
- Par levels are mostly 0, so Order and prep suggestions are mostly empty until the owner fills them in.
- Recipes tab still has its own Reorder button; the Items tab no longer does.
- Planned: connect Square sales reports, import dishes + per-dish recipes from the sheet's "Giá bán" tab, and compare theoretical usage (sales × recipe) with actual usage (open − close). Square needs a server-side token, so this belongs to the stand-alone iOS app + cloud backend route.
- Data export in `data/` is a snapshot from 2026-11-30 (plus the Black Pepper sauce unit/price change). It does not include staff edits made later, counts, prep tasks, invoices or sales. The live database is the source of truth.
- Last published app version: 27 (artifact id 45010439-3746-4991-9ae5-72f484f3564f).
