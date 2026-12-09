# LASEN Stock Control — iOS App Design Brief

**For:** Claude Design
**Asked for:** screen designs and a small design system for a native iPhone app. Engineering builds it afterwards in SwiftUI.
**Date:** 2026-12-07

---

## 1. The product in one paragraph

LASEN is a Vietnamese restaurant in Melbourne, Australia. Staff use this app on their own iPhones to count stock at opening and closing, see what to order, plan and tick off prep, and record deliveries by photographing supplier invoices. The owner also uses it to see the daily food cost. A working web version exists today. This brief is for its replacement: a **native iOS app** with a cloud database and proper logins. The features stay the same; the design should feel like a polished iPhone app, not a web page.

## 2. Who uses it, and where

| Role | Who | What they can see and do |
|---|---|---|
| **Staff** | Kitchen (BOH) and floor/bar (FOH) staff, roughly 5–15 people | Opening and closing counts, Order list, Prep, Recipes, Items, delivery invoices (quantities only). **They never see prices, costs or sales.** |
| **Owner** | The restaurant owner, one or two people | Everything staff see, **plus** the Cost section (daily food cost, prices, invoice price updates, sales entry) and **Staff accounts** (add and remove staff, change roles). |

No Manager role for now. It may come later, so don't design anything that makes a third role hard to add.

**Where the app is used:**
- In a busy kitchen, cool room and storeroom, often one-handed, sometimes with wet or gloved hands. **Large tap targets, number entry that's quick to use, high contrast.**
- At closing time, when staff are tired and want to finish fast. The counting screens are the most-used part of the app and matter most.
- Wi-Fi in the cool room and storeroom can be weak. The app works offline and syncs later, so the design needs a calm **offline / syncing / synced** indicator. It shouldn't be alarming.
- Staff are mostly Vietnamese speakers, but **all UI text must be in English**. Use short, plain words: many readers have English as a second language.

## 3. Platform and constraints

- **iPhone first** (iOS 26+, so the app uses the current Liquid Glass look only), portrait. iPad isn't required; a stretched iPhone layout is enough.
- Native iOS patterns: tab bar, navigation stacks, sheets, swipe actions, context menus, pull to refresh where it makes sense, system keyboard types (decimal pad for quantities).
- **Light and dark mode** both required. The app follows the phone's own setting; there is no in-app theme switch.
- Dynamic Type should not break layouts (at least up to the largest standard size).
- Haptic feedback on +/− steppers, on saving and on errors.
- **Push notifications** are used for a few things only: an invoice has finished reading, a supplier's order cut-off is near, a prep issue was raised (Owner), and the closing count is missing at night (Owner). Ask for notification permission at a moment that explains why (e.g. after the first invoice scan), not at first launch.
- **Shared device mode:** a phone or iPad that stays in the kitchen can be switched to shared mode by the Owner. Staff then identify themselves with a **personal 4-digit PIN only** (no name list). Design: the PIN screen, a small "Counting as Linh · Switch" marker, and auto-lock after a few minutes of no use. An iPad here can use the stretched iPhone layout.
- Permissions: camera only. Photos are picked with Apple's photo picker, which needs no permission.
- No Android, no web version.

## 4. Visual identity (starting point; you may refine)

The current web app has these tokens. Keep the idea, and refine the exact values if you have a better palette:

| Token | Light | Dark | Use |
|---|---|---|---|
| Background | `#EEF1EC` | `#151C1A` | App background (soft green-grey) |
| Surface | `#FFFFFF` | `#1F2826` | Cards, rows |
| Ink | `#1E2B28` | `#E8EFEC` | Main text |
| Muted | `#66736F` | `#9AA8A3` | Secondary text |
| Line | `#D9DFD8` | `#2F3A37` | Borders, separators |
| **FOH accent** | `#2F6F8F` (blue) | `#6BB3D3` | Everything in the FOH section |
| FOH soft | `#DCEBF2` | `#1E3440` | FOH tinted backgrounds |
| **BOH accent** | `#A8651A` (amber) | `#E0A15A` | Everything in the BOH section |
| BOH soft | `#F4E5CE` | `#3A2C1A` | BOH tinted backgrounds |
| Bad / short | `#B3402F` | `#E58A78` | Shortfalls, delete, warnings |
| OK | `#2E7D5B` | `#6FCB9F` | "OK", done, enough stock |

