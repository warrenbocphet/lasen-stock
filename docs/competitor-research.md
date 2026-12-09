# Competitor and iOS design research

**Project:** LASEN Stock Control (iOS app)
**Researched:** 7 Dec 2026
**Purpose:** decide what to change in the app, and in [design-brief.md](design-brief.md), before the brief goes to Claude Design. **Part 3 is the list to go through.**

**How this was gathered:**
- **Sources:** web research on 7 Dec 2026 across App Store listings and reviews, Trustpilot, vendor help centres and pricing pages, Apple's developer documentation and Nielsen Norman Group.
- **Blocked sites:** G2, Capterra, GetApp, Software Advice and Reddit blocked automated access. Anything from them comes from search snippets and is marked *(snippet)*.
- **Small samples:** ratings based on few reviews show the review count.
- **Marketing:** vendor and competitor marketing is flagged.
- Limits and sources are in Part 8.

---

## 1. At a glance

- **Closest local competitor: Restoke** (Australian).
  - Covers invoices, prep, stocktake (barcode and voice), ordering and Xero.
  - Costs A$175–219 per site per month for the stock features.
  - Its iPhone app is rated 3.0★ (22 ratings), and reviewers call it "tedious and slow".
- **Square's own route** (your POS):
  - Square for Restaurants Plus is A$129, plus A$149 for Square Restaurant Inventory by MarketMan, per location per month.
  - Counting on the phone needs a higher tier.
  - Square's recipes can't contain other recipes.
- **The big US platforms** (MarginEdge, Toast xtraCHEF, Restaurant365):
  - US/Canada only, or not confirmed in Australia.
  - US$179–749 per location per month.
  - Built for restaurant groups.
- **No product we found does all of this for a single site:**
  - daily opening and closing counts
  - ordering from par levels
  - prep planning that cascades through sub-recipes
  - instant AI invoice reading with staff review

  That combination is our edge.
- **What users love most:** counting on a phone is 2–5× faster than paper, not typing invoices, and seeing supplier price rises (the warmest praise in Australian reviews).
- **What users hate most:**
  - setup that never finishes
  - lost or unsynced counts
  - too many taps
  - invoice-reading mistakes
  - price, contracts and billing surprises
  - apps that slow down or crash after iOS updates
- **Why people give up:** the one person who runs it gets busy or leaves, and the data goes stale.
- **iOS:**
  - Require iOS 26 (about 93% of iPhones).
  - Use standard iOS components, which give the new "Liquid Glass" look automatically.
  - At most 5 tabs, fixed per role. Follow the phone's light/dark setting.
  - Apple requires in-app account deletion, and a notice that invoice photos go to an outside AI.
  - Distribute as an "Unlisted" App Store app (only people with the link can find it) after a TestFlight pilot.

---

## 2. Competitors at a glance

| Product | What it is | iPhone app (rating) | In Australia | Price per month (as published) |
|---|---|---|---|---|
| **Restoke** | AU stock, invoices, prep, ordering | Yes, AU 3.0★ (22) | Yes (AU company) | A$32–39 Essentials; A$175–219 Pro; per site, ex GST |
| **Square for Restaurants + MarketMan add-on** | POS with basic stock; inventory add-on | Square POS app | Yes (add-on since 2 Apr 2026) | A$129 Plus + A$149 add-on, per location |
| **Supy** | Inventory and purchasing for groups | Yes, AU 5.0★ (1), US 4.7★ (7) | Yes (Square, Xero AU) | From A$250, plus paid AI add-ons |
| **Ordermentum** | AU ordering marketplace (no stock) | Yes, AU 4.9★ (3.5K) | Yes (AU company) | Free; Pro A$49 |
| **MarketMan** | Inventory, purchasing, AI invoices | Yes, AU 2.1★ (15), US 3.7★ (92) | Yes (Xero AU) | $249–449+ (currency not stated) |
| **WISK** | Bar and food inventory, AI invoices | Yes (iPhone only), US 4.3★ (24) | App only; no AU presence found | $249–399, plus $750–1,250 setup |
| **Craftable** | Back office for groups and hotels | Yes, two apps, US 3.9★ (7) | Yes (Square AU marketplace) | Not published |
| **Apicbase** | Recipes and inventory, 5+ outlets | Yes, 1.0★ (2) | In AU directories | Not published |
| **MarginEdge** | Back office built on invoices | Yes, US 4.9★ (819) | **No** (US/Canada) | US$350 per location; SmartPrep +US$95 |
| **Restaurant365** | Restaurant ERP | Yes, US 4.8★ (46K, mostly scheduling) | Not confirmed | Quote; about US$499–749 per location (third-party) |
| **Toast xtraCHEF / Toast Inventory** | Invoices, costing, inventory | Yes, US 4.6★ (2.5K) | xtraCHEF no; Toast Inventory in beta for Toast POS | US$179–279 per location |
| **Back Office by BEP** (formerly Orderly) | Invoices, counts, orders | Yes, US 3.4★ (26) | No (US/Canada) | Not published |
| **Partender** | Bar-only fast counting | Yes, US 4.4★ (235), AU 1.5★ (4); not updated since Jan 2022 | App only | About $165–399 (third-party, conflicting) |
| **meez** | Recipes, scaling, costing | No (web only) | No AU focus | US$19–199 |
| **Galley** | Recipes and production planning (enterprise) | No (web only) | Not mentioned | Quote |
| **Jolt** (now SmartSense) | Checklists, food safety | Yes, US 4.5★ (988) | App listed; no AU pricing | About US$90–116; 3-year contracts reported |
| **Operandio** | Checklists for multi-site groups | Yes, 3.0★ (18) | Yes (AU company) | Quote |
| **Ottimate** (formerly Plate IQ) | Invoice and bill-payment automation | Not confirmed | Not mentioned | Quote (from $249, snippet) |
| **Dext** | Receipt and bill capture into Xero | Yes, AU 4.8★ (17K) | Yes | A$33.58 for 250 documents; line items extra |
| **Hubdoc / Xero capture** | Bill capture into Xero | Yes | Yes (Xero AU) | Hubdoc US$12; Xero's own capture included in AU plans |

**Who does what**

✔ yes · ~ partly, add-on or limited · ✘ no · ? not documented

| | Daily counts | Order from par | Prep planning | Recipes | Invoice reading | Food cost | Offline counting |
|---|---|---|---|---|---|---|---|
| **LASEN (planned)** | ✔ open + close | ✔ | ✔ from par, sub-recipes cascade | ✔ nested | ✔ instant AI + review | ✔ daily | ✔ |
| Restoke | ✔ | ✔ AI ordering | ✔ "prep automation" | ✔ | ✔ unlimited AI | ✔ | ? |
| Square + add-on | ~ | add-on | ✘ | ~ one level only | add-on | ✔ | ? |
| Supy | ✔ | ✔ | ~ production | ✔ | add-on | ✔ | ~ claimed |
| MarketMan | ✔ | ✔ | ✘ | ✔ | ✔ (quota on entry plan) | ✔ | ~ claimed |
| WISK | ✔ weekly-style | ~ top tier | ✘ | ✔ | ✔ (75 a month) | ✔ | ✔ |
| Craftable | ✔ | ✔ | ✔ "Make" column | ✔ | ✔ | ✔ | ✔ |
| MarginEdge | ✔ (closing a count is web-only) | ~ | ✔ SmartPrep add-on | ✔ | ~ 24–48 h | ✔ | ? |
| Restaurant365 | ✔ | ~ | ? | ✔ | ✔ | ✔ | ✔ |
| Toast xtraCHEF | ✔ (top tier) | ✔ | ✘ | ✔ | ✔ | ✔ | ? |
| Galley | ~ | ~ | ✔ menu-driven | ✔ | ✔ | ~ | web only |
| meez | add-on | ~ | ✘ | ✔ | ~ by people, 48 h | ~ | web only |

---

## 3. The list to go through

Each item has a proposal, the evidence, what it changes, and my recommendation. Mark each **Yes / Later / No** in the "Your call" column. Decisions so far were made on 7 Dec 2026.
- "Design" = the brief and screens only.
- "Data" = a change to the data model.
- "Backend" = server work.

Items marked *(my inference)* are my own reasoning, not something a source says.

**If we only decide ten things first:** A1, A2, A5, A6, B1, C3, C4, E2, G1, H3.

