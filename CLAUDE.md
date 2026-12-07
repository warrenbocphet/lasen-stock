# LASEN Stock Control

A phone-friendly stock-control app for LASEN, a Vietnamese restaurant in Australia (Melbourne).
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
- **Cost tab (owner/Editor only)**: daily food cost = (opening + received − closing) × price, split Kitchen / Bar / Packaging, food cost % from entered sales, price editor, invoice price updates, owner-only **Team** roster.
- Search bar on every list tab.

## Files
- `kiem-kho.html` — the whole app, single file, vanilla JS, innerHTML re-render pattern, Be Vietnam Pro font, light/dark tokens (FOH blue `--foh`, BOH amber `--boh`).
- `data/` — export of the database (items, cats, recipes, prices) taken on 2026-11-30 (see Open questions). Doc id = file name. `prices/all.json` holds `{p:{itemId: pricePerUnit}}` and is sensitive (owner only).
- `scripts/` — Python used for the one-off imports from the Google Sheet "Lasen_Food Cost" (items, prices, recipes). They contain absolute paths of the old scratchpad; treat them as reference, not as runnable tools.

## Runtime — important
The app was built as a **claude.ai Artifact** and talks to `window.claude`:
- `claude.use('db')` — shared document database (collections below), `onSnapshot`, `add/set/update/delete`.
- `claude.use('user')` — `isOwner()`, `canEdit()` (Editor), used to show Cost/Team.
- `claude.use('sample')` with images — invoice reading (runs on the viewer's own Claude account).
Capabilities declared on publish:
`{db:{rules:[{path:"prices",read:"admin",write:"admin"},{path:"fin",read:"admin",write:"admin"},{path:"pricelog",read:"admin",write:"admin"},{path:"team",read:"admin",write:"owner"}]}, user:{}, sample:{images:true}, assets:{upload:"interact"}}`
Access is controlled by the artifact's Share menu: Contributor = staff, Editor = manager (sees Cost), Owner = owner (sees Team).
**`kiem-kho.html` only works inside that runtime.** Opening it from disk shows "Cannot connect to the data".
To run it outside claude.ai it needs a new data/auth/AI layer (the planned route is Firebase Auth with email/phone login + Firestore, hosted as a PWA, and a server-side call to a Claude API key for invoice reading). Keep the data model below so the existing export can be imported.

## Data model (collections)
- `items`: `{name, unit, par, section:'FOH'|'BOH', cat:catId, ord?, off?:true (not counted), low?:true (marked low)}`
- `cats`: `{name, section, ord?}`
- `counts`: id `YYYY-MM-DD_itemId` → `{date, itemId, open?, close?, recv?}` (`open` already includes `recv`)
- `invoices`: `{date, supplier, invDate, at, pic?, lines:[{text, item, qty, done}]}`; `invoicepics/<same id>`: `{assetId, url}` (photo stored with the assets capability)
- `recipes`: `{name, section, ings:[{item, qty}], out:itemId, outQty, outEst?, note?, ord?}` (ids `rc_*`)
- `prep`: id `date_recipeId` or auto → `{date, section, recipe|null, title, batches, done}`
- `prices/all`: `{p:{itemId: price per item unit, ex GST}}` (admin only)
- `fin/<date>`: `{date, sales}` (admin only); `pricelog`: invoice price updates (admin only); `team`: roster `{name, contact, role}` (owner writes).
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
- Planned: connect Square sales reports, import dishes + per-dish recipes from the sheet's "Giá bán" tab, and compare theoretical usage (sales × recipe) with actual usage (open − close). Square needs a server-side token, so this belongs to the stand-alone web app route.
- Data export in `data/` is a snapshot from 2026-11-30 (plus the Black Pepper sauce unit/price change). It does not include staff edits made later, counts, prep tasks, invoices, sales or the team roster. The live database is the source of truth.
- Last published app version: 27 (artifact id 45010439-3746-4991-9ae5-72f484f3564f).