- **Font:** the iPhone's system font (**SF Pro**), with Dynamic Type. Be Vietnam Pro may be kept for the LASEN logo/wordmark only. Numbers should be tabular, so columns line up.
- **Words:** one fixed word per idea, used everywhere: Opening, Closing, Par, Order, Batch, Prep, Delivery, Supplier, Mark low. Numbers follow the phone's region (decimal comma on phones set to e.g. Vietnam).
- **Tap targets:** big (at least 44 pt, larger for steppers), with the main actions in thumb reach at the bottom of the screen.
- **The key visual idea:** the app has two sections, **FOH** (Floor · Bar) and **BOH** (Kitchen · Storeroom). The selected section's colour (blue or amber) appears **in the content**: the FOH/BOH switch, section headers, stepper buttons, progress bars and the main button, always together with the word "FOH" or "BOH". The **top bar and tab bar stay neutral** (standard iOS 26 glass); the selected tab uses one fixed app colour that doesn't change with the section. A light FOH/BOH tint on the list background is welcome if it stays readable.
- Tone: calm, practical, friendly, no clutter. It's a work tool, not a consumer app.

## 5. Core concepts the design must express

- **Section:** FOH or BOH. A switch near the top of most screens. Not shown on Cost (which covers both).
- **Category:** groups of items inside a section (e.g. BOH: Meat, Veggies, Sauce, Dry Ingredients, Frozen Ingredients, Soup base; FOH: Soft Drink, Milk & Cream, Syrup, Powder Ingredients, Packaging). The owner orders categories and items; that order is used everywhere.
- **Item:** name, unit (kg, L, pcs, can, bottle, pack, roll, sleeve, portion…), **par level** (the target amount to have on hand), a **"Count stock"** switch, an optional **photo** (small thumbnail so staff recognise it), optional **"Also called"** names (what staff actually say, e.g. "ớt" for Long red chilli; used by search and invoice matching, screens stay in English), and optional **pack sizes** (e.g. 1 carton = 10 kg, 1 tray = 24 cans).
  - Counted items get a number at open and close.
  - **Not-counted items** (e.g. fresh meat, veggies) are never counted. Staff just tap **"Mark low"** when running out, and they go on the Order list.
- **Supplier:** each item has one supplier (name, and how they take orders: SMS, WhatsApp, email or phone), plus an **order cut-off** (default **4:00 pm every day**; the Owner can change the time and the days per supplier). Items can be left without a supplier.
- **Who and when:** every count, delivery, prep tick and edit records who did it and when, shown quietly (e.g. "Linh · 2 min ago").
- **Date (trading day):** every count belongs to a trading day, not the calendar day. The trading day changes at **4:00 am**, so a closing count done at 12:20 am Tuesday is Monday's closing. Screens always name the day, e.g. "Closing · Mon 7 Dec". Staff can pick another day (e.g. to fix yesterday's closing). Make it obvious when the screen isn't showing the current trading day.
- **Opening stock** is pre-filled automatically: yesterday's closing count plus anything delivered today. Staff only correct what's different. The design should show the difference between "pre-filled" and "confirmed by a person".
- **Order quantity** = par − closing count.
- **Recipe:** a batch recipe (e.g. "Beef Pho stock"): ingredients with quantities, and what 1 batch makes (e.g. 49 portions of Beef stock). Recipes can feed other recipes (a sauce used in another dish).
- **Prep:** closing staff plan tomorrow's batches; opening staff tick them off.

Scale today: about **180 items** (140 BOH, 40 FOH), about **40 recipes**, 11 categories. Lists must stay fast to scan and search at that size.

## 6. Screens