| ID | Proposal | Recommend | Your call |
|---|---|---|---|
| A1 | Count in walking order, by storage area | Yes | **No** |
| A2 | Fast one-thumb entry (big ±, ¼ ½ ¾, Out, Next) | Yes | **Yes** |
| A3 | Count in packs + loose units (1 carton = 10 kg) | Yes | **Yes** |
| A4 | Sanity checks against the expected amount | Yes | **Yes** (fixed rules, no AI) |
| A5 | Short "Finish count" review; never silently set 0 | Yes | **Yes** |
| A6 | Trading day with an after-midnight cut-off | Yes | **Yes** (cut-off 4 am) |
| A7 | Show who counted each item; no silent overwrites | Yes | **Yes** |
| A8 | Add a missing item during a count | Yes | **Yes** (everyone; new items flagged for the Owner) |
| A9 | Torch button on the count screen | Yes | **No** (not needed) |
| A10 | Same item in two places adds up | Later | **No** (locations not tracked) |
| A11 | Bottle fill level for open bottles | Later | **Later** |
| B1 | Suppliers; one order message per supplier | Yes | **Yes** |
| B2 | Supplier cut-off times with reminders | Later | **Yes, v1** (default cut-off 4 pm daily, per supplier) |
| B3 | Staff draft orders, owner approves | No (for now) | **No** |
| C1 | Invoice photo beside the lines | Yes | **Yes** (background scan + notification; Claude API key stays server-side) |
| C2 | Confidence per line, with the reason | Yes | **Yes** |
| C3 | Resolve every line before Confirm | Yes | **Yes** |
| C4 | Remember matches and pack sizes per supplier | Yes | **Yes** |
| C5 | Duplicate invoice warning | Yes | **Yes** |
| C6 | Undo a confirmed invoice | Yes | **Yes** |
| C7 | Multi-page document camera and PDF invoices | Yes | **Yes** (Apple document scanner + PDF) |
| C8 | Price changes stand out | Yes | **Yes** (one store-wide threshold, default 5%, Owner can change) |
| C9 | Send confirmed invoices to Xero | Later | **Not now** |
| D1 | Sub-recipes first, in the order they're made | Yes | **Yes** |
| D2 | Skip a prep task with a reason | Yes | **Yes** |
| D3 | Due times and overdue alerts on prep | Later | **Later** |
| D4 | "Raise issue" from a prep task | Later | **Yes, v1** |
| D5 | Cook view with quantities × batches | Yes (steps later) | **Yes** (steps later) |
| D6 | Scale by the limiting ingredient | Later | **Yes, v1** |
| D7 | Shelf-life hints when planning | Later | **Later** |
| E1 | Owner status line + missing-close reminder | Yes | **Yes** |
| E2 | "What went up": price rises with $ impact | Yes | **Yes** |
| E3 | Week-to-date food cost as the default | Yes | **Yes** |
| E4 | Waste / staff meal / breakage log | Later | **Later** |
| E5 | Theoretical vs actual usage | Later (backlog) | **Yes, v1** (Square API confirmed feasible) |
| F1 | Record who and when on everything | Yes | **Yes** |
| F2 | "Delete my account" for every user | Yes (Apple requires it) | **Yes** |
| F3 | Optional item photos | Consider | **Yes, v1** |
| F4 | "Also called" search names per item | Consider | **Yes** |
| F5 | Shared kitchen iPad with name + PIN | Later | **Yes, v1** (PIN only) |
| G1 | Minimum iOS 26 (not iOS 17) | Yes | **Yes** |
| G2 | At most 5 tabs, fixed per role | Yes | **Yes** |
| G3 | Standard components; FOH/BOH colour in content, not bars | Yes | **Yes** |
| G4 | Remove the in-app Light/Dark setting | Yes | **Yes** |
| G5 | Big targets within thumb reach | Yes | **Yes** |
| G6 | Calm status on screen, not pop-ups | Yes | **Yes** |
| G7 | Never lose a tap; reopen where you left off | Yes | **Yes** |
| G8 | System font (SF Pro) instead of Be Vietnam Pro | Consider | **Yes** (SF Pro) |
| G9 | Plain-English word list; numbers in the phone's format | Yes | **Yes** |
| H1 | TestFlight pilot, then Unlisted App Store app | Yes | **Yes** |
| H2 | AI notice before the first scan + privacy policy | Yes (Apple requires it) | **Yes** |
| H3 | Demo restaurant for App Review (data under a restaurant ID) | Yes | **Yes** |
| H4 | Camera permission only; system photo picker | Yes | **Yes** |
| H5 | Update to Xcode 27 before the first build | Consider | **Yes** |
| I | Not now: voice counting, barcodes, scales, in-app supplier payments, points, translated UI, Square sales | No / Later | **No** for voice, scales, supplier payments, points, translated UI; **Later** for barcodes; Square sales moved to E5 |

### 3.1 Counting

**A1 · Count in walking order, by storage area**
Recommend **Yes** · Changes: data, design
- **What:**
  - Add storage areas (e.g. Cool room, Freezer, Dry store, Line fridge, Bar).
  - Each item sits in one area, in shelf order.
  - Opening and Closing become area-by-area lists, each with a % done and a tick when finished.
  - Categories stay for Items, Order and Cost.
- **Why:** the cheapest speed gain in the research.
  - One family restaurant cut its count from 90 to under 30 minutes just by fixing shelf order, units and count order (restroscout, affiliate site).
  - Restaurant365, WISK, Supy, Partender and MarketMan all count by area in shelf order.
  - Restaurant365's docs say to lay areas out "in the order that they are expected to be counted".

**A2 · Fast one-thumb entry**
Recommend **Yes** · Changes: design
- **What:**
  - Big − / + buttons (about 60 pt).
  - Tap the number to open a decimal keypad.
  - Quick ¼ ½ ¾ buttons and a one-tap **Out** (sets 0).
  - **Next** above the keypad saves and jumps to the next item.
- **Why:**
  - Craftable's big keypad with +1, −1, +0.1, −0.1.
  - xtraCHEF's one-tap "Out of stock".
  - Restaurant365's Enter-saves-and-moves-on.
  - NN/g and Hoober on target sizes.
  - "Too many clicks" is a top-3 complaint.
  - Avoid Restaurant365's trap: their swipe to the next item throws away a typed value.

**A3 · Count in packs + loose units**
Recommend **Yes** · Changes: data, design
- **What:** each item can have pack sizes (e.g. 1 carton = 10 kg). Staff enter "2 cartons + 3 kg" and the app records 23 kg.
- **Why:**
  - Supy, MarginEdge and Restaurant365 all do this.
  - Complaints about unnamed or odd units.
  - Supy's release notes show a bug that displayed 500 g as 500 kg, so conversions need care.
  - The same pack sizes power invoice matching (C4).

**A4 · Sanity checks against the expected amount**
Recommend **Yes** · Changes: design, logic
- **What:** a gentle warning, with one tap to confirm, when:
  - the count is 0 but stock was there yesterday
  - it is less than half, or more than twice, the expected amount
  - closing is above opening + deliveries
- **Why:**
  - Restaurant365's alerts "Less Than Half / More Than Twice / 0 Quantity".
  - Craftable's automatic recount flags.
  - BevSpot's negative-usage warning.
  - It catches typos like 50 instead of 5.0.

**A5 · A short "Finish count" review**
Recommend **Yes** · Changes: design, logic
- **What:**
  - Finishing shows items not counted yet, with "Count as 0 / Skip / Go back".
  - It also shows the warnings from A4.
  - FOH and BOH finish separately.
  - Saving never waits for this step, and nothing is ever set to 0 without someone choosing it.
