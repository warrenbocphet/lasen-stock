# LASEN Stock Control — Build Spec for the iOS app (MVP)

This file is the handoff from design to engineering. Build a **native iPhone app in SwiftUI** that matches this spec. The `design-reference/` folder next to this file holds the clickable prototype's source (one HTML file per screen) and the app icon. Use it for layout, wording and example data. Where this spec and the prototype disagree, **this spec wins**.

Status: MVP. We will run user testing with staff after the first build, so favour clear, simple code that is easy to change over clever abstractions.

---

## 0. How to work on this

1. Read this whole file first. Then skim `design-reference/` (see §16 for what each file shows).
2. Before writing code, confirm the open decisions in §2 with the owner (they are marked **DECIDE**). Each has a recommended default; use it if the owner says "go with your pick".
3. Build in the milestone order in §15. After each milestone the app should run on a device and be usable.
4. All UI text is **English, short and plain**. Most staff speak Vietnamese and read English as a second language. Don't invent new words for existing ideas (see the glossary in §3).

---

## 1. The product in one paragraph

LASEN is a Vietnamese restaurant in Docklands, Melbourne. Staff use this app on their own iPhones to count stock at opening and closing, see what to order, plan and tick off prep, and record deliveries by photographing supplier invoices. The owner also uses it to see the daily food cost. A web version exists today; this app replaces it with a native iOS app, a cloud database and proper logins. The features stay the same.

Scale today: about 180 items (140 BOH, 40 FOH), about 40 recipes, 11 categories, 5–15 staff, 1–2 owners, one restaurant. Design the data model for **one restaurant now, more later**: every table has a `restaurant_id`.

---

## 2. Technical decisions

### Fixed