The current web app has 7 bottom tabs: Open, Close, Order, Prep, Recipes, Items, Cost (Owner only). That's too many for an iOS tab bar (max 5). **Please propose the navigation.** One possible grouping, as a starting point only:

- **Count** (Opening / Closing switch inside)
- **Order**
- **Prep**
- **Kitchen book** or **Manage** (Recipes + Items)
- **Cost** (Owner only; staff see 4 tabs)

At most 5 tabs; the tabs never change while the app is open. A search field is needed on every list screen (it also searches "Also called" names).

**Owner home status:** somewhere the Owner sees first, a one-line day status: "Today: Opening ✓ · Closing ✗ · Invoices 2 · Prep 5/7 · Issues 1".

**Saving:** every tap is saved on the phone straight away, and reopening the app returns to the same screen and item. Status is shown calmly in place ("Saved on phone · 3 waiting to sync"), not with pop-ups.

### 6.1 Sign in
- Email + password. "Forgot password?" sends a reset email.
- **No sign-up screen**: the owner adds staff in the app (6.11). A new staff member gets an invite email, sets their password from the link, then signs in. Design the "Set your password" step too.
- Show the restaurant name/logo area (LASEN) and the app name "Stock Control".
- States: wrong password, no connection, account disabled.

### 6.2 Opening count
- Header: date (Today / another date), FOH/BOH switch, search.
- Progress: "Counted 34 / 52" with a progress bar.
- List grouped by category headers. Each row: item photo thumbnail (if any), item name, "Par 2 kg", and a **stepper** (− [value] +) plus the unit. Tapping the value opens a keypad. Values can be decimals (0.25, 1.5).
- **Fast entry:** big − / +, quick **¼ ½ ¾** buttons, a one-tap **Out** (= 0), and a **Next** key that saves and jumps to the next item.
- **Packs:** for items with pack sizes, staff can enter "2 cartons + 3 kg"; the app shows the total in the item's unit.
- **Who counted:** each counted row shows "Linh · 2 min ago". If two people count at the same time, each sees the other's numbers appear; a value is never overwritten silently (show who changed it).
- **Count check (fixed rules, no AI):** when a number looks wrong, the row shows a short warning and one tap confirms it. The rules, using *expected* = the pre-filled opening (for Opening) or that day's opening (for Closing):
  1. Count is 0 but expected is more than 0 → "Out? Expected 3 kg".
  2. Count is more than twice the expected amount (and at least 1 unit more) → "Much more than expected (3 kg). Typo?"
  3. Opening count is less than half the pre-filled amount → "Less than half of last closing".
  4. Closing count is higher than that day's opening (stock went up with no delivery) → "Higher than opening. Missing invoice?"
  No check when there's no expected amount.