- **Why:**
  - Toast's blank-rows dialog.
  - Square's review sorted by variance.
  - Avoid Square's bad pattern (uncounted items become 0) and WISK's (you can't submit until every area is done).

**A6 · Trading day, not calendar day**
Recommend **Yes** · Changes: logic, design labels
- **What:** counts done before a cut-off time (e.g. 4 am, set by the owner) belong to the previous trading day. Screens say "Closing · Mon 7 Dec" explicitly.
- **Why:**
  - Closing staff often finish after midnight. With the calendar date, their closing count lands on the next day and the Order list misses it. The current web app has this risk.
  - Toast treats counts as end-of-day and moves early counts to the previous business day.
  - *(my inference, based on Toast's pattern)*

**A7 · Show who counted each item**
Recommend **Yes** · Changes: data (see F1), design
- **What:** each counted item shows "Linh · 2 min ago", so two people counting the same section can see each other's work.
- **Why:**
  - MarginEdge's help centre: "if two users are counting at once they will clobber each other's inputs" (snippet).
  - Toast IQ Inventory and Supy record who counted.

**A8 · Add a missing item during a count**
Recommend **Yes** · Changes: design
- **What:** an "Add item" button in the count.
- **Who can use it:** your call: owner only, or staff with owner review.
- **Why:** MarginEdge allows it. A Back Office (Orderly) reviewer: "would be nice to add items to the inventory count" (Sep 2025).

**A9 · Torch button on the count screen**
Recommend **Yes** · Changes: design
- **Why:**
  - Back Office added "flashlight use while counting", for dark cool rooms.
  - A reviewer complained the torch didn't work while the app was open.
  - It's cheap to add.

**A10 · Same item in two places adds up**
Recommend **Later**
- **What:** e.g. Pepsi in the bar fridge and in the store room. Count each place, and the app shows the total.
- **Why:** WISK does this. It only matters if A1 is Yes. Start with one area per item.

**A11 · Bottle fill level for open bottles**
Recommend **Later**
- **What:** tap the level on a bottle picture, or use a % slider, for open bottles.
- **Why:** Partender, WISK, and Craftable's bottle icon. "Half-full bottles are the worst part" (an app founder's blog). The ¼ ½ ¾ buttons from A2 cover most of LASEN's FOH items for now.

### 3.2 Ordering

**B1 · Suppliers, and one order message per supplier**
Recommend **Yes** · Changes: data, design
- **What:**
  - Each item gets a supplier.
  - The Order list groups by supplier, and each group is sent as its own message (SMS, WhatsApp, email), with **Send all**.
  - **Copy** lets staff paste a supplier's list into Ordermentum, where many Australian suppliers take orders.
- **Why:**
  - Lixor and Ordermentum both build one order per supplier.
  - Operators still order by text, phone and email.
  - The current data model has no supplier field.

**B2 · Supplier cut-off times and delivery days, with a reminder**
Recommend **Later** · Changes: data, backend (notifications)
- **What:** e.g. "Order produce by 2 pm for tomorrow".
- **Why:** Ordermentum's cut-off reminders, and MarketMan's auto-order before cut-off on its paid tier.

**B3 · Staff draft orders, owner approves**
Recommend **No (for now)**
- **What:** staff build the order, and the owner approves it before it's sent.
- **Why:** Ordermentum Pro does this. With two roles it adds a step for little gain. Revisit if a Manager role is added.

### 3.3 Invoices

**C1 · Invoice photo beside the lines**
Recommend **Yes** · Changes: design
- **What:** the zoomable photo sits above or beside the parsed lines while reviewing.
- **Why:** Galley's review screen does this, and trust is the main issue with AI invoice reading.

**C2 · Confidence per line, with the reason**
Recommend **Yes** · Changes: design, backend (the AI returns a confidence)
- **What:** each line carries a short note: "Check: quantity unclear", "New item?", "Price up 18%".
- **Why:**
  - Galley labels each invoice High / Review / Unsure, with the reason.
  - Ottimate reviewers say fixing mistakes "cancels the savings".
  - Dext reviewers were upset by accuracy changing silently, so we should also record which AI model read each invoice.

**C3 · Resolve every line before Confirm**
Recommend **Yes** · Changes: design
- **What:** every product line must be matched, added as a new item, or ignored before **Confirm**. Freight, fee and tax lines never block it.
- **Why:** Galley blocks approval until product lines are resolved, and Supy has a "match / create / ignore" step.

**C4 · Remember matches and pack sizes per supplier**
Recommend **Yes** · Changes: data, backend
- **What:** once "BEEF BRISKET 2X10KG CTN" from a supplier is matched to Beef Brisket with 1 carton = 10 kg, the next invoice from that supplier fills it in automatically.
- **Why:**
  - Galley saves matches by product code or name + unit.
  - Ottimate users report matching breaks when pack sizes differ.
  - xtraCHEF users report misreads creating duplicate items.

**C5 · Duplicate invoice warning**
Recommend **Yes** · Changes: logic
- **What:** warn when an invoice has the same supplier + invoice number, or the same date + total, as one already saved.
- **Why:** Galley, Dext and Xero all check this, and Ottimate users report duplicates slipping through.

**C6 · Undo a confirmed invoice**
Recommend **Yes** (owner only) · Changes: logic, design
- **What:** reopening an invoice rolls back the stock it added and any price changes.
- **Why:** Galley's "Reopen".

**C7 · Multi-page invoices and PDFs**
Recommend **Yes** · Changes: design, backend (PDF input)
- **What:** use Apple's document camera, which finds the page edges and handles several pages. Also accept PDFs from email or Files.
- **Why:**
  - xtraCHEF has "Add page" and Dext has "combine".
  - Produce wholesalers often email PDF invoices (e.g. through Fresho).

**C8 · Price changes stand out**
Recommend **Yes** (owner only) · Changes: design
- **What:** each line shows last price → new price and the % change. Big changes are highlighted, and the owner accepts them or keeps the old price.
- **Why:**
  - Price tracking is the best-loved feature in the category.
  - Ottimate and MarginEdge alert on price changes.
  - The current app highlights ≥25%. Decide the threshold (≥10%?).

**C9 · Send confirmed invoices to Xero**
Recommend **Later** · Changes: backend (Xero)
- **What:** push each confirmed invoice to Xero as a draft bill with the photo, so nobody photographs it twice.
- **Why:** Xero is the hub for Australian venues. Restoke and Dext reviewers praise Xero sync.

### 3.4 Prep and recipes

**D1 · Sub-recipes first, in the order they're made**
Recommend **Yes** · Changes: design
- **What:** the prep plan lists in-house items (sauces, stocks) before the dishes that use them, with a "Show sub-recipes" switch.
- **Why:** Galley's Production Planner orders recipes by dependency. Our cascade already works them out.

**D2 · Skip a prep task with a reason**
Recommend **Yes** · Changes: data, design
- **What:** "Skipped: no brisket delivered" instead of leaving a task unticked.
- **Why:** Operandio's Skip and Jolt's N/A. It tells the owner why something wasn't done.

**D3 · Due times and overdue alerts**
Recommend **Later** · Changes: data, backend (notifications)
- **What:** e.g. "Pho stock by 10 am", turning red when late, with the owner notified.
- **Why:** Jolt and Operandio deadlines and past-due notifications.

**D4 · "Raise issue" from a prep task**
Recommend **Later**
- **What:** e.g. "Out of fish sauce", sent straight to the owner.
- **Why:** Operandio's "Raise action".

**D5 · Cook view with quantities × batches**
Recommend **Yes** for scaled ingredients now · **Later** for steps · Changes: data (steps), design
- **What:** from Today's prep, open the recipe with every ingredient already multiplied by the batches planned. Later, add step-by-step cards with an optional photo.
- **Why:** Galley's Recipe Book shows one step at a time; meez has a prep-step slideshow; Crouton won an Apple Design Award for its cooking mode. Today our recipes only have a note field, not steps.

**D6 · Scale by the limiting ingredient**
Recommend **Later**
- **What:** "Only 3.2 kg brisket: how many batches can I make?"
- **Why:** meez does this.

**D7 · Shelf-life hints when planning**
Recommend **Later** · Changes: data
- **What:** "Makes about 3 days' worth."
- **Why:** Galley batches by shelf life, and Craftable's "Make" quantity covers the item's shelf life.

### 3.5 Owner and food cost

**E1 · Owner status line + missing-close reminder**
Recommend **Yes** · Changes: design, backend (one scheduled notification)
- **What:** the owner sees "Today: Open ✓ · Close ✗ · Invoices 2 · Prep 5/7", plus one reminder if the closing count is missing at the end of the night.
- **Why:**
  - The main reason people quit these apps is stale data once the key person gets busy.
  - In the research, ignored alerts and unopened dashboards came before quitting. One clear nudge works better.

**E2 · "What went up": price rises with $ impact**
Recommend **Yes** · Changes: design (data already exists in the price log)
- **What:** each week, a list of supplier price rises and what they added to food cost.
- **Why:**
  - The warmest praise in Australian reviews (Restoke).
  - Lightspeed's 2026 Australian survey (vendor survey): 52% of operators cite rising food and supply costs.

**E3 · Week-to-date food cost as the default**
Recommend **Yes** · Changes: design
- **What:**
  - Show week-to-date food cost % first, with a daily breakdown and the Kitchen / Bar / Packaging split.
  - State what it's measured against (food cost ÷ sales ex GST).
- **Why:**
  - Most small owners track actual food cost % weekly or monthly.
  - A widely quoted Australian figure (38%) is measured against total turnover, which makes comparisons confusing unless we say what we divide by.

**E4 · Waste / staff meal / breakage log**
Recommend **Later** · Changes: data, design
- **Why:** Square has adjustment reasons for this. It explains usage that otherwise looks like loss.

**E5 · Theoretical vs actual usage**
Recommend **Later** (already in the backlog)
- **What:** compare what sales say should have been used (sales × recipes) with what the counts show.
- **Why:** it needs Square sales plus per-dish recipes, and few small owners do it.

### 3.6 Staff and accountability

**F1 · Record who and when on everything**
Recommend **Yes** · Changes: data
- **What:** every count, delivery and prep tick stores who did it and when, and shows it.
- **Why:**
  - Toast IQ, Supy, Jolt and Operandio all do this.
  - Rotating who counts, with a visible record, protects against one person controlling the numbers (category research).

**F2 · "Delete my account" for every user**
Recommend **Yes (Apple requires it)** · Changes: design, backend
- **What:** Settings has "Delete my account", separate from the owner removing staff. It explains that past counts stay as restaurant records.
- **Why:** App Store guideline 5.1.1(v) applies to any app that creates accounts. Apple has no exemption for accounts an employer creates.

**F3 · Optional item photos**
Recommend **Consider** · Changes: data (photo storage), design
- **What:** a small photo next to each item.
- **Why:** it helps staff with limited English recognise items quickly. Pictures and short words beat translation (category research, NN/g on icons).

**F4 · "Also called" search names per item**
Recommend **Consider** · Changes: data
- **What:** extra search words per item, e.g. the name staff actually use. The app's screens stay in English; this only affects search.
- **Why:** recommended in the category research. It needs your OK because of the English-UI rule.

**F5 · Shared kitchen iPad with name + PIN**
Recommend **Later**
- **What:** one iPad in the kitchen; staff tap their name, enter a PIN, and are signed out automatically.
- **Why:** MarginEdge, Operandio, Jolt and Restoke all offer it. Staff use their own phones for now.

### 3.7 iOS design

**G1 · Minimum iOS 26 (instead of iOS 17)**
Recommend **Yes** · Changes: brief
- **Why:**
  - About 93% of iPhones run iOS 26 or 27 (TelemetryDeck, Nov 2026).
  - iOS 26 runs on iPhone 11 / SE (2nd gen) and later.
  - Supporting older versions means testing two different visual designs.
  - Check each staff phone before launch (Settings › General › About).

**G2 · At most 5 tabs, fixed per role**
Recommend **Yes** · Changes: brief
- **What:**
  - Staff get 4 tabs, e.g. Count · Order · Prep · Items (with Recipes inside Prep or Items); the owner also gets Cost.
  - Tabs never appear or disappear while the app is open.
  - Scan invoice is a button on the Count screen, not a tab.
- **Why:**
  - Apple's tab bar guidelines.
  - NN/g's criticism of iOS 26 controls that move or disappear.
- Claude Design still proposes the exact grouping.

**G3 · Standard components; FOH/BOH colour in content, not bars**
Recommend **Yes** · Changes: brief (replaces "the whole UI takes on the accent")
- **What:**
  - Bars stay neutral, as Apple designed them.
  - FOH blue / BOH amber appear in the content: the FOH/BOH switch, headers, steppers and the main button.
  - The colour is always shown with the word "FOH" or "BOH".
- **Why:** Apple's Liquid Glass and colour guidance says to keep bars monochrome, use colour sparingly, and never rely on colour alone.

**G4 · Remove the in-app Light/Dark setting**
Recommend **Yes** · Changes: brief (Settings)
- **What:** the app follows the phone's own light/dark setting.
- **Why:** Apple's dark mode guidance says to avoid an app-specific appearance setting.

**G5 · Big targets within thumb reach**
Recommend **Yes** · Changes: brief
- **What:**
  - Minimum 44 pt; steppers and main buttons about 60 pt (about 1 cm).
  - Whole rows are tappable.
  - Key actions sit in the middle of the screen.
  - Every swipe has a tap alternative.
- **Why:** Apple's minimum, NN/g's 1 cm rule, Hoober's research on screen edges, and guidance for gloves and wet hands.

**G6 · Calm status on screen, not pop-ups**
Recommend **Yes** · Changes: brief
- **What:**
  - A status line such as "Saved on phone · 3 waiting to sync", instead of alerts or disappearing messages.
  - Offline is shown as normal, not as an error.
  - A short haptic tick when something is saved, and a buzz for errors.
- **Why:**
  - Apple's feedback and accessibility guidance (no timed messages for important information).
  - Google's offline-sync guideline.
  - Craftable's and Restaurant365's sync icons.

**G7 · Never lose a tap; reopen where you left off**
Recommend **Yes** · Changes: engineering, design
- **What:** every change is saved on the phone immediately. Reopening the app returns to the same list and scroll position.
- **Why:** lost or unsynced counts are the #2 complaint in the category, and Apple's launch guidance asks apps to restore where people were.

**G8 · System font (SF Pro) instead of Be Vietnam Pro**
Recommend **Consider**
- **What:** use the iPhone's own font, keeping Be Vietnam Pro for the logo or headings if you like it.
- **Why:** the system font gives text sizing (Dynamic Type), aligned numbers and the native Liquid Glass look with no extra work. Apple's guidance favours system text styles. *(my recommendation, not from a source)*

**G9 · Plain-English word list; numbers in the phone's format**
Recommend **Yes** · Changes: brief, engineering
- **What:**
  - One fixed word per idea: Opening, Closing, Par, Order, Prep, Batch, Delivery, Invoice.
  - Verbs on buttons, and labels next to icons.
  - Numbers typed in the phone's own format; phones set to the Vietnam region use a decimal comma.
- **Why:** Apple's writing guidance, NN/g on plain language and icon labels, and Apple's number-formatting guidance.

### 3.8 App Store and distribution

**H1 · TestFlight pilot, then an Unlisted App Store app**
Recommend **Yes**
- **What:**
  - Run a 2–4 week pilot through TestFlight.
  - Then publish as an Unlisted app: it is a normal App Store app, but only people with the link can find it.
- **Why:**
  - Apple lists employee apps as a fit for Unlisted distribution.
  - TestFlight builds expire after 90 days.
  - The Enterprise program requires 100+ employees.

**H2 · AI notice before the first invoice scan, plus a privacy policy**
Recommend **Yes (Apple requires it)** · Changes: design
- **What:** a one-time screen before the first scan says invoice photos are sent to Anthropic's Claude to be read. A privacy policy link sits in the app and on the App Store page.
- **Why:** App Store guideline 5.1.2(i) on sharing data with third-party AI, and 5.1.1(i) on privacy policies.

**H3 · Demo restaurant for App Review**
Recommend **Yes** · Changes: data (a restaurant ID on everything), backend
- **What:**
  - Apple needs Staff and Owner demo logins, and they must not see LASEN's real prices.
  - Storing all data under a restaurant ID lets a demo restaurant live beside the real one.
  - It also makes a second venue possible later.
- **Why:** App Store guideline 2.1(a) on demo accounts. The data separation is *(my inference)*: cheap to do now, expensive to add later.

**H4 · Camera permission only; system photo picker**
Recommend **Yes**
- **What:**
  - Ask for the camera the first time someone taps Scan.
  - Pick existing photos with the system picker, which needs no Photos permission.
  - If camera access is refused, offer "Choose photo" and a button to Settings.
- **Why:** Apple's privacy guidance, App Store guideline 5.1.1(iii)/(iv), and the PhotosPicker documentation.

**H5 · Update to Xcode 27 before the first build**
Recommend **Consider**
- **What:** this Mac has Xcode 26.6.
- **Why:**
  - Xcode 26 builds are accepted until Apple announces the next deadline.
  - Xcode 27 brings the iOS 27 SDK.
  - Building with the iOS 27 SDK also removes the option to opt out of Liquid Glass.

### 3.9 Not now

| Idea | Seen in | Recommend | Why |
|---|---|---|---|
| Voice counting | Lixor, Restoke, Apicbase | No for v1 | None of the listings that show languages support Vietnamese; noisy kitchen; English item names spoken with an accent |
| Barcode / QR shelf labels | MarginEdge, Craftable, Supy | Later | Most BOH items have no barcode; maybe FOH cans later |
| Bluetooth scales | WISK, Lixor | No | Extra hardware for little gain |
| Ordering and paying suppliers inside the app | Ordermentum | No | Payment complaints dominate Ordermentum reviews; send messages instead (B1) |
| Points or gamification on tasks | Jolt | No | Not needed for a team of 5–15 |
| Translated app screens | MarginEdge, Galley, Jolt | No | Project rule: English UI. Use photos and plain words (F3, G9) |
| Square sales import, theoretical usage | Square, Supy, WISK | Later | Already in the backlog (E5) |

---

## 4. Competitor details

**Card format:**
- **What / who:** what the product is and who it's for
- **Strengths / weaknesses:** of the product
- **Users love / hate:** from user reviews
- **Lesson:** what it means for us

### Restoke (Australia): closest local match
- **What / who:**
  - Australian company.
  - Features: unlimited AI invoice processing, recipe and prep costing, "kitchen prep automation", barcode and voice stocktake, AI ordering, checklists.
  - Integrations: Square, Lightspeed, Xero, MYOB, Deputy.
  - Pricing, per site per month, ex GST: Essentials A$32 (annual) / A$39 (monthly); Pro A$175 / A$219.
  - iPad kiosk mode added Sep 2025.
- **Strengths:** the feature set closest to ours; local (AUD, Xero, Australian POS); unlimited invoices.
- **Weaknesses:** app rated 3.0★ (22 ratings, AU); reviewers say it is slow; setup takes real effort.
- **Users love:**
  - "invoicing is a dream now we can review, approve and track price changes daily in only minutes" (Trustpilot, AU, Oct 2026).
  - Xero sync "saved us hours".
  - An accountant found two suppliers charging about 22% above agreed prices.
- **Users hate:**
  - "tedious and slow at the best of times" (App Store AU).
  - "Do allocate sufficient time and manpower to set it up correctly" (Trustpilot).
  - A surprise charge (Canada, Jun 2026).
  - Imperial units (UK).
- **Lesson:** it makes the same promise as us. Win on speed and simplicity.

### Square for Restaurants (Australia) + Square Restaurant Inventory by MarketMan
- **What / who:**
  - Square for Restaurants Plus is A$129 per location.
  - Built in: item counts for marking dishes sold out.
  - Square Recipes (beta): deducts ingredients as items sell, but **"No batch prep or recipes of recipes"**, and modifiers aren't tracked.
  - Stock counts are documented for Square's retail plans; whether restaurant plans get them is unclear.
  - The MarketMan add-on (launched in AU 2 Apr 2026) is A$149 per location. It covers purchase orders, pars, waste, costing and invoice scanning. Its phone counting app and auto-ordering are only on the Advanced tier, which is sold through Square's sales team in Australia.
- **Strengths:**
  - Stock deducted automatically from sales; one vendor.
  - Count review sorted by variance; reasons for stock adjustments.
  - Several devices can count together.
- **Weaknesses:**
  - Basic or beta features; no recipes inside recipes.
  - Full counts set uncounted items to 0, and confirming can't be undone.
  - Offline counting not documented; add-on fees.
- **Users love:** little praise found.
- **Users hate:**
  - A Square Champion called the ingredient beta "very rudimentary" (snippet).
  - Modifiers like milk swaps aren't tracked, so cost of goods is wrong.
- **Lesson:** use Square only as the sales source later. Our sub-recipe cascade is something Square can't do.

### Supy
- **What / who:**
  - UAE-based platform for groups of 2–250 branches: inventory, purchasing, recipes, production, cost of goods.
  - From A$250 a month (Xero AU listing), plus paid AI invoice and ordering add-ons.
  - Unlimited users. Integrates with Square and Ideal POS in Australia.
- **Strengths:**
  - Count templates that mirror your storage, dragged into shelf order.
  - Counting in packs + loose units.
  - Areas handed to different people, merged with "who counted".
  - Variance flags and recount prompts.
  - "Unresolved items" lets you match, create or ignore invoice lines.
  - Weekly releases.
- **Weaknesses:** built for groups; add-on costs; bugs in release notes (500 g shown as 500 kg); offline not documented; few App Store ratings.
- **Users love** (G2, snippets): easy mobile app; stock-taking much easier; reports.
- **Users hate** (G2, snippets): "prone to human error"; can only archive items, not delete them; too many features at first.

### Ordermentum (Australia)
- **What / who:**
  - An ordering and payments marketplace: 900+ suppliers and 40,000+ venues.
  - Free for venues. Pro (A$49) adds email orders to any supplier, staff carts with manager approval, accounting sync and price history.
  - No stock counting.
- **Strengths:** supplier network; fast reorders (standing orders, favourites); cut-off reminders; digital invoices into Xero/MYOB.
- **Weaknesses:**
  - No stock, so quantities are guesswork.
  - Payment is taken upfront, and differences are held as wallet credit.
  - Email-only support.
- **Users love:** "Ordermentum is so easy to use, saves me time" (2020); order templates; all suppliers in one place. Rated 4.9★ from 3.5K ratings (AU).
- **Users hate:**
  - "They take full payment upfront, including for weight-based items or products that might be out of stock" (Jun 2025).
  - Refunds given as credit; slow support.
  - Cart and confirmation showing different amounts (2021).
- **Lesson:** end our order list with one message per supplier, and let staff copy a list to paste into Ordermentum.

### MarketMan
- **What / who:**
  - Inventory, purchasing, recipe costing and AI invoice scanning, for independents up to chains.
  - Starter $249 (50 AI scans a month), Growth $299, Enterprise $449+ (currency not stated).
  - On Xero AU. Powers Square's Australian inventory add-on.
- **Strengths:** broad suite; app updated monthly (real-time OCR, AI ordering); Xero integration.
- **Weaknesses:**
  - Counts lost, or not matching the web (older and recent reviews).
  - Scan quota on the entry plan.
  - Billing complaints: Trustpilot 1.9/5 (21 reviews, 86% one-star).
- **Users love:** "Such an easy app to navigate and keep a track record of waste and orders!!!" (App Store AU, Jan 2026); "Love AI ordering and scanning!"
- **Users hate:**
  - "Please fix your app, it doesn't save counts." (Trustpilot, Dec 2025)
  - Billing after cancelling; onboarding "ghosted".
  - Square sync duplicating products (snippet).
- **Lesson:** save every entry on the phone, and always show whether it has synced.

### WISK
- **What / who:**
  - Bar and food inventory, recipes, AI invoices and sales-linked variance. The mobile app is iPhone only.
  - $249 a month for food or drinks, $399 for both, plus a $750–1,250 setup fee.
  - A single venue is limited to 5 users and 75 AI invoices a month. No trial.
- **Strengths:** the most complete phone counting we found:
  - areas, barcode scanning, offline counting
  - three ways to count partials: visual % left, Bluetooth scale, exact amount
  - an item counted in two places is added up automatically
  - a "done" state per area
- **Weaknesses:**
  - Cost plus setup fee; user and invoice caps; no prep.
  - Built around weekly counts.
  - You can't submit until every area is done.
- **Users love:**
  - "my team is taking inventory 5x faster and they can work at the same time" (2021, old).
  - Counting offline "even from the freezer".
- **Users hate:** few public reviews; cost, caps and email-only support on the base plan.

### Craftable
- **What / who:** back office for restaurant groups and hotels. Sold in Australia through the Square marketplace. Price not public. Two native apps (Inventory and Mobile), rarely updated.
- **Strengths:**
  - A big-button keypad (+1, −1, +0.1, −0.1) and an opened-bottle icon.
  - Scanning an item adds to its count.
  - When offline, a red cloud icon shows how many items haven't synced, with a Sync button.
  - Automatic recount flags (zero, % or $ variance).
  - "Production preps" with a suggested Make quantity.
- **Weaknesses:** features split across apps; audits are closed on the web; sync complaints; enterprise focus.
- **Users love:** "made counting inventory much easier" (snippet); supplier invoices imported automatically.
- **Users hate:**
  - Sync problems forcing recounts (App Store, Apr 2025).
  - "can become very confusing with so many options" (snippet).

### MarginEdge (US/Canada only)
- **What / who:** back office built on invoices. US$350 per location per month plus onboarding; SmartPrep +US$95. iPhone app 4.9★ (819).
- **Strengths:**
  - SmartPrep: enter on-hand counts and the app says how much to prep, with a PAR-vs-prepped report and who finished what, when.
  - A PIN shared-device mode that hides financials.
  - Counting in any unit.
  - QR labels for items without barcodes.
- **Weaknesses:**
  - Not in Australia; expensive.
  - Invoices are processed by people plus AI within 24–48 hours.
  - Closing a count is web-only.
  - Two people counting at once overwrite each other.
  - No documented offline mode.
- **Users love:** "taking inventory is fast and easy" (snippet); all spending in one place.
- **Users hate:** the app lags behind the web; slow saving (2022); support hours; billing after cancelling.

### Restaurant365 (US)
- **What / who:** restaurant ERP for groups; one app for everything; quote-only (about US$499–749 per location, third-party).
- **Strengths:** the best-documented counting flow:
  - storage areas showing % counted and a running $ value
  - item icons: counted / not counted / saved offline but not synced / alert
  - Next/Previous arrows
  - alerts against the last count ("Less Than Half", "More Than Twice", "0 Quantity")
  - a variance review before completing
  - drag items into shelf order; offline counting
- **Weaknesses:** complex; expensive; count templates can only be edited on the web.
- **Users love:** "I like the simple functionality within their app for counting inventory" (snippet).
- **Users hate:** steep learning curve; "counts that seemed to disappear" (snippet); prices out of step with invoices.
- **Lesson:** our Count screen should look a lot like this.

### Toast xtraCHEF / Toast Inventory
- **What / who:**
  - Invoice automation, price tracking, recipe costing, and inventory on the top tier. US only, US$179–279 per location.
  - Toast Inventory is in beta in Australia for Toast POS customers.
  - Toast is merging its inventory products into Toast IQ Inventory.
- **Strengths:**
  - Invoice capture.
  - A calendar of counts that are due, each assigned to someone.
  - Status chips: Below Par / Out of Stock / In Stock / Not counted.
  - One-tap "Out of stock".
  - On submit, a blank-rows dialog: Cancel / Count as 0 / Skip.
  - Guided multi-page invoice photos.
  - Each entry records who made it (IQ).
- **Weaknesses:**
  - US only; inventory needs the top tier.
  - App not updated since Feb 2026.
  - Counts are treated as end-of-day, which confuses dates.
  - Counts are limited to 4 digits.
- **Users love:** converting invoices; easy mobile counts.
- **Users hate:**
  - Support.
  - Misreads that "creates an entirely new item" (snippet).
  - Weekly Sunday-night downtime during closing counts.
  - Fixing a unit needs a support ticket.

### Apicbase (Belgium)
- **What / who:** recipes, inventory, purchasing and production for groups of 5+ outlets; price not public.
- **Strengths:** deep recipe and allergen features; voice counting; receiving that starts by scanning the delivery; new items created at delivery.
- **Weaknesses:** built for groups; about 2 months to implement; offline support disputed.
- **Users love:** "highly customizable, easy to use once it's running" (snippet).
- **Users hate:** complex at first; slow setup.

### Back Office by BEP (formerly Orderly, US)
- **What / who:** we found no Australian restaurant app called "Orderly". The US "Orderly" app is now "Back Office by BEP", US/Canada only.
- **Strengths:** invoice photos turned into costs; price-rise alerts; torch while counting; live $ value as you count.
- **Weaknesses:** not in Australia; reliability; heats the phone; can't add items during a count; pricing hidden.
- **Users love:** "works great for keeping track of ingredient price fluctuations" (2019, old).
- **Users hate:** "would be nice to add items to the inventory count" (Sep 2025); sales pressure (old).

### Partender
- **What / who:** bar-only counting. You tap the liquid level on a bottle picture, then swipe to the next bottle. Not updated since Jan 2022.
- **Users love:** "the days of dreading inventory are no more" (May 2023); lists in shelf order.
- **Users hate:** "This is the slowest app I've ever used in my life." (App Store AU, Mar 2025); automatic renewal.

### meez (US, web only)
- **What / who:**
  - Recipe management and costing; web only; US$19–199 a month.
  - Inventory is an add-on.
  - On Premium, invoices are typed up by people within about 48 hours.
- **Strengths:** scaling by yield, portions, batch weight or a single ingredient; a prep-step slideshow; live costing.
- **Weaknesses:** no prep plan or par ordering; clunky on tablets.
- **Users love:** "we use Meez while cooking in the kitchen to easily scale recipes without any math" (snippet).
- **Users hate:**
  - "can be slow to respond or clunky when trying to make edits on a tablet" (snippet).
  - Glitches; weak invoicing.
  - They want a way to check off steps.

### Galley (US, web only, enterprise)
- **What / who:** recipes, production planning and AI invoices for large kitchens; quote-only.
- **Strengths:**
  - **Production Planner:**
    - recipes in dependency order
    - long prep moved to the previous day
    - batching by shelf life
  - **Invoice review:**
    - photo beside the lines
    - confidence labels (High / Review / Unsure)
    - approval blocked until every line is resolved
    - remembered matches and a duplicate check
    - "Reopen" to roll back
  - **Recipe Book:** one step at a time.
- **Weaknesses:** planning is driven by menus and forecasts, not par levels; output is printed packets; enterprise sales.
- **Users:** few reviews (Capterra 4.8 from 12). One complaint: "inability to resize the recipe within the recipe" (snippet).

### Jolt (now SmartSense by Digi)
- **What / who:** checklists and food-safety logs. iPhone app 4.5★ (988). About US$90–116 per location; 3-year contracts reported (by a competitor).
- **Strengths:**
  - Photo or QR proof for critical tasks.
  - Each item saves as it's ticked; an N/A option.
  - Past-due alerts.
  - A manager can send a task back with a comment.
  - PIN sign-in.
- **Weaknesses:** lag; sync problems that make finished lists look unfinished; contracts and sales tactics; uncertainty after the 2025 acquisition.
- **Users love:** replaces paper logs; accountability; several people working one list.
- **Users hate:** "really laggy" (snippet); "Predatory practices, and misleading sales techniques." (App Store, May 2025).

### Operandio (Australia)
- **What / who:** checklists, audits and food safety for multi-site groups. Quote-only. iPhone app 3.0★ (18).
- **Strengths:**
  - Shared tablet: tap your name, enter a PIN, automatic sign-out.
  - Required vs optional steps, with Skip.
  - "Raise action" from any step.
  - Offline ticking; deadlines and escalation.
  - Prep lists that managers review rather than staff submitting them.
- **Weaknesses:** built for head offices.
- **Users love:** support during the switch-over; "The app is so easy to use!"
- **Users hate:** errors in reports; "isn't wholly working" (snippet).

### Ottimate (formerly Plate IQ, US)
- **What / who:** invoice and bill-payment automation; claims 95% accuracy per line.
- **Strengths:** compares each line with the last price or contract; duplicate and risk flags; price history.
- **Users love:** time saved coding invoices.
- **Users hate:** "spend as much time trying to fix Plate IQ's mistakes as we are saving" (snippet); duplicates slipping through; cancellation.

### Dext, and Hubdoc / Xero capture
- **Dext:**
  - AU App Store 4.8★ (17K). A$33.58 a month for 250 documents and 5 users; reading individual lines costs extra. Typical processing about 30 minutes.
  - Users love: fast human support; rules.
  - Users hate: "Seems like they are changing the model in the background and using customers as testers." (Trustpilot, Oct 2026); slow at volume; no refunds.
- **Hubdoc** (owned by Xero):
  - Trustpilot 2.1 (18).
  - "These days it hardly processes invoices automatically." (Feb 2024)
- **Xero's own capture:** now in Australian plans. It asks you to approve before creating a record, and warns about duplicates.
- **Lesson:**
  - The owner may already photograph invoices for Xero. Later, push our confirmed invoice to Xero so nobody does it twice.
  - Our edge: each line becomes a stock item, quantity and unit price.

### Others, briefly
| App | What | Why it's worth knowing |
|---|---|---|
| Lixor | Voice bar counting | Offline; one order per supplier with "Send all"; 9 languages, no Vietnamese |
| Backbar | Free bar app | "cut the time it takes for monthly inventory in half"; needs signal to start or finish a count |
| Fillet for Chefs | Recipes + inventory, 4.7★ (664) | Last updated Apr 2024 |
| Tookstock | Generic inventory, 4.7★ (486) | "It lags when loading the inventory list"; a redesign added steps |
| Crunchtime Inventory | Enterprise counting | Crashed for some users after iOS 26 |
| Nory | UK/Ireland AI platform | "5 months later still unable to use the inventory side" (Trustpilot) |
| growyze | Stock app | Barcode counting with several staff at once |
| PantryHub | Melbourne-built | From A$39 per location (vendor) |
| Fresho | Produce wholesaler platform | Supplier invoices arrive as PDFs |
| Others seen once | Chefy, Stokd, Hosti, StockTake Online, Kitchen CUT, Lightspeed Inventory | Small or enterprise; not researched in depth |

---

## 5. What users say across the category

"Often", "sometimes" and "rare" are rough counts across about 40 sources read, not a statistical sample.

**Most praised**
1. Counting on a phone is much faster than paper: "cut the time… in half", "5x faster" (often).
2. No more typing invoices; they go straight into Xero (often, especially AU/NZ).
3. Seeing supplier price rises (sometimes, but the warmest praise).
4. Seeing recipe and food cost, with invoice prices updating recipe costs (sometimes).
5. Hard at first, worth it later (sometimes).
6. Counting offline, and several people counting at once (sometimes).
7. Fast, human support, mostly from small vendors.

**Most complained about**
1. **Setup never finishes, or the stock side never becomes usable.**
   - Nory: "5 months later still unable to use the inventory side".
   - Restoke: "allocate sufficient time".
   - 20–40 staff hours of setup, per an affiliate blog.
2. **Lost, unsaved or overwritten counts** (MarketMan, Craftable, MarginEdge, Restaurant365; Jolt sync).
3. **Too many clicks, a steep learning curve, confusing options** (Craftable, Restaurant365, Apicbase, Tookstock).
4. **Price, setup fees, contracts, automatic renewals, painful cancellation** (MarketMan, Jolt, Ottimate, Restaurant365, WISK, Restoke).
5. **The phone app is a cut-down companion, and key steps are web-only** (MarginEdge, Restaurant365, xtraCHEF, Craftable).
6. **Invoice misreads, duplicate items, slow turnaround** (xtraCHEF, Ottimate, MarginEdge 24–48 h, Hubdoc, Dext).
7. **Slow apps, bugs, crashes after iOS updates** (Crunchtime after iOS 26, Partender, Restoke, Jolt).
8. **Units:** imperial units, unnamed alternate units, pack sizes, a g/kg bug.
9. **Built for the US:** USD billing, US support hours, not available in Australia.
10. **Offline gaps:** needing signal to start or finish a count (Backbar).

**Why people quit** (ranked)
1. **The one person running it gets busy or leaves, and the data goes stale.** "By month 4, the software was running with stale data" (affiliate blog).
2. **Setup never reaches a usable state.**
3. **Software bought to force discipline.** A vendor: such operators "almost always cancel within a year".
4. **Cost against value for a single site.**
5. **A spreadsheet is good enough.**
6. **Billing and contract friction.**
7. **Upkeep never ends:** units, supplier substitutions, recipe changes.

**Context:** in Restaurant365's 2026 survey of US operators, only 4% named disconnected technology as their biggest challenge; staffing was 32.9% and food costs 29.7%. The app has to save time from day one.

**Jobs operators want done**
- Count fast, in the order you walk ("Count in the same order every time").
- Count part-used stock without guessing.
- Stop being "the same tired manager at midnight".
- Know what to order, and send it the way suppliers already take orders.
- Catch price rises and stop typing invoices.
- Know food cost weekly.
- **Used:** counts, invoices, price tracking, recipe costing.
- **Ignored:** predictive ordering, waste alerts, dashboards.

**Staff adoption**
- **What works:**
  - Train several people, and give each one an area.
  - Rotate who counts.
  - One owner spends about 30 minutes a day on it.
- **What fails:**
  - Long training (29% of independents cite it as a barrier).
  - A system that lives in one manager's head.

**Australia**
- Rising food and supply costs are the top worry:
  - 52% of operators cite them (Lightspeed AU 2026, vendor survey).
  - 93% found inflation challenging (Toast AU 2025, vendor survey).
- Square and Lightspeed dominate small venues. Square's ingredient-level stock arrived in April 2026, as a paid add-on.
- Xero is the hub; apps compete on pushing approved invoices into it.
- Produce wholesalers often email PDF invoices (Fresho).
- Invoices mix GST-free food with taxable lines (drinks, packaging). This is general knowledge; the research didn't verify it with the ATO.
- Metric units and AUD billing matter; US tools draw complaints on both.
- High staff turnover: a "retention gap" (Jobs and Skills Australia, via Hospitality Magazine, Nov 2024).

---

## 6. Good UI designs worth copying, by screen

**Counting**
- **Areas and progress:** areas in shelf order, each with % counted and a "done" state (Restaurant365, WISK, Supy).
- **Item status:** counted / not counted / saved offline / needs a look (Restaurant365).
- **Number entry:**
  - Big ± buttons and a keypad with +1, −1, +0.1, −0.1 (Craftable).
  - Tap the number to type it (WISK).
  - Next/Previous arrows, where Enter saves and moves on (Restaurant365).
  - One-tap "Out of stock" (xtraCHEF).
- **Units and partials:**
  - Packs + loose units, converted automatically (Supy, MarginEdge).
  - Part bottles: tap the fill level (Partender) or set % left (WISK).
- **Catching mistakes:**
  - Alerts against the last count (Restaurant365); automatic recount flags (Craftable).
  - On finish, blank rows ask "Count as 0 / Skip / Cancel" (Toast).
  - Review sorted by variance (Square).
- **Torch button** (Back Office).

**Offline and sync**
- A red cloud icon, "N unsynced" and a Sync button (Craftable).
- A per-item "not synced" icon (Restaurant365).
- An offline banner (Partender).
- A status line, the way Apple's Mail shows status in its toolbar (Apple).

**Ordering**
- One message per supplier, with "Send all" (Lixor).
- Delivery date, cut-off reminders and standing orders (Ordermentum).
- Status chips: Below Par / Out / In Stock / Not counted (xtraCHEF).

**Prep**
- Sub-recipes in dependency order with a toggle, and batching by shelf life (Galley).
- Enter what's on hand and the app says how much to prep, with a PAR-vs-prepped report (MarginEdge SmartPrep, Craftable).
- Due times, overdue alerts, N/A, and a manager sending a task back with a comment (Jolt).
- Required vs optional steps, Skip, and "Raise action" (Operandio).

**Recipes**
- One step at a time with a photo (Galley Recipe Book, meez, Crouton, Apple Design Award 2024).
- Scale by batches, yield or the limiting ingredient, with sensible units (meez).

**Invoices**
- **Review screen** (Galley):
  - photo beside the lines
  - confidence label
  - approval blocked until every line is resolved; fee and tax lines don't block
  - remembered matches and a duplicate check
  - "Reopen" to roll back
- **Unmatched lines:** match / create / ignore (Supy).
- **Capture:**
  - Guided photos: hold the phone parallel, add a page, blurry photos rejected (xtraCHEF).
  - Combine several pages into one invoice (Dext).
  - Apple's document camera.
- **Prices:** last price vs new price flagged (Ottimate, MarginEdge).

**Roles and devices**
- A PIN shared-device mode that hides money (MarginEdge).
- Name grid + PIN + automatic sign-out (Operandio).

---

## 7. iOS design best practice

[A] = Apple official · [3P] = third-party · *ours* = inference for this app. "HIG" means Apple's Human Interface Guidelines; the full links are in Part 8.

### 7.1 Checklist

**Navigation**
- **Tabs:**
  - At most 5 tabs, each with a one-word label and a filled SF Symbol. Tabs move between sections; actions belong in toolbars. [A] HIG Tab bars
  - Going past 5 hides content behind "More". Hoober: more than 4 bar items "is just asking for trouble". [3P]
  - Don't hide or disable a tab when its content is empty; explain why it's empty. *Ours:* set the role's tabs once at sign-in and never change them while the app runs. [A] + [3P] NN/g
  - Keep the tab bar monochrome; don't tint it FOH blue or BOH amber. [A] HIG Tab bars, Color
- **Toolbars:**
  - At most 3 groups.
  - One main action (Done/Save) in the prominent style, on the trailing side.
  - The standard Back chevron; titles under 15 characters.
  - [A] HIG Toolbars
- **Sheets:**
  - One at a time.
  - Cancel on the leading side, Done on the trailing side.
  - If someone swipes away unsaved changes, confirm first.
  - [A] HIG Sheets

**Lists and search**
- Grouped lists with section headers, and short row text. [A] HIG Lists and tables
- No A–Z index when rows have controls on the trailing edge (steppers). [A] HIG Lists and tables
- **Search:** filters as people type, with a placeholder that says what is searched ("Search items"). An optional scope bar (All / FOH / BOH) starts on the broadest option. [A] HIG Search fields
- Count sheets follow the shelves ("shelf-to-sheet"). [3P] Restaurant365

**Data entry**
- **Steppers:**
  - Only for small changes, paired with a field people can type into.
  - Large, well-spaced buttons; press-and-hold repeats.
  - Show the unit; disable a button at its limit.
  - [3P] NN/g; [A] HIG Steppers
- **Keypad:** the decimal pad has no Return key, so add a toolbar above it with Next/Done, and keep the field visible above the keyboard. [A] HIG Virtual keyboards
- **Number formats:** numbers are formatted for the phone's region. *Ours:* Vietnam-region phones use a decimal comma, so test it. [A] HIG Text fields
- **Defaults and validation:** offer choices instead of typing, prefill sensible defaults, validate straight away. [A] HIG Entering data

**Touch targets**
- **Apple minimums:** hit areas of at least 44×44 pt (28 pt is the absolute minimum). Leave about 12 pt around bordered controls and 24 pt around borderless ones. [A] HIG Buttons, Accessibility
- **Physical size:** at least 1 cm × 1 cm, larger for primary actions and for people on the move. *Ours:* 1 cm is about 60 pt. [3P] NN/g
- **Position on screen** [3P] Hoober:
  - Corners and edges need bigger targets than the centre.
  - Put key actions in the middle of the screen, and make whole rows tappable.
- **Gloves and wet hands:** bigger, wider-spaced buttons; instant feedback; test with the gloves staff actually wear. [3P]
- **Button styles** [A] HIG Buttons:
  - One or two prominent buttons per screen.
  - Destructive buttons are never the primary one.
  - Show a spinner inside a button while it works.
- Every swipe or gesture has a tap alternative. [A] HIG Accessibility

**Colour and dark mode**
- Use system colours. Custom FOH/BOH colours need light, dark and increased-contrast versions. [A] HIG Color
- Never rely on colour alone, and give each colour one meaning. [A] HIG Color, Accessibility
- **Contrast:**
  - At least 4.5:1 for text up to 17 pt; 3:1 for 18 pt or bold.
  - Aim for 7:1 for small text in custom colours.
  - [A] HIG Accessibility, Dark Mode
- Follow the phone's light/dark setting; don't add an in-app theme switch. [A] HIG Dark Mode

**Text**
- Use the built-in text styles with Dynamic Type: body 17 pt, minimum 11 pt, able to grow to at least 200%. Avoid Light and Thin weights. [A] HIG Typography, Accessibility
- At large text sizes, stack vertically (item name above the controls) and let rows grow. [A] HIG Typography, Layout

**Icons**
- SF Symbols: filled in tab bars, outline in toolbars. [A] HIG SF Symbols
- Keep text labels next to icons; very few icons are universally understood. [3P] NN/g
- *Ours:* for key actions (Scan invoice, Share order), use labelled buttons on the screen.
- Give every icon an accessibility label. [A]

**Haptics and feedback**
- **Haptics** [A] HIG Playing haptics:
  - Use system haptics for their meaning: success (saved, order sent), warning, error (sync failed), selection.
  - Use them sparingly, and never as the only signal.
- **Status and alerts** [A] HIG Feedback, Alerts:
  - Show status next to the content (like Mail's toolbar status), not in pop-ups.
  - No alerts at launch.
  - Alerts only for rare actions that can't be undone; offer Undo for common ones.
  - Button titles are verbs ("Delete Item"), never Yes/No.
- Don't use messages that disappear on a timer for important information. [A] HIG Accessibility

**Accessibility and wording**
- Label everything for VoiceOver. Respect Reduce Motion. Test with Reduce Transparency and Increase Contrast on (they change the glass). [A]
- **Wording** [A] HIG Writing:
  - Plain words and one fixed term per idea; verbs on buttons; "tap", not "click".
  - Errors next to the field, saying how to fix them.
  - Empty screens that point to the next action.
- Use the word people already use, and names that work across languages. [A] WWDC26
- Plain language helps second-language readers: common words, sentences of 15–20 words. [3P] NN/g

**Loading, progress and offline**
- Show saved content immediately and let people keep working while it updates. [A] HIG Loading
- **Progress** [A] HIG Progress indicators:
  - Describe the task ("Reading invoice…", not "Loading"), keep the indicator moving, and offer Cancel.
  - Refresh automatically rather than relying on pull-to-refresh.
- After a relaunch, return to the same list and scroll position. [A] HIG Launching
- **Offline is not an error** [3P] Google Open Health Stack, web.dev:
  - Show offline → syncing → done ✓ → failed (with the cause and the fix).
  - Reassure that work is saved; show "last updated"; offer "Sync now".
  - Never make people wait on the network.

**Sign-in and accounts**
- Explain on the sign-in screen why an account is needed. Use a secure password field that is never prefilled. [A] HIG Managing accounts, Text fields
- If Face ID is added, label it "Sign In with Face ID"; passkeys are Apple's preferred option if sign-in changes later. [A]
- Keep any introduction short and optional; show tips next to the control they explain (TipKit). [A] HIG Onboarding
- Account deletion must be possible inside the app. Say how long it takes, and confirm when it's done. [A] HIG Managing accounts; Offering account deletion

**Camera and photos**
- **Camera permission:**
  - Ask the first time someone taps Scan invoice.
  - The permission text is one specific sentence.
  - A screen shown before the system prompt may only have "Continue".
  - [A] HIG Privacy
- The system photo picker needs no Photos permission. Apple's document camera scans paper page by page. [A] PhotosPicker, VisionKit
- **Multi-step review:** show the camera full screen. Keep Done inactive until the review is finished, and confirm before discarding. [A] HIG Modality, Sheets
- If the camera is refused, offer "Choose photo" and a button that opens Settings. [A] App Store Guideline 5.1.1(iv)

### 7.2 iOS 26/27 and Liquid Glass
- **What iOS 26 changed (Liquid Glass)** [A]:
  - Tab bars float on glass, can shrink while scrolling, and can have a search tab.
  - Search moves to the bottom.
  - Toolbar items sit in grouped glass capsules.
  - Half-height sheets are inset from the screen edges.
  - New glass button styles; scroll-edge effects replace solid bar backgrounds.
- **Apple's rules for glass** [A] HIG Materials; Adopting Liquid Glass:
  - Glass only for navigation and controls, never for content.
  - Prefer standard components, and remove custom bar backgrounds.
  - Use colour sparingly, tinting only the one main action.
- **iOS 27** (released 14 Sep 2026):
  - Glass is easier to read (better blur, a clear-to-tinted slider) and adapts to Reduce Transparency and Increase Contrast. [3P] MacRumors
  - Building with the iOS 27 SDK removes the option to opt out of Liquid Glass. [A] Apple Developer Forums
- **Reported problems** [3P] NN/g:
  - low contrast over content
  - controls that move or shrink
  - crowded targets
  - search moved to the bottom
  - back buttons that lost the previous screen's name

  *Ours:* use standard components, don't turn on tab-bar shrinking, and keep controls in fixed places.
- **Adoption:**
  - iOS 26 was on 79% of all iPhones in June 2026 (Apple). [A]
  - About 93% ran iOS 26 or 27 at the end of November 2026 (TelemetryDeck). [3P]
  - iPhone 11 / SE (2nd gen) and later can run both. [A]
- **Recommendation:** minimum iOS 26 (G1).

### 7.3 App Store and distribution

**Rules that apply to us** [A] App Store Review Guidelines
- 2.1(a): give App Review demo Staff and Owner logins with sample data (H3).
- 5.1.1(v): account deletion in the app. There is no exemption for accounts an employer creates (F2).
- 4.8: Sign in with Apple is **not** required when the app only uses its own email and password accounts. Adding "Sign in with Google" would change that.
- 5.1.2(i): clearly disclose, and get permission for, sharing personal data with third-party AI (H2).
- 5.1.1(i): privacy policy in the app and in App Store Connect, plus the App Privacy answers.
- Privacy manifests are required for listed SDKs, and Firebase's are on the list.

**Ways to distribute**

| Route | Fit | Trade-offs |
|---|---|---|
| Public App Store | Poor | Anyone can find it, but only staff can use it |
| **Unlisted** | Good: Apple lists employee resources as a fit | Full App Review; reachable only by link; anyone with the link can install it, so sign-in stays essential |
| Custom app (Apple Business) | Possible | Needs a verified Apple Business account; delivered by device management or redemption codes; awkward on personal phones |
| TestFlight | Pilot only | Up to 10,000 external testers via a link after the first build is reviewed; builds expire after 90 days |
| Ad Hoc | Developer use | 100 devices per year, each registered by hand |
| Enterprise | Not eligible | Requires 100+ employees |

**Recommendation:** a TestFlight pilot, then Unlisted (H1).

---

## 8. Research limits and sources

**Limits**
- **Blocked sites:**
  - G2, Capterra, GetApp, Software Advice and TrustRadius returned 403.
  - Reddit was not available to the research tools.
  - ChefTalk charged bots (402).
  - Anything from these is from search-result snippets, marked *(snippet)*. Check the wording before quoting it publicly.
- **Search quota:** it ran out during each of the five research passes. There is little or no Reddit or YouTube evidence, and some smaller apps were found through App Store links rather than search.
- **Ratings and dates:** many App Store ratings rest on few reviews. Reviews from before 2023 are marked "old". Dates shown without a year come from App Store pages.
- **Marketing:** vendor and competitor sources are flagged where used: WISK's comparison pages, Connecteam (Jolt pricing), PantryHub, Chefy, restaurantvelocity, smartrestaurantowner, restroscout.
- **Prices:** as published on 7 Dec 2026. "$" without a currency means the vendor didn't state one.

**Competitor sources (main pages used)**
- Restoke: https://apps.apple.com/au/app/restoke/id1561594249 · https://restoke.ai/pricing · https://www.trustpilot.com/review/restoke.ai · https://apps.xero.com/au/app/restoke
- Square: https://squareup.com/au/en/point-of-sale/restaurants/pricing · https://squareup.com/au/en/press/square-restaurant-inventory-marketman · https://squareup.com/help/au/en/article/8629-beta-track-ingredient-costs-with-square-recipes · https://squareup.com/help/au/en/article/8249-conduct-full-inventory-counts-with-square-for-retail · https://community.squareup.com/t5/Orders-Menu-Items-Catalog/Ingredient-Tracking/td-p/819235
- Supy: https://supy.io/en-au/product-features/stock-counting · https://supy.io/supy-pricing · https://apps.xero.com/au/app/supy-accounting-integration · https://apps.apple.com/au/app/supy/id1544652630
- Ordermentum: https://apps.apple.com/au/app/ordermentum/id1271283718 · https://www.ordermentum.com/pricing · https://www.ordermentum.com/venue/features/pro · https://help.ordermentum.com/venue/en/articles/9186945-how-to-place-an-order-in-the-ordermentum-app
- MarketMan: https://apps.apple.com/au/app/marketman/id691193993 · https://www.marketman.com/pricing · https://www.marketman.com/blog/mobile-inventory-counting-software · https://www.trustpilot.com/review/marketman.com
- WISK: https://wisk.ai/price · https://apps.apple.com/us/app/wisk/id1077887014 · https://help.wisk.ai/en/articles/6473414-starting-a-new-inventory-count · https://www.wisk.ai/faqs/wifi-wisk
- Craftable: https://help.craftable.com/learning/inventory-app · https://help.craftable.com/learning/flagging-audit-items-for-recount · https://help.craftable.com/learning/production-preps · https://apps.apple.com/us/app/craftable-inventory/id1633413960
- MarginEdge: https://apps.apple.com/us/app/marginedge/id1591999728 · https://www.marginedge.com/pricing · https://www.marginedge.com/smartprep · https://www.marginedge.com/blog/h1-2026-product-release-notes
- Restaurant365: https://docs.restaurant365.com/docs/mobile-inventory-counts-overview · https://docs.restaurant365.com/docs/inventory-count-screens-mobile · https://docs.restaurant365.com/docs/review-inventory-count-variances-on-the-r365-app · https://docs.restaurant365.com/docs/enter-an-inventory-count-mobile
- Toast: https://support.toasttab.com/en/article/xtraCHEF-Mobile-Inventory · https://support.toasttab.com/en/article/Get-Started-with-Toast-Inventory · https://support.toasttab.com/en/article/Toast-IQ-Inventory-FAQ · https://apps.apple.com/us/app/xtrachef/id988380179
- Apicbase: https://get.apicbase.com/ · https://apps.apple.com/au/app/apicbase/id1553503445
- Back Office by BEP (Orderly): https://getorderly.com/ · https://apps.apple.com/us/app/orderly/id1052327727
- Partender: https://apps.apple.com/au/app/partender-bar-inventory/id726829071
- meez: https://www.getmeez.com/pricing · https://www.getmeez.com/scaling · https://intercom.help/getmeez/en/articles/5725098-invoice-processing-service
- Galley: https://support.galleysolutions.com/how-the-production-planner-works · https://support.galleysolutions.com/how-do-i-upload-and-process-invoices-in-galley-with-ai · https://support.galleysolutions.com/how-does-the-invoice-data-matching-work · https://www.galleysolutions.com/recipe-book
- Jolt: https://apps.apple.com/us/app/jolt/id1440535681 · https://help.smartsense.co/en/articles/9671370-auditing-a-list-in-the-jolt-web-app · https://help.smartsense.co/en/articles/9655061-how-to-configure-list-notifications-in-jolt
- Operandio: https://operandio.com/ · https://help.operandio.com/articles/9833014475-how-to-access-operandio-using-a-kiosk-device · https://help.operandio.com/articles/6334693038-completing-checklists-skipping-steps-raising-action-items
- Ottimate: https://ottimate.com/feature/catch-cost-discrepancies/ · https://www.capterra.com/p/148741/Plate-IQ/reviews/ (snippet)
- Dext, Hubdoc, Xero: https://dext.com/au/business/pricing · https://help.dext.com/en/articles/106054-how-long-does-the-document-extraction-take-in-dext · https://www.trustpilot.com/review/dext.com · https://www.trustpilot.com/review/hubdoc.com · https://www.xero.com/au/accounting-software/capture-data-with-hubdoc/
- Others: Lixor https://apps.apple.com/us/app/lixor-bar-inventory-by-voice/id6747053861 · Backbar https://apps.apple.com/us/app/backbar/id1461796151 and https://www.getbackbar.com/support/can-i-take-inventory-with-no-internet-connection · Fillet https://apps.apple.com/us/app/fillet-for-chefs-cost-recipes/id696313628 · Tookstock https://apps.apple.com/us/app/tookstock-inventory-tracker/id1437752429 · Crunchtime https://apps.apple.com/us/app/crunchtime-inventory/id6504833048 · Nory https://www.trustpilot.com/review/nory.ai · Fresho https://apps.xero.com/au/app/fresho · PantryHub https://pantryhub.com.au/

**Category and surveys**
- Restaurant365 2026 mid-year survey: https://s3.amazonaws.com/media.mediapost.com/uploads/R365-Guide-State-of-the-Restaurant-Industry-2026-Midyear-Insights.pdf
- Lightspeed Australia 2026 (vendor): https://www.lightspeedhq.com/au/hospitality-report-2026/
- SpotOn 2023 via Hospitality Technology: https://hospitalitytech.com/study-75-independent-restaurants-plan-adopt-new-technology-2023
- Hospitality Magazine, retention gap: https://hospitalitymagazine.com.au/retention-gap-drives-hospitality-staff-shortages
- restroscout (affiliate): https://restroscout.com/why-restaurant-inventory-breaks
- smartrestaurantowner (affiliate): https://smartrestaurantowner.com/blog/ai-inventory-management-restaurants
- restaurantvelocity (vendor): https://restaurantvelocity.com/blog/restaurant-inventory-management/
- Founder blog on counting: https://www.madison-collective.com/post/two-hours-a-pencil-and-a-half-empty-bottle-of-vodka

**Apple**
- Human Interface Guidelines (HIG): https://developer.apple.com/design/human-interface-guidelines/ (pages: tab-bars, toolbars, sheets, lists-and-tables, search-fields, steppers, virtual-keyboards, text-fields, entering-data, buttons, accessibility, color, dark-mode, typography, layout, sf-symbols, playing-haptics, feedback, alerts, action-sheets, writing, loading, progress-indicators, launching, managing-accounts, onboarding, privacy, modality, materials)
- Adopting Liquid Glass: https://developer.apple.com/documentation/TechnologyOverviews/adopting-liquid-glass
- App Store Review Guidelines: https://developer.apple.com/app-store/review/guidelines/
- Offering account deletion: https://developer.apple.com/support/offering-account-deletion-in-your-app/
- Unlisted app distribution: https://developer.apple.com/support/unlisted-app-distribution/
- Custom apps: https://developer.apple.com/business/custom-apps
- TestFlight: https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview
- Enterprise program: https://developer.apple.com/programs/enterprise/
- Upcoming requirements: https://developer.apple.com/support/upcoming-requirements/
- Third-party SDK requirements: https://developer.apple.com/support/third-party-SDK-requirements/
- iOS usage: https://developer.apple.com/support/app-store/
- Supported iPhone models: https://support.apple.com/guide/iphone/supported-models-iphe3fa5df43/ios
- PhotosPicker privacy: https://developer.apple.com/documentation/photokit/delivering-an-enhanced-privacy-experience-in-your-photos-app
- Document camera: https://developer.apple.com/documentation/visionkit/vndocumentcameraviewcontroller
- WWDC26 sessions: https://developer.apple.com/videos/play/wwdc2026/269/ · https://developer.apple.com/videos/play/wwdc2026/290/
- Crouton (Apple Design Award): https://developer.apple.com/news/?id=9x75y43e

**Third-party design**
- NN/g: https://www.nngroup.com/articles/liquid-glass/ · https://www.nngroup.com/articles/input-steppers/ · https://www.nngroup.com/articles/touch-target-size/ · https://www.nngroup.com/articles/icon-usability/ · https://www.nngroup.com/articles/plain-language-experts/
- Hoober, touch: https://www.uxmatters.com/mt/archives/2017/07/design-for-fingers-touch-and-people-part-3.php
- Gloved operation: https://azbigmedia.com/business/how-to-design-interfaces-for-gloved-operation/
- Offline UX: https://web.dev/articles/offline-ux-design-guidelines · https://developers.google.com/open-health-stack/design/offline-sync-guideline
- iOS 27 glass changes: https://www.macrumors.com/2026/06/10/how-liquid-glass-is-changing-in-ios-27/
- iOS version share: https://telemetrydeck.com/survey/apple/iOS/majorSystemVersions/