- iPhone only, portrait, **iOS 26+** (Liquid Glass look; use standard SwiftUI `TabView`, `NavigationStack`, sheets, `.glassEffect` where the system does not give it for free). iPad runs the iPhone layout stretched.
- SwiftUI app with Swift concurrency. No UIKit unless a system component needs it (VisionKit document scanner).
- Light and dark mode follow the phone setting. No in-app theme switch.
- Dynamic Type must not break layouts up to the largest standard size (not the accessibility sizes for MVP, but don't hard-clip text).
- **Works offline.** Every edit is saved on the phone first and synced later.
- Email + password sign-in. No public sign-up. The owner invites staff.
- Two roles: **Staff** and **Owner**. Build roles as data (a `role` enum checked through one permissions helper) so a **Manager** role can be added later without touching every screen.
- Invoice reading uses **Anthropic's Claude API, called from the server**, never from the phone. The API key never ships in the app.
- Count checks use fixed rules (§6.4), not AI.
- Square integration for sales (owner only).

### DECIDE (recommended default in bold)

| Decision | Recommended default | Why |
|---|---|---|
| Backend | **Supabase** (Postgres + Auth + Storage + Edge Functions + Realtime) | Email/password auth with invite and reset emails built in, row-level security for roles, Realtime for "see the other person's count appear", Edge Functions for Claude and Square calls. |
| Local store and sync | **SwiftData (or GRDB) on the phone + an outbox of pending changes**, synced to Postgres | Offline-first. See §7 for the sync rules. Use whichever local store makes §7 easiest to get right; GRDB is a good fit if SwiftData's migration or query limits get in the way. |
| Push notifications | **APNs, sent from Edge Functions** | Only 4 notification types (§9). |
| Claude model for invoices | **`claude-sonnet-5-5`**, vision + PDF input, structured JSON output | Good accuracy on messy photos at a sensible cost. Make the model name a server setting so it can change without an app update. |
| Minimum Xcode/Swift | Latest stable Xcode that supports iOS 26 | |

If the owner picks a different backend, keep the same data model (§5) and the same sync rules (§7).

---

## 3. Glossary — one fixed word per idea

Use these words exactly, everywhere in the UI:

| Word | Meaning |
|---|---|
| **FOH** | Floor · Bar section |
| **BOH** | Kitchen · Storeroom section |
| **Opening** | The count done when the restaurant opens |
| **Closing** | The count done at the end of the night |
| **Par** | The target amount to have on hand |
| **Order** | What needs ordering (Par − closing) |
| **Batch** | One run of a recipe |
| **Prep** | Batches and tasks to make |
| **Delivery** | Stock that arrived, recorded from an invoice |
| **Supplier** | Who we buy an item from |
| **Mark low** | Flag a not-counted item as running out |
| **Count stock** | The item setting: is this item counted? |

Numbers follow the phone's region (decimal comma on phones set to e.g. Vietnam). Always use tabular (monospaced) digits so columns line up: `.monospacedDigit()`.

---

## 4. Roles and permissions

| Can… | Staff | Owner |
|---|---|---|
| Opening and Closing counts, Mark low | ✓ | ✓ |
| Order list, Send / Copy to suppliers | ✓ | ✓ |
| Prep: plan, tick, skip, raise issue | ✓ | ✓ |
| Recipes, Items, Suppliers (view and edit) | ✓ (see note) | ✓ |
| Scan invoices, review and confirm **quantities** | ✓ | ✓ |
| See any price, cost, sales or % | ✗ never | ✓ |
| Confirm invoice **price** updates | ✗ | ✓ |
| Undo a confirmed invoice | ✗ | ✓ |
| Cost tab | ✗ (tab hidden) | ✓ |
| Owner day status line | ✗ | ✓ |
| Staff accounts | ✗ (entry hidden in Settings) | ✓ |
| Settings: trading day start, price alert %, Square, Shared device mode | ✗ | ✓ |
| Resolve prep issues | ✗ | ✓ |

Note: today **anyone can edit items**. Put item editing behind one permission (`canEditItems`) so it can be locked to the Owner later with a one-line change.

**Enforce permissions on the server** (row-level security / views that strip price columns for Staff), not just by hiding UI. A Staff session must never receive price, cost or sales data.

Guardrails:
- There must always be at least one Owner. The last Owner can't remove themselves, change their own role to Staff, or delete their account. Show these as **disabled actions with a short reason**, not as errors after tapping.

---

## 5. Data model

Postgres tables (server). Mirror what the phone needs in the local store. Every row: `id uuid`, `restaurant_id`, `created_at`, `created_by`, `updated_at`, `updated_by`. Soft-delete with `deleted_at` where history must survive (items, recipes, users).

```
restaurant        id, name, is_demo bool, trading_day_starts_at time (default 04:00),
                  price_alert_pct numeric (default 5), timezone (Australia/Melbourne),
                  square_location_id, square_connected_at, square_last_sync_at

app_user          id (auth user id), restaurant_id, name, email, role (staff|owner),
                  status (invited|active|removed), pin_hash (for shared devices, nullable),
                  notification_prefs jsonb

section           enum: foh | boh

category          id, section, name, sort_order

supplier          id, name, contact (phone/email), order_channel (sms|whatsapp|email|phone),
                  cutoff_time time (default 16:00), cutoff_days int[] (default all 7),
                  sort_order

item              id, section, category_id, name, unit (kg|L|pcs|can|bottle|pack|roll|sleeve|portion|…),
                  par numeric, count_stock bool, supplier_id nullable, photo_path nullable,
                  also_called text[], is_new bool (added during a count, needs owner review),
                  sort_order, deleted_at
                  -- price lives in item_price (owner-only), never on this table

item_pack         id, item_id, name (carton, tray, bag, case…), size numeric (in item.unit)

item_price        item_id, price_per_unit numeric (AUD ex GST), source (manual|invoice|recipe),
                  updated_at, updated_by            -- OWNER ONLY (RLS)

trading_day       date (the trading date, see §6.1)

count_entry       id, item_id, trading_date, kind (opening|closing), value numeric nullable,
                  state (prefilled|confirmed|zeroed_in_review|skipped), counted_by, counted_at,
                  check_confirmed bool (staff tapped "It's right" on a count check)
                  -- one row per (item, date, kind); history of changes in count_entry_history

count_entry_history  count_entry_id, old_value, new_value, changed_by, changed_at

count_session     trading_date, section, kind, finished_by, finished_at   -- "Finish count"

low_mark          id, item_id, marked_by, marked_at, cleared_by, cleared_at

recipe            id, section, name, notes, yield_item_id, yield_qty numeric,
                  yield_is_estimate bool, is_dish bool (output is one serve), sort_order, deleted_at

recipe_ingredient id, recipe_id, item_id, qty numeric      -- per 1 batch, in item.unit

prep_task         id, trading_date (the day it is FOR), recipe_id nullable, batches numeric nullable,
                  custom_text nullable, sort_order, planned_by, planned_at,
                  status (todo|done|skipped), done_by, done_at, skip_reason

prep_issue        id, prep_task_id, type (out_of_ingredient|equipment|other), note, photo_path,
                  raised_by, raised_at, resolved_by, resolved_at

invoice           id, supplier_id nullable, invoice_number, invoice_date, delivery_trading_date,
                  total numeric, status (queued|reading|ready|confirmed|saved_only|failed|undone),
                  page_paths text[], page_count, failure_reason, scanned_by, scanned_at,
                  confirmed_by, confirmed_at, undone_by, undone_at

invoice_line      id, invoice_id, raw_text, line_type (product|freight|tax|discount|other),
                  matched_item_id nullable, resolution (matched|new_item|ignored|pending),
                  qty_on_invoice numeric, pack_name nullable, qty_in_item_unit numeric,
                  unit_price numeric nullable, price_incl_gst bool, check_note text nullable,
                  bbox jsonb nullable (page index + rectangle, for highlighting)

invoice_match_memory  supplier_id, raw_text_normalised, item_id, pack_name   -- learned matches

price_change      id, item_id, invoice_id nullable, old_price, new_price, changed_by, changed_at

square_sale_day   trading_date, net_sales_ex_gst numeric, synced_at
square_menu_item  id (square catalog id), name, is_modifier bool, linked_recipe_id nullable
square_item_sales trading_date, square_menu_item_id, qty

manual_sales      trading_date, net_sales_ex_gst, entered_by     -- fallback when Square is not connected
```

Notes:
- Store quantities as `numeric`/`Decimal` in the item's unit. Never use `Double` for money or stock.
- `also_called` is used by search and invoice matching only. Screens stay in English.
- Category and item `sort_order` (set by drag in Items) drives **every** list in the app.
- Recipes can use other recipes' outputs: an ingredient item can be the `yield_item_id` of another recipe ("made by Chilli Paste").

---

## 6. Business rules

### 6.1 Trading day
- A count belongs to a **trading day**, not the calendar day. The trading day changes at `restaurant.trading_day_starts_at` (default **4:00 am**, restaurant timezone). A closing count at 12:20 am Tuesday belongs to **Monday**.
- Every screen names the day: "Closing · Mon 7 Dec". Staff can pick another day (e.g. to fix yesterday's closing).
- When a screen shows a day that is **not** the current trading day, show a clear banner: "Not today. You are fixing Sun 6 Dec. [Back to today]".

### 6.2 Opening pre-fill
- Opening stock is pre-filled automatically: **yesterday's closing + quantities from invoices confirmed for today**.
- Pre-filled values are `state = prefilled` and look different from confirmed ones (dashed box, muted number, source line like "Closing 3 + delivered 20 (Fresh Veg Co)").
- A person changing or tapping a value confirms it. **Accept all** confirms every pre-filled value in the current section in one tap.

### 6.3 Order quantity
- `order_qty = par − closing count` for counted items, if > 0. Show **OK** (green) if ≤ 0, **—** if there is no closing count yet.
- Not-counted items are never counted. Staff tap **Mark low**; marked items go on the Order list under their supplier until someone taps **Clear** (or a confirmed invoice delivers the item, which clears the mark).
- "Used" on the Order list = opening + deliveries − closing for that day.

### 6.4 Count checks (fixed rules)
`expected` = the pre-filled opening (for an Opening count) or that day's opening (for a Closing count). **No check when there is no expected amount.** Check in this order; show the first that matches:

1. Count is 0 and expected > 0 → "Out? Expected 3 kg"
2. Count > 2 × expected **and** count − expected ≥ 1 → "Much more than expected (3 kg). Typo?"
3. Opening count < half the pre-filled amount → "Less than half of last closing"
4. Closing count > that day's opening (and no delivery that day for the item) → "Higher than opening. Missing invoice?"

The warning shows under the row with one button, **It's right**, which sets `check_confirmed = true` and hides the warning. Changing the value again clears `check_confirmed`. Warning haptic when a check appears.

### 6.5 Concurrent counting
Two people may count the same section at once. Each sees the other's numbers appear (Realtime). **A value is never overwritten silently**: if someone else changed a value, the row shows "Minh changed 2.5 → 2 · just now". Last write wins on the server, but the history is kept and shown.

### 6.6 Finish count
"Finish BOH closing" opens a review listing items **not counted yet** in that section, each with **Count as 0**, **Skip** or **Count it** (jumps back to that item with the keypad open), plus **Count all as 0** and **Skip all**. **Nothing is set to 0 unless someone chooses it.** Saving records a `count_session`. The done screen offers **Open Order list** and **Plan tomorrow's prep**.

### 6.7 Recipes and "How many can I make?"
- `batches_possible = min over ingredients(stock_on_hand / qty_per_batch)`. Show "0.25 batch · limited by Long red chilli".
- Staff can type an amount of one ingredient ("I have 2.5 kg Long red chilli") → batches it makes = amount / qty_per_batch, plus how much of each other ingredient that needs (red if more than on hand, green if enough).
- Stock on hand = latest count today (closing if done, else opening) plus confirmed deliveries since.

### 6.8 Prep
- **Plan for tomorrow** (closing staff) creates `prep_task`s for the next trading day.
  - **Suggested by par level:** recipes whose output item is below par; suggest `ceil_to_half((par − on_hand) / yield_qty)` batches. "Add" and "Add all suggestions".
  - **Recipes to prep:** every recipe with a batch stepper (step 0.5).
  - **Other tasks:** free text.
  - **Made in-house:** for sub-recipe outputs the plan needs, show "Need 3 kg · Have 1 kg · Made by Chilli Paste → Make 0.4 batch [Add to plan]".
  - **Order of tasks:** sub-recipes (sauces, stocks) before the dishes that use them (topological sort over recipe → ingredient → recipe), with a switch to show or hide sub-recipes.
  - **Ingredient check:** every raw ingredient the plan needs: "Need 2 kg · Have 0.5 kg → Short 1.5 kg" (red), "OK" (green), "No count" (muted).
- **Today's prep** (opening staff): checklist with "Done 3 / 7". Tap the circle to tick (records who and when); done and skipped tasks move to the bottom and fade. Tap the task to open the **cook view**: the recipe with every quantity **already multiplied by the planned batches**. **Skip** needs a reason. **Raise issue**: type (Out of an ingredient / Equipment / Other), short note, optional photo → notifies Owners and appears in the Owner day status; Owner can mark **Resolved**.

### 6.9 Food cost (Owner)
- Usage for an item on a day = opening + confirmed deliveries − closing.
- Food cost $ = Σ usage × price (ex GST). Show Kitchen (BOH) $ and %, Bar/FOH $ and %, **Packaging reported separately** (packaging = items in a category flagged as packaging), total incl. packaging %.
- % of sales uses Square net sales ex GST for the LA'SEN location, or the manual entry if Square is not connected.
- Default view: **week to date** with a daily breakdown; tap a day for its detail; date picker for other days. Optional: 7/30-day trend chart.
- Warnings: items with no price; items with negative usage ("stock went up: check invoices"); priced items not counted on that date.
- Recipe-made items (e.g. Chilli paste) get a **calculated price** from their recipe (shown greyed, not editable).

### 6.10 Expected vs actual (Owner, needs Square)
- Expected use = Σ over Square items sold (and modifiers) × linked dish recipe × ingredient qty (recursing through sub-recipes).
- Actual use = usage (§6.9). Show the difference in units and dollars, sorted by dollar difference. Week to date by default.
- List items not used by any dish and Square items not linked to a recipe, so the Owner can fix them in **Menu links**.

---

## 7. Offline and sync

- **Every tap is saved on the phone immediately** (local store + outbox). The UI never waits for the network.
- Reopening the app returns to the same screen and item (store navigation state).
- Sync runs when online, on app foreground, and on pull to refresh. Push local outbox first, then pull changes since the last sync cursor.
- Conflicts: last write wins per field, but keep `count_entry_history` and show who changed a value (§6.5). Never drop a local change silently.
- Status indicator (top-left of main screens), calm grey text with a small cloud icon — **never red, never a pop-up**:
  - "All synced"
  - "Syncing 3 changes…"
  - "Offline · Saved on phone · 3 waiting"
- A rare save error shows as a small non-blocking line in the same place with "Retry".
- Invoice scans taken offline are queued and sent when back online ("No connection. Your scan is saved and will send when you're back online.").
- First launch after sign-in shows a loading state while the first sync runs.

---

## 8. Invoice reading pipeline

1. **Capture** on the phone: VisionKit document scanner (multi-page, edge detection, flattening), the system photo picker (no photo permission needed), or a PDF (from Files, or shared into the app from Mail via a Share/Open-in handler). Compress pages (JPEG ~0.7, long edge ~2000 px), upload to Storage, create `invoice` with `status = queued`.
2. **First scan only:** before the first upload, show a one-screen notice: invoices are sent to an outside AI service (Anthropic's Claude) to be read; only the invoice is sent; a person always checks before stock or prices change; link to the privacy policy; **Continue** / **Not now**. Store that the user accepted.
3. **Ask for notification permission after the first invoice is sent** ("We'll tell you when it's ready"), not at first launch.
4. **Server (Edge Function)** sets `status = reading`, sends all pages to Claude with:
   - The supplier list and, for each, the learned matches (`invoice_match_memory`), the item list (name, unit, pack sizes, also-called names) for matching.
   - Instructions to return **JSON only** matching a schema: supplier name, invoice number, invoice date, total, prices incl./ex GST flag, and lines `[{raw_text, line_type, qty, pack_name, unit_price, matched_item_id|null, confidence, check_note|null, page, bbox|null}]`.
   - Validate the JSON server-side. On failure retry once, then `status = failed` with reason.
5. Server post-processing (deterministic, not AI): convert quantities with pack sizes (2 cartons × 10 kg = 20 kg); if prices include GST, divide by 1.1 and add the check note "Price shown incl. GST, divided by 1.1"; compute price change vs current price and flag changes above `price_alert_pct`; detect duplicates (same supplier + invoice number, or same supplier + date + total); set `status = ready`; send push "Invoice from Fresh Veg Co is ready to check". Typical time: up to a minute or two.
6. **Review** (always required) on the phone — see §10.6.
7. **Confirm N lines**: in one transaction, add `qty_in_item_unit` to that day's opening stock (as delivery records), clear matching Mark low flags, save learned matches for this supplier, and (Owner only) update prices + write `price_change` rows. **Save invoice only** keeps the record and changes nothing.
8. **Undo (Owner only)**: reverses a confirmed invoice: removes its quantities from opening stock and restores the old prices. Needs a confirmation sheet that names what will change.

Status values shown in the list: **Reading…**, **Ready to check**, **Confirmed**, **Saved only**, **Couldn't read** (with "Try a clearer, flatter photo").

---

## 9. Notifications

Only these four. Each can be turned off per person in Settings.

| Notification | Who | Text |
|---|---|---|
| Invoice ready | The person who scanned it | "Invoice from Fresh Veg Co is ready to check" |
| Order cut-off near (30 min before a supplier's cut-off, only if that supplier has items to order) | Everyone with it on | "Order for Fresh Veg Co closes at 4 pm · 5 items" |
| Prep issue raised | Owners | "Prep issue: Beef Pho stock · Equipment" |
| Closing count missing at night (e.g. 1:00 am, trading day not yet over) | Owners | "Closing count is missing for BOH · Mon 7 Dec" |

Tapping a notification deep-links to the right screen.

---

## 10. Screens

### Navigation

Tab bar (standard iOS 26 glass, neutral). **The tabs never change while the app is open.**

| Tab | SF Symbol (suggested) | Contents |
|---|---|---|
| **Count** | `checklist` | Opening / Closing switch at the top; invoices entry (Opening only); Owner day status line |
| **Order** | `cart` | Order list grouped by supplier |
| **Prep** | `list.bullet.clipboard` | Today's prep / Plan for tomorrow |
| **Kitchen** | `book.closed` | Recipes / Items switch at the top; Suppliers inside Items |
| **Cost** | `chart.bar` | **Owner only.** Staff see 4 tabs. |

**Settings** opens from a round person button at the top right of every main screen (Staff accounts sits inside Settings, Owner only). A search field is on every list screen and also searches "Also called" names.

**Owner day status line** at the top of the Count tab (Owner only): "Today: Opening ✓ · Closing ✗ · Invoices 2 · Prep 5/7 · Issues 1". Each part is tappable and opens its screen (Issues opens the open prep issues list).

**Section switch (FOH / BOH):** two large buttons near the top of Count, Prep, Recipes and Items ("FOH · Floor · Bar" / "BOH · Kitchen · Storeroom"). Remember the last section per user. Not shown on Order (shows both, each row tagged FOH or BOH) or Cost (covers both).

### 10.1 Sign in (`SignIn.dc.html`)
- LASEN app icon (large, rounded), "Stock Control".
- Email + password, **Sign in**, **Forgot password?** (sends reset email; show "We sent a reset link to …").
- States, shown as a calm message box above the button: wrong password; no connection ("Sign in needs a connection the first time"); account disabled ("This account can't open the app any more. Ask the owner if this is a mistake.").
- Footer: "No account? Ask the owner to add you." and Privacy policy.
- **Set your password** (opened from the invite email link via universal link): "Hi Linh. Mai added you to LASEN as Staff." Password + type it again, live rules ("At least 8 characters · Both match"), **Save and sign in**.
- **Demo restaurant marker**: when signed into the demo restaurant, a purple pill "DEMO RESTAURANT · NOT REAL DATA" sits at the top of every screen (and on Sign in when the demo account is used). Used for App Review and testing.

### 10.2 Closing count (`Main.dc.html`) — the most-used screen, optimise for speed
Top to bottom:
- Sync status (§7) left; person button right.
- Large title **Closing**, day button on the right ("Today · Mon 7 Dec"). Not-today banner when needed.
- Owner day status line (Owner only).
- Opening / Closing segmented control.
- FOH / BOH switch.
- Search field.
- Progress: "**BOH** · Counted 4 / 12" and a progress bar; on the right, "Minh is counting too" when someone else is active in this section.
- List grouped by category headers (small uppercase label with a section-colour dot). Each row:
  - Thumbnail 40 pt (item photo, or the first letter on a tinted square).
  - Name (16 pt semibold) and "Par 3 kg · Opening 2.5" (13 pt muted).
  - Stepper: **−** (44 × 44, soft blue), value box (58 × 44, value + unit, tap to open keypad), **+** (44 × 44, solid blue).
  - Under the row when counted: "Linh · 2 min ago" (or "Minh changed 2.5 → 2 · just now").
  - Count-check warning under the row (§6.4) with **It's right**.
- **Add item** (dashed button at the end of the list): sheet with Name, Unit, Category → adds the item with `is_new = true` ("It gets a New badge until the Owner adds par, supplier and price").
- **Not counted items · 3** (collapsible): rows with a **Mark low** pill; when marked it turns red "Low ✓" and the subtitle says "Marked low · on Order list".
- Floating main button above the tab bar: **Finish BOH closing** → review (§6.6).
- Empty state (no items in this section): "No items yet. Add items in Kitchen › Items." with a button.

**Keypad sheet** (opens when the value is tapped; this is custom, not the system keyboard, so it can have the extra keys):
- Header: "BOH · Frozen Ingredients", item name (22 pt bold), "Par 10 · Opening 6 kg · Now –", **Done**.
- Big display (40 pt) of the value being typed + unit, on a soft tinted background.
- **Pack row** for items with pack sizes: − / + to add whole packs, "2 × carton (10 kg)", and a sum line "2 carton + 3 kg = 23 kg".
- Row of 4: **¼ ½ ¾** (set the fraction on the whole number typed) and **Out** (red; sets 0 and moves on).
- 3 × 4 number pad: 1–9, decimal separator (region-aware), 0, ⌫.
- **Save · Next** (full width, 56 pt): saves and jumps to the **next uncounted item** in list order; after the last one, opens the Finish review.
- Stepper step: **0.5 for kg and L, 1 for everything else**. A − tap on an uncounted item starts from the expected value.

### 10.3 Opening count (`Opening.dc.html`)
Same as Closing, plus:
- **Today's invoices** card (Opening only): icon, "Today's invoices", "1 ready to check · 1 reading… · Scan a delivery", red badge with the number ready to check → opens §10.6.
- Prep banner when tasks are waiting today: "3 prep tasks waiting · Open Prep ›".
- Pre-filled rows (§6.2): dashed value box, muted number, source line in the section colour ("Pre-filled · Closing 3 + delivered 20 (Fresh Veg Co)"). Confirmed rows: solid box, ink number, "Minh · 7:40 am".
- Explanation strip with **Accept all**: "Pre-filled = last closing + today's delivery. Change only what's different."
- "Counted 2 / 8 · 6 pre-filled".

### 10.4 Order list (`Order.dc.html`)
- Header: "From closing · Mon 7 Dec" and **Send all**.
- Summary card: "**12** items to order · 3 not counted yet" and "Order qty = Par − closing stock. Marked-low items are added too."
- Search.
- One card per supplier (in supplier sort order, **No supplier** last):
  - Name, cut-off line with clock icon ("Order by 4:00 pm · closes in 25 min" in red when < 60 min; "Order by 2:00 pm · Mon–Sat"), "Takes orders by SMS".
  - **Copy** (copies the message, button changes to "Copied") and **Send**.
  - Rows: FOH/BOH tag, name, "On hand 0.25 / Par 1 kg · Used 0.25", and on the right "Order 0.75 kg" (section colour), **OK** (green), **—** (muted, no count yet) or **Low** (red, marked low, with **Clear**).
  - After sending: the cut-off line becomes "Sent 3:36 pm · Linh" in green, Send becomes "Sent ✓".
- **Send** opens a sheet with the message preview and **Open SMS** / **Open WhatsApp** / **Open Email** (per supplier channel) and **More… (Share)** (iOS share sheet fallback). Message format:
  ```
  Hi Fresh Veg Co, order for LASEN (Docklands), Tue 8 Dec:
  • Long red chilli – 0.75 kg
  • Onion – 2 kg
  • Cucumber – please send (running low)
  Thanks! – Linh
  ```
  Use `MFMessageComposeViewController`, `MFMailComposeViewController`, and the `whatsapp://send?phone=&text=` URL scheme; fall back to the share sheet.
- **Send all** walks through suppliers that have items, one sheet after another ("Send all · next: Harbour Drinks").
- Empty state: "Nothing to order. Everything is at par."

### 10.5 Prep (`Prep.dc.html`)
Segmented control: **Today's prep** / **Plan for tomorrow**. Rules in §6.8.
- Today's prep: "Today · Tue 8 Dec", "Done 3 / 7", progress bar, "Planned by Minh at closing · Mon 7 Dec". Task rows: 44 pt circle to tick, title "Beef Pho stock · 1.5 batch", "1 batch = 49 portion Beef stock". Tap opens the cook view. Swipe left (and a small row action) for **Skip…** and **Raise issue**. Skipped tasks show "Skipped · Not enough time before lunch".
- Skip sheet: reason text field, **Skip**.
- Raise issue sheet: three big type buttons, note field, "＋ Photo (optional)", "The Owner gets a notification and sees it in their day status." **Send**.
- Cook view (full screen): "COOK VIEW · BOH", recipe name, pill "× 1.5 batches → 73.5 portion Beef stock", notes, ingredients with **multiplied** quantities in large type (17–19 pt), **Mark done**. (Step-by-step instructions come later.)
- Plan for tomorrow: "Planning prep for **Tue 8 Dec**. Opening staff will see this as their to-do." then Suggested by par level, Recipes to prep (batch steppers), Other tasks, Made in-house, Ingredient check.
- Empty state (Today): "Nothing planned for today. Closing staff plan the next day's prep in Plan for tomorrow."

### 10.6 Today's invoices and review (`Invoices.dc.html`, `InvoiceReview.dc.html`)
**List:** back to Opening, "Today's invoices", "Deliveries for Tue 8 Dec. Nothing changes stock until a person checks and confirms." Grouped by delivery date. Row: page thumbnail with page count, supplier (or "New invoice" while reading), "5 lines · scanned by Linh 7:58 am", status badge. Big bottom button **Scan a delivery invoice** → action sheet: **Scan document (several pages)** / **Choose from Photos** / **Open a PDF invoice**.

**Duplicate warning** (alert, after reading): "This invoice looks already scanned (Mon 7 Dec · Harbour Drinks #HD-8812 · $96.20 [Owner only shows $])." **Open it** / **Scan anyway**.

**Review:**
- Nav: back, supplier name + "#FV-20419 · Tue 8 Dec · 3 pages", status on the right.
- **Pinned, zoomable invoice image** at the top (~200 pt tall, pinch to zoom, swipe for pages, "1 / 3"). Tapping a line card highlights that line on the image (use `bbox` when present).
- One card per line:
  - The original text in monospace ("CHIPS 3/8 CUT 2X10KG CTN ... 1 $42.00").
  - Matched item picker (searchable, also-called aware) or "— not matched —" in red. Learned matches are filled in already.
  - Quantity received in the item's unit (editable) and the conversion "2 cartons × 10 kg = 20 kg".
  - "Check · Quantity unclear / New item? / Price up 18% / Price shown incl. GST, divided by 1.1" chip when the AI or the rules flag it.
  - **Owner only:** "Now $8.20 → $9.00 /kg (+10%)", highlighted red when above the price-change threshold.
  - Unresolved product lines show **Match…** / **Add as new** / **Ignore**. Freight, tax and discount lines need nothing ("Freight · no item needed").
- Bottom glass bar: hint ("1 line needs a choice: match, add as new, or ignore" / "Adds quantities to Tue 8 Dec opening and updates 2 prices"), **Confirm 8 lines** (disabled until every product line is resolved), **Save invoice only**.
- Confirmed invoice: "Confirmed by Mai · 8:21 am · added to Tue 8 Dec opening", lines grouped FOH/BOH › category, pages zoomable, and (Owner) **Undo this invoice** → confirmation naming the effect: "This takes 4 items back out of Tue 8 Dec opening stock and puts back the old prices (Long red chilli $8.20, Onion $1.40)."
- Error states: unreadable page ("Try a clearer, flatter photo" + Scan again), nothing found, no connection (queued).

### 10.7 Recipes (`Recipes.dc.html`)
- Kitchen tab, Recipes / Items segmented control, FOH / BOH switch, search, add (+).
- List in owner order, drag handle to reorder (order is also used in Prep): name and "10 ingredients · 1 batch = 49 portion Beef stock", "(est.)" for estimated yields.
- Detail: section/category label, name, "1 batch makes **5 kg · Chilli paste**", notes, **How many can I make?** card (§6.7, highlighted with a blue border), ingredients table with "for 1 batch" and "for N batches" columns (red/green), "made by Chilli Paste" under sub-recipe ingredients, **+ Add ingredient**, **Delete recipe** (confirm).
- Edit mode: name, yield item picker + qty + estimate toggle, notes, ingredient rows (item, qty; swipe to remove).

### 10.8 Items (`Items.dc.html`)
- Kitchen tab, Items segment, FOH · 40 / BOH · 140 switch, **Suppliers** row (count), collapsible category cards ("Veggies · 24", "1 NEW" badge), **Reorder** button (drag categories and items), **+ Add item to Veggies**, **+ Add category**.
- Item row: drag handle, name (+ NEW badge), "kg · Par 1 · Fresh Veg Co", **Count stock** switch.
- Item detail sheet: photo (take or choose; optional), Name, Unit, Par level, Category, Supplier, Count stock; **Also called** chips (add/remove); **Pack sizes** ("1 box = 5 kg", add); **Delete item** (confirm). Saving a NEW item as Owner clears the badge.
- Deleting a category with items needs a clear warning naming how many items it holds and asking where to move them.
- **Suppliers** list: name, "SMS · cut-off 4:00 pm daily". Detail: name, contact, takes orders by (SMS/WhatsApp/email/phone), order cut-off time, day buttons M T W T F S S, "A reminder goes out 30 min before cut-off when there are items to order. 14 items use this supplier." (tap to see them). Add / edit / delete supplier.

### 10.9 Cost — Owner only (`Cost.dc.html`)
- Header: "Square synced 9:40 pm", date range picker ("Week to date ▾"), horizontal chips: **Food cost · Prices · Price updates · Expected vs actual · Menu links**.
- **Food cost:** big number "$6,284.50", "**30.8%** of sales ($20,404 ex GST)", daily bar chart (Swift Charts; selected day in app blue, days over the target in red; tap a day), breakdown rows (Kitchen BOH, Bar/FOH, Packaging, Total incl. packaging, each $ and %), warnings card, "Usage × price · highest first" list ("BOH · 41 kg × $14.20", value; negative usage in red). Manual "Sales today (ex GST)" entry when Square is not connected.
- **Prices:** items grouped by section › category with editable "price per unit"; calculated (from recipe) prices shown greyed italic; missing prices shown as a red dashed "No price".
- **Price updates:** "What went up this week" (sorted by $ added to food cost this week: "Beef Brisket · Southside Meats · +6% · +$42 this week"), then recent price changes from invoices grouped by invoice (tap to see old → new per item).
- **Expected vs actual:** explainer line, rows "Beef Brisket · expected 8.2 kg · actual 9.6 kg · +1.4 kg · $20", sorted by $; link to Menu links for unlinked items.
- **Menu links:** "6 menu items not linked" banner; Square menu items and modifiers with their linked dish recipe ("Roasted Chicken Vermi → Roasted Chicken Vermi (dish)"), unlinked first; tap to pick a recipe.

### 10.10 Settings (`Settings.dc.html`)
- Profile card: initial, name, email, role badge.
- **Restaurant · Owner only:** Staff accounts (count), Trading day starts at (4:00 am), Price-change alert above (5%), Shared device mode (switch, with the note "Staff unlock this phone with their 4-digit PIN. Locks after 3 minutes.").
- **Square · Owner only:** status ("Square connected · Last sync 9:40 pm" / "Square not connected"), Location picker ("LA'SEN · Docklands"), **Connect Square** / **Disconnect** (OAuth via the server). Note: "Sales come in ex GST for food cost % and Expected vs actual."
- **Notifications:** switches for the person's notifications (§9; Owner-only ones only for Owners).
- **Account:** My PIN (shared phones), Change password, Privacy policy, Sign out.
- **Delete my account** (every user, required by Apple): full-screen sheet: "Your sign-in, email and PIN are deleted… Your past counts, deliveries and prep ticks stay as restaurant records, shown as 'Former staff'." Password to confirm, red **Delete my account**, then "Account deleted on Mon 7 Dec at 9:52 pm." The **last Owner** sees the button disabled with "You are the only Owner. Make someone else an Owner first."
- App version at the bottom.

### 10.11 Staff accounts — Owner only (`Staff.dc.html`)
- "Who can sign in to the app. Not a roster." List sorted Owners first: initial, name, email, role, status (**Active** green, **Invited** blue, **Removed** grey and faded).
- **Add staff** sheet: Name, Email, Staff/Owner segmented → **Send invite** → toast "Invite sent to quang.v@gmail.com".
- Person detail: change role, **Resend invite** (if invited), **Send password reset email**, **Remove access** → action sheet "They will be signed out and can't open the app any more. Their past counts and prep ticks stay." Removed people show **Restore access**. Your own row: role and Remove disabled with the reason "You can't remove yourself, and there must always be at least one Owner."
- Removing access must revoke sessions on the server immediately.

### 10.12 Shared device mode (`SharedPIN.dc.html`)
- Turned on by the Owner on a specific device (a kitchen phone or iPad). The device stays signed in as a restaurant device account.
- Lock screen: "Kitchen phone · shared", "Who's counting?", "Type your 4-digit PIN", 4 dots, round keypad (78 pt keys), "PIN not found. Try again." on error, "Locks after 3 minutes of no use." **PIN only, no name list.**
- Unlocked: a small pill at the top of every screen "**L** Counting as **Linh** · Switch" and "Locks in 2:41". Every change is recorded as that person. Auto-lock after 3 minutes without a tap.
- Cost, Staff accounts and owner settings are never shown on a shared device, even for an Owner's PIN.
- PINs are set by each person in Settings › My PIN; store only a salted hash; rate-limit attempts.

---

## 11. Design system

### Colour tokens (light / dark)

| Token | Light | Dark | Use |
|---|---|---|---|
| `bg` | `#EEF1EC` | `#151C1A` | App background (soft green-grey) |
| `surface` | `#FFFFFF` | `#1F2826` | Cards, rows, sheets |
| `ink` | `#1E2B28` | `#E8EFEC` | Main text |
| `muted` | `#56635F` | `#9AA8A3` | Secondary text |
| `line` | `#D9DFD8` | `#2F3A37` | Separators, borders |
| `fill` | `#E3E8E1` | `#2A3532` | Segmented control tracks, neutral chips, search field |
| **`app`** | **`#004AAD`** | **`#7FA8F0`** | **LASEN blue** (from the logo): selected tab, links, **every button and stepper** |
| `appSoft` | `#DCE6F5` | `#1B2A44` | Soft button backgrounds (− stepper, ¼ ½ ¾ keys) |
| `onApp` | `#FFFFFF` | `#0B1A33` | Text/icons on `app` |
| `section` | `#2A6787` | `#6BB3D3` | Section marker colour, **same for FOH and BOH**: section switch, category dots, progress bar, FOH/BOH tags, item letter tiles |
| `sectionSoft` | `#DCEBF2` | `#1E3440` | Section tints (keypad display, tiles) |
| `bad` | `#B3402F` | `#E58A78` | Shortfalls, delete, warnings, Out |
| `badSoft` | `#F7E1DC` | `#3E231E` | Warning backgrounds |
| `ok` | `#2B7656` | `#6FCB9F` | OK, done, enough stock, switches on |
| `okSoft` | `#DDEFE5` | `#1C3529` | Success backgrounds |
| `demo` | `#5B3FA8` | `#5B3FA8` | Demo restaurant marker |

Put these in an Asset Catalog colour set (with dark variants) and a `Color` extension (`Color.appBlue`, `Color.section`, …). Keep FOH and BOH as separate tokens in code (`sectionFOH`, `sectionBOH`) that currently hold the same value, so they can be split again later without touching screens.

Rules:
- Top bar and tab bar stay **neutral system glass**. The selected tab uses `app`.
- The section colour always appears **with the word "FOH" or "BOH"** nearby.
- Use one strong colour per area; never colour alone to mean something (pair with a word or icon).
- Text must pass WCAG AA (4.5:1) in both modes.

### Type (SF Pro, Dynamic Type text styles)

| Use | Size / weight | SwiftUI |
|---|---|---|
| Screen title | 34 bold | `.largeTitle.bold()` |
| Sheet / detail title | 22–30 bold | `.title2.bold()` / `.title.bold()` |
| Row title, buttons | 16–17 semibold | `.headline` / `.body.weight(.semibold)` |
| Body | 16 | `.body` (callout where 16 is needed) |
| Secondary line | 13 | `.footnote` |
| Section header | 13 semibold uppercase, tracking 0.4 | `.footnote.weight(.semibold)` + `.textCase(.uppercase)` |
| Keypad display | 40 bold | custom, scales with Dynamic Type |
| Numbers | always `.monospacedDigit()` | |

The LASEN logo is used only as the app icon and on Sign in. No custom fonts.

### Spacing and shape
- Screen side margin 16 pt. Card padding 12–14 pt. Gap between cards 8–18 pt.
- Corner radius: cards 16–18, rows inside cards 0 with 1 pt separators, buttons 12 (small) / full capsule (main), sheets 28 (top corners).
- **Tap targets ≥ 44 × 44 pt**; steppers 44 × 44; keypad keys 46–50 pt tall; main buttons 54–58 pt tall, full width, in thumb reach at the bottom.

### Components to build once and reuse
`SectionSwitch`, `QuantityStepper`, `CountRow`, `CountCheckBanner`, `KeypadSheet` (+ pack row), `CategoryHeader`, `ProgressHeader`, `SyncStatusView`, `MainButton` (capsule), `StatusBadge` (Reading…, Ready to check, Confirmed, Saved only, Couldn't read, NEW, DEMO), `WhoWhenLabel` ("Linh · 2 min ago"), `SupplierOrderCard`, `PrepTaskRow`, `InvoiceLineCard`, `EmptyStateView`, `OwnerDayStatusLine`, `PersonButton`.

### App icon
`design-reference/lasen-icon-2000.png` (white LASEN wordmark on #004AAD, square). Generate the icon set from it; iOS applies the rounded mask. Don't add a border or gloss.

---

## 12. Interactions, haptics and motion

- **Stepper:** − / + step 0.5 (kg, L) or 1 (others); press and hold repeats; light impact haptic per step. Never below 0.
- **Keypad:** see §10.2. Selection haptic on keys; success haptic on Save · Next.
- **Swipe actions:** Count rows (Mark low for not-counted; Clear value), Prep tasks (Skip, Raise issue), Order low rows (Clear), Items/Recipes/Suppliers (Delete, red, with confirmation).
- **Context menus** on rows: the same actions as swipe, plus "Open item".
- **Pull to refresh** on lists: triggers a sync.
- **Haptics:** success on save/finish/confirm, warning when a count check appears, error when a save fails.
- Done prep tasks animate to the bottom and fade to 55% opacity.
- Saving is silent: no toasts for routine saves. Use short toasts only for actions with an effect outside the screen ("Invite sent to …", "Copied").
- Delete confirmations use iOS action sheets with the red destructive button and a sentence naming the effect.

---

## 13. States for every main screen

- **Loading** (first sync): skeleton rows, not a spinner on a blank screen.
- **Offline:** fully usable; sync status shows "Offline · Saved on phone · N waiting".
- **Empty:** a short sentence and one button to the place that fixes it (no items → Items; no recipes → Add recipe; nothing to order → "Everything is at par"; nothing planned → Plan for tomorrow).
- **Error saving:** small inline line with Retry; never a blocking alert.
- **Delete confirmations:** as in §12.

---

## 14. App Store and privacy requirements

- In-app **account deletion** for every user (§10.10).
- **First-scan notice** that invoices go to an outside AI (§8).
- Permissions: **camera only** (document scanner and item photos). Usage string: "Take photos of delivery invoices and items." Photos are picked with the system photo picker (no permission). No location, no contacts.
- Notification permission requested after the first invoice is sent, with a short explanation.
- Privacy policy link on Sign in, in Settings and on the AI notice. Privacy nutrition label: email, name, user content (photos, invoices), usage data for app functionality only, no tracking.
- A separate **demo restaurant** with realistic fake data and a demo login for App Review; clearly marked (§10.1).

---

## 15. Build milestones

1. **Foundation** — project setup, design tokens and shared components (§11), auth (sign in, forgot password, set password via invite link), roles and permission helper, tab bar and navigation shell, local store + sync engine + sync status, demo restaurant seed data (§17).
2. **Items, categories, suppliers** — Kitchen › Items and Suppliers with reorder, item detail (photo, also called, pack sizes).
3. **Counting** — Opening and Closing with stepper, keypad, packs, count checks, who/when, Realtime updates from others, Mark low, Add item, Finish review, trading day logic, pre-fill and Accept all.
4. **Order list** — grouped by supplier, cut-offs, Send / Copy / Send all, cut-off reminder notifications.
5. **Recipes and Prep** — recipes CRUD, How many can I make, Plan for tomorrow (suggestions, made in-house, ingredient check, sub-recipe ordering), Today's prep, cook view, skip, raise issue, Owner issues list.
6. **Invoices** — capture (scanner, photos, PDF, share-in), first-scan notice, upload queue, server reading with Claude, ready notification, review with pinned image, confirm / save only / duplicate / undo, learned matches.
7. **Owner** — Cost tab (food cost, prices, price updates, expected vs actual, menu links), Square OAuth and daily sync, manual sales fallback, Owner day status line, missing-closing notification.
8. **Accounts and devices** — Staff accounts (invite, roles, remove/restore), Settings, My PIN, Shared device mode, Delete my account.
9. **Polish for testing** — empty/loading/error states everywhere, dark mode pass, Dynamic Type pass, haptics, VoiceOver labels on icon-only buttons, TestFlight build.

Write unit tests for the pure rules: trading day assignment (§6.1), pre-fill (§6.2), order qty (§6.3), every count-check rule and its order (§6.4), pack conversion, how-many-can-I-make (§6.7), prep suggestions and topological ordering (§6.8), food cost and usage (§6.9), GST division and price-change % (§8).

---

## 16. What's in `design-reference/`

The prototype was built as HTML artboards. Open the `.dc.html` files in a text editor to read layout, wording and example data (they need the design tool's runtime to render, so don't expect them to open in a browser). `theme.css` holds the colour tokens as CSS variables.

| File | Screen |
|---|---|
| `System.dc.html` | Navigation proposal, colour tokens, type, components, interactions |
| `TabBar.dc.html` | Tab bar (4 or 5 tabs) |
| `SignIn.dc.html` | Sign in, error states, Set your password, demo marker |
| `Main.dc.html` | **Closing count** with keypad, packs, checks, add item, Finish review, done screen |
| `Opening.dc.html` | Opening count with pre-fill, Accept all, invoices card, prep banner |
| `SharedPIN.dc.html` | Shared device PIN lock and "Counting as" marker |
| `Order.dc.html` | Order list, send sheet, Send all |
| `Prep.dc.html` | Today's prep, Plan for tomorrow, skip, raise issue, cook view |
| `Invoices.dc.html` | Invoice list, scan options, AI notice, scanner, ready notification, duplicate |
| `InvoiceReview.dc.html` | Review with pinned image, line resolution, confirm, undo |
| `Recipes.dc.html` | Recipes list, recipe detail, How many can I make |
| `Items.dc.html` | Items setup, item detail, suppliers list and detail |
| `Cost.dc.html` | Food cost, Prices, Price updates, Expected vs actual, Menu links |
| `Settings.dc.html` | Settings, Square, notifications, delete account |
| `Staff.dc.html` | Staff accounts, add staff, person detail, remove access |
| `lasen-icon-2000.png` | App icon source |

The `*Dark.dc.html` files only re-show a screen in dark mode and are not included.

Prototype simplifications to **not** copy: in the prototype, some buttons are placeholders (e.g. "Match…" adds a new item instead of opening a picker; some rows in Settings don't open anything). Build them properly per this spec.

---

## 17. Example / seed data (demo restaurant)

Use invented supplier names and prices (AUD, ex GST).

**Suppliers:** Fresh Veg Co (SMS, 4:00 pm daily), Southside Meats (WhatsApp, 2:00 pm Mon–Sat), Harbour Drinks (email, 4:00 pm Mon & Thu), Saigon Pantry (phone, 4:00 pm daily).

**BOH categories:** Meat, Veggies, Sauce, Dry Ingredients, Frozen Ingredients, Soup base.
**FOH categories:** Soft Drink, Milk & Cream, Syrup, Powder Ingredients, Packaging.

**BOH items:** Beef Brisket (kg, not counted), Chicken Marryland (kg, not counted), Crispy Pork (kg), Chilli paste (kg), Hoisin Peanut sauce (kg), Annatto oil (L), Fried Shallots (kg, also called "hành phi"), Crushed Peanut (kg, "đậu phộng"), Chips (kg, carton = 10 kg), Frozen Dough (pcs), Frozen Pate (kg), Long red chilli (kg, "ớt", box = 5 kg), Onion (kg, "hành", bag = 10 kg), Cucumber (kg, not counted), Beef stock (portion), Chicken Pho stock (portion).

**FOH items:** Pepsi (can, par 10, tray = 24), Pepsi Max (can, par 10, tray = 24), Lemonade (can, par 5), Coconut Water (bottle, par 2), Condensed Milk (can, par 2), Full-cream Milk (bottle, par 1), Milklab Oatmilk (bottle, par 2, case = 6), Coffee ground (kg, par 2), Matcha powder (kg, par 2), Calamansi syrup (bottle, par 1), Napkins (pack, par 2), Burger Box (sleeve, par 1), Cling wrap (roll, par 0.5).

**Recipes:** Beef Pho stock (10 ingredients → 49 portion Beef stock: Beef bones 10 kg, Beef Brisket 3 kg, Onion 2 kg, Ginger 0.4 kg, Star anise 0.03 kg, Cinnamon 0.02 kg, Rock sugar 0.2 kg, Fish sauce 0.3 L, Salt 0.1 kg, Water 40 L), Chicken Pho stock (11 ingredients → 49 portion), Chilli Paste (9 ingredients → 5 kg: Long red chilli 2 kg, Garlic 0.5 kg, Shallot 0.5 kg, Annatto oil 0.3 L, Lemongrass 0.4 kg, Sugar 0.3 kg, Fish sauce 0.2 L, Salt 0.05 kg, Vegetable oil 1 L), BBH Master Paste (12 ingredients → 2 kg, uses Chilli Paste), Cooked Rice (→ 6 kg, estimated yield), Coffee Base (FOH), Black coffee (FOH).

**People (demo):** Mai Nguyen (Owner), Linh, Minh, Thảo (Staff, active), Khoa (Staff, invited), Hùng (Staff, removed).

---

## 18. Out of scope for this MVP

Staff roster / scheduling; Manager role (design for it, don't build it); selling prices and per-dish margins; counting by storage area; Xero; in-app supplier ordering or payment; barcode scanning; voice counting; Bluetooth scales; points/gamification; translated screens; owner approval of orders before sending; Android, web, iPad-specific layouts; public sign-up; step-by-step cooking instructions.

---

## 19. Open questions (ask the owner; defaults in brackets)

- Can Staff edit Items, Recipes and Suppliers in the MVP? **[Yes, behind `canEditItems` so it can be locked later]**
- One Order list for FOH and BOH? **[Yes, each row tagged FOH or BOH]**
- Time of the "closing count missing" notification? **[1:00 am]**
- Food cost target for highlighting days in red? **[31% of sales, Owner setting later]**
- Which categories count as Packaging for food cost? **[Owner marks categories; default: FOH › Packaging]**
- Backend and local store choice (§2). **[Supabase + SwiftData/GRDB]**