- **Add item** while counting (anyone): name, unit, category. New items are marked "New" for the Owner to check (par, supplier, price).
- **Finish count:** a short review screen listing items not counted yet, with **Count as 0**, **Skip** or **Go back** for each (and for all). Nothing is set to 0 unless someone chooses it.
- Pre-filled values (from yesterday's closing + delivery) look different from values a person has confirmed. A one-tap way to accept all pre-filled values is needed.
- A clear entry point to **"Today's invoices"** (6.6). This lives on the Opening screen only.
- A banner when prep tasks are waiting for today: "3 prep tasks waiting · open Prep".
- At the bottom: the **Not counted items** list (collapsible). Each row has a "Mark low" toggle, and marked items are shown as low.
- Empty state: no items yet → point to Items.

### 6.3 Closing count
- Same as Opening, without the pre-fill and invoices. This is the most-used screen, so optimise for speed: move through the list quickly, enter a number, next.
- Consider a "focus mode" or quick next-item flow for counting.

### 6.4 Order list
- Summary: "**12** items to order · 3 not counted yet". Note: "Order qty = Par − closing stock".
- Rows grouped by **supplier**, then category: name, "On hand 1 / Par 4 kg · Used 2", and on the right **"Order 3 kg"** (accent colour) or **OK** (green) or **—** (no closing count yet).
- Section "Marked low (not counted)": items staff marked low, each with a "Clear" action.
- Each supplier group shows its cut-off ("Order by 4:00 pm"). A **reminder notification** goes out 30 minutes before a supplier's cut-off when that supplier has items to order: "Order for Fresh Veg Co closes at 4 pm · 5 items".
- **One order per supplier:** each supplier group has its own **Send** button (opens SMS, WhatsApp or email with the list already written, the iOS share sheet as fallback) and **Copy** (for pasting into Ordermentum). A **Send all** button goes through the suppliers one by one. Items without a supplier are listed last under "No supplier".

### 6.5 Prep
Two modes, switched with a segmented control:

**Plan for tomorrow** (used by closing staff)
- "Planning prep for Tue 8 Dec. Opening staff will see this as their to-do."
- **Suggested by par level**: recipes whose output is below par, with "Make 1.5 batch" and an **Add** button, plus "Add all suggestions".
- **Recipes to prep**: every recipe with a batch stepper (− [batches] +) and "1 batch = 49 portion Beef stock".
- **Other tasks**: free-text custom tasks (e.g. "Defrost beef brisket"), with an add field and remove.
- **Made in-house** check: sub-recipe outputs needed by the plan, e.g. "Need 3 kg · Have 1 kg · Made by Chilli Paste → Make 0.4 batch [Add to plan]".
- **Order of tasks:** sauces, stocks and other sub-recipes are listed before the dishes that use them, with a switch to show or hide them.
- **Ingredient check**: every raw ingredient the plan needs, e.g. "Need 2 kg · Have 0.5 kg → Short 1.5 kg" (red), "OK" (green) or "No count" (muted).

**Today's prep** (used by opening staff)
- Checklist of today's tasks with progress "Done 3 / 7". Each task shows its batches, "1 batch = …", and the recipe note. Tapping ticks it done (records who and when); done items move to the bottom and fade.
- **Skip** a task with a reason ("No brisket delivered"); skipped tasks show the reason.
- **Raise issue** on a task: choose a type (Out of an ingredient / Equipment / Other), a short note and an optional photo. The Owner gets a notification and sees open issues in their day status, and can mark them **Resolved**.
- Opening a task shows the recipe with **quantities already multiplied by the planned batches** (cook view). Step-by-step instructions come later.
- The same ingredient check underneath.
- Empty state: "Nothing planned for today. Closing staff plan the next day's prep in Plan for tomorrow."

### 6.6 Today's invoices (deliveries)
Opened from the Opening count. This feature is a key feature to design well.
1. **Scan:** use Apple's document scanner (finds the page edges, flattens it, and takes **several pages** for one invoice), pick a photo from Photos, or open a **PDF invoice** (e.g. shared from Mail into the app). **The first time**, a one-screen notice explains that invoices are sent to an outside AI (Anthropic's Claude) to be read, with a link to the privacy policy and a Continue button.
2. **Reading happens in the background.** After "Send", the staff member can leave the screen and keep working; the invoice appears in the list as **Reading…**. When it's done, they get a notification: "Invoice from Fresh Veg Co is ready to check". It can take up to a minute or two. Nothing changes stock until a person confirms.
3. **Review** (always required): the **invoice image sits next to the lines** (split view or a pinned, zoomable image at the top; tapping a line highlights where it is on the page when possible). One row per invoice line:
   - The original invoice text (e.g. "BEEF BRISKET 2 x 10KG CTN").
   - A matched item picker (or "— not matched —"). Matches the app learned from earlier invoices of the same supplier are filled in already.
   - Quantity received, converted to the item's unit using its pack sizes (e.g. 2 cartons × 10 kg = 20 kg). Editable.
   - A short **"Check" note** when the AI is unsure: "Quantity unclear", "New item?", "Price up 18%", "Price shown incl. GST, divided by 1.1".
   - **Owner only:** price per unit, the current price and % change (e.g. "Now $14.20 → $15.00 (+6%)"). Changes above the store-wide **price-change threshold** (default **5%**, set in Settings) are highlighted.
   - Each product line must be **matched**, **added as a new item**, or **ignored** before Confirm. Freight, tax and discount lines don't need this.
4. **Actions:** **"Confirm 8 lines"** (adds quantities to that day's opening stock; for the owner, also updates prices) and **"Save invoice only"** (keeps a record, changes nothing).
5. **Duplicate warning:** if the same supplier, invoice number or date and total was already saved: "This invoice looks already scanned (Mon 7 Dec). Open it / Scan anyway".
6. **Saved invoices** list, grouped by delivery date, with a status: **Reading…**, **Ready to check**, **Confirmed**, **Saved only**, **Couldn't read**. Supplier, number of lines, page count. Tapping a confirmed one shows the items grouped FOH/BOH › category, who confirmed it, and the pages (zoomable).
7. **Undo (Owner only):** a confirmed invoice can be undone, which takes its quantities back out of opening stock and restores the old prices. Needs a clear confirmation.
- Error states: unreadable page ("Try a clearer, flatter photo"), no connection (the scan waits and sends when back online), nothing found.

### 6.7 Recipes
- List of recipes for the section, in the owner's order. Searchable.
- Recipe detail / edit:
  - Name.
  - "1 batch makes": item picker + quantity (e.g. 49 × Beef stock, portion). An "(est.)" marker when the yield is estimated.
  - Notes (cook time, water, tips).
  - Ingredients for 1 batch: item + quantity + unit; add, edit quantity, remove. If an ingredient is itself made by another recipe, show "made by Chilli Paste".
  - Delete recipe (with confirmation).
  - **"How many can I make?"**: shows how many batches current stock allows and which ingredient runs out first ("2.5 batches · limited by Beef Brisket"). Staff can also type an amount of one ingredient ("I have 3.2 kg Beef Brisket") and see the batches it makes and how much of each other ingredient that needs.
- Add recipe. Reorder recipes (this order is also used in Prep).

### 6.8 Items (setup screen)
- Categories for the section as collapsible groups, showing the item count.
- Inside each category, item rows with inline editing: name, unit, par, **supplier**, **Count stock** switch, category picker, delete.
- Item detail adds: **photo** (take or choose; optional), **Also called** names, and **pack sizes** (e.g. carton = 10 kg).
- Items added during a count show a "New" badge until the Owner reviews them.
- **Suppliers** list (reached from Items): add, edit and remove suppliers (name, contact, how they take orders, **order cut-off time and days**, default 4:00 pm daily), and see each supplier's items.
- Add category, add item (name, unit, par) inside a category.
- **Drag to reorder** categories and items. This order drives every list in the app.
- Delete needs confirmation. Deleting a category with items in it needs a clear warning.
- Who edits: today any user can edit items. Show the design assuming everyone can, but keep it easy to lock editing to the owner later.

### 6.9 Cost (Owner only)
Three sub-views:

**Food cost**
- Opens on **week to date**: big number, e.g. **$6,284.50 · 30.8% of sales**, with a daily breakdown below; tap a day for that day's detail.
- Breakdown: Kitchen (BOH) $ and %, Bar/FOH $ and %, Packaging $ (reported separately), total incl. packaging %.
- Sales come from **Square** automatically once connected (ex GST, LA'SEN location only). Manual "Sales today (ex GST)" entry stays as a fallback.
- Warnings: items with no price, items with negative usage (stock went up: check invoices), priced items not counted on this date.
- List "Usage × price", sorted by value: item, "BOH · 2.5 kg × $14.20", value. Negative usage in red.
- A date picker to look at other days. A simple trend chart over the last 7/30 days would be a welcome addition (optional).

**Prices**
- All items grouped by section › category with "price per [unit]", editable. A greyed placeholder when the price comes from the recipe (calculated), not entered.

**Price updates**
- Recent price changes from invoices: supplier, date, number of prices updated; tap to see old → new per item.
- **"What went up" this week:** the price rises, sorted by how many dollars they added to food cost this week ("Beef Brisket +6% · +$42 this week").

**Expected vs actual** (needs Square)
- For each item: **expected use** (dishes sold in Square × their recipes) next to **actual use** (opening − closing, deliveries included), the difference in units and dollars, sorted by dollar difference. E.g. "Beef Brisket · expected 8.2 kg · actual 9.6 kg · +1.4 kg · $20".
- Week to date by default; pick a day or a range.
- Items not linked to any dish, and dishes not linked to a recipe, are listed so the Owner can fix them.

**Menu links** (setup for Expected vs actual)
- The Square menu items (and modifiers such as "Extra Meat") listed with the dish recipe each one is linked to, e.g. "Roasted Chicken Vermi → Roasted Chicken Vermi (dish)". Unlinked items are shown first with a count ("6 menu items not linked"). Linking is a simple picker.
- Dish recipes are ordinary recipes whose output is one serve.

### 6.10 Account / Settings
- Signed-in user name, email, role (Staff / Owner).
- **Staff accounts** (Owner only, see 6.11).
- Sign out.
- Change password.
- Privacy policy.
- **Trading day starts at** (Owner only): default 4:00 am.
- **Price-change alert above** (Owner only): one store-wide percentage, default 5%.
- **Square** (Owner only): Connect / Disconnect, which Square location is this restaurant, last sync time.
- **Shared device mode** (Owner only) and **My PIN** (everyone, for shared devices).
- **Notifications**: which reminders this person gets (invoice ready, order cut-offs, and for the Owner: prep issues, missing closing count).
- **Delete my account** (every user): explains that past counts, deliveries and prep ticks stay as restaurant records, asks for confirmation, and says when the deletion is done. The last Owner can't delete their account.
- App version.

### 6.11 Staff accounts (Owner only)
This is about who can sign in to the app. It is **not** a roster: no shifts, hours or contact book.
- List of people with access: name, email, role (Staff / Owner), status (**Invited**, **Active**, **Removed**). Sorted with Owners first.
- **Add staff**: name, email, role → sends an invite email. Confirmation: "Invite sent to …".
- **Person detail**: change role, resend invite (if not yet accepted), send password reset email, **Remove access**.
- Remove access needs a clear confirmation: "They will be signed out and can't open the app any more. Their past counts and prep ticks stay." Removed people can be restored.
- Guardrails: the owner can't remove themselves, and there must always be at least one Owner. Show these as disabled actions with a short reason, not as errors after tapping.
- Staff never see this screen or its entry in Settings.

## 7. States to design for every main screen
- Loading (first sync).
- **Offline**: still usable; changes are queued. Show a small persistent indicator and "synced" confirmation.
- Empty (no items / no recipes / nothing to order / nothing planned).
- Error saving (rare; non-blocking message).
- Delete confirmations.

## 8. Example data (use realistic content in mock-ups)

**BOH items:** Beef Brisket (kg, not counted), Chicken Marryland (kg, not counted), Crispy Pork (kg), Chilli paste (kg), Hoisin Peanut sauce (kg), Annatto oil (L), Fried Shallots (kg), Crushed Peanut (kg), Chips (kg), Frozen Dough (pcs), Frozen Pate (kg), Long red chilli (kg), Onion (kg), Cucumber (kg, not counted), Beef stock (portion), Chicken Pho stock (portion).

**FOH items:** Pepsi (can, par 10), Pepsi Max (can, par 10), Lemonade (can, par 5), Coconut Water (bottle, par 2), Condensed Milk (can, par 2), Full-cream Milk (bottle, par 1), Milklab Oatmilk (bottle, par 2), Coffee ground (kg, par 2), Matcha powder (kg, par 2), Calamansi syrup (bottle, par 1), Napkins (pack, par 2), Burger Box (sleeve, par 1), Cling wrap (roll, par 0.5).

**Recipes:** Beef Pho stock (10 ingredients, makes 49 portions), Chicken Pho stock (11 ingredients, makes 49 portions), Chilli Paste (9 ingredients, makes 5 kg), BBH Master Paste (12 ingredients, makes 2 kg), Cooked Rice, Coffee Base (FOH), Black coffee (FOH).

**Suppliers:** use made-up supplier names. Prices in AUD, ex GST. Use invented prices in mock-ups.

## 9. Out of scope (do not design)
- Staff roster / team scheduling. (Staff **accounts** for sign-in are in scope, see 6.11.)
- Manager role (only Staff and Owner for now).
- Selling prices and per-dish margin screens (Square sales and dish recipes *are* in scope, for Expected vs actual).
- Counting by storage area (fridge, freezer, shelf): locations are not tracked.
- Xero, in-app supplier ordering or payment, barcode scanning, voice counting, Bluetooth scales, points/gamification, translated screens.
- Owner approval of orders before they're sent.
- Android, web, iPad-specific layouts.
- Sign-up / self-registration.

## 10. Decisions already made
- iPhone only, native iOS. English UI.
- Two roles: Staff and Owner. A Manager role may come later.
- Email + password sign-in. No public sign-up: the owner adds and removes staff inside the app (6.11).
- Works offline and syncs when back online.
- iOS 26 or later. No in-app Light/Dark setting.
- Trading day changes at 4:00 am (owner can adjust).
- Section colour lives in the content; top bar and tab bar stay neutral.
- Each item has a supplier; orders go out as one message per supplier.
- Apple requirements: in-app account deletion for every user, and a notice before the first invoice scan that photos go to an outside AI.
- A separate demo restaurant exists for App Review and internal testing. Design a small, clear "Demo restaurant" marker so testers never confuse it with the real one.
- System font (SF Pro). Count checks use fixed rules, not AI.
- Invoice reading runs in the background and notifies when ready; a person always confirms before stock or prices change.
- Price-change alert threshold is one store-wide setting, default 5%.
- Supplier order cut-off default 4:00 pm daily, with a reminder.
- Shared kitchen device mode with PIN-only sign-in.
- Square sales feed the food cost % and Expected vs actual.

## 11. What we'd like back from Claude Design
1. **Navigation proposal** (tab bar structure) with a short rationale.
2. **Design system:** colour tokens (light + dark, FOH/BOH accents), type scale, spacing, row/stepper/button/badge components, status colours.
3. **High-fidelity screens** (iPhone, light mode, plus dark mode for at least Count, Order and Cost):
   - Sign in
   - Opening count (with pre-filled values, invoice entry point, prep banner, not-counted section)
   - Closing count with the fast entry (¼ ½ ¾, Out, Next), pack entry, a count-check warning, "who counted", add item, and the Finish count review
   - Order list (+ share sheet text example, cut-off times)
   - Prep: Plan for tomorrow, Today's prep, skip with reason, Raise issue, cook view
   - Invoice scan: document scanner (multi-page) / photo / PDF, "Reading…" in the list, the "ready to check" notification, review with the image beside the lines, duplicate warning, saved invoice detail, Owner undo
   - Recipes list + recipe detail + "How many can I make?"
   - Items setup (collapsed and expanded category, drag reorder, add item, item detail with photo / also called / pack sizes)
   - Cost: Food cost (week to date), Prices, Price updates + What went up, Expected vs actual, Menu links
   - Owner day status line and the prep issues list
   - Shared device mode: PIN screen and "Counting as …" marker
   - Square connection in Settings
   - Settings
   - Suppliers list and supplier detail; Order list grouped by supplier with Send / Copy / Send all
   - First-scan AI notice; Delete my account flow; Demo restaurant marker
   - Staff accounts: list, add staff, person detail with the remove-access confirmation, and the invite / "Set your password" step
   - Offline, empty and error states
4. **Owner vs Staff:** show where the two differ (Cost tab and Staff accounts hidden for staff, price fields hidden in invoice review).
5. A short note on the interactions: stepper behaviour, keypad, swipe actions, haptics.
