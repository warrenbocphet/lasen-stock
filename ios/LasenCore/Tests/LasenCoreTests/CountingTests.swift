import Foundation
import Testing
@testable import LasenCore

private let mon = LocalDate(iso: "2026-12-07")!
private func d(_ iso: String) -> LocalDate { LocalDate(iso: iso)! }
private func q(_ s: String) -> Qty { Qty(s)! }
private let en = Locale(identifier: "en_AU")

private func delivery(_ qty: Qty, _ supplier: String? = "Fresh Veg Co", at: Date = Date(timeIntervalSince1970: 1000)) -> Delivery {
    Delivery(itemId: "i", date: mon, qty: qty, supplierName: supplier, confirmedAt: at)
}

@Suite("Opening pre-fill (spec §6.2)")
struct PrefillTests {
    @Test func usesYesterdaysClosing() {
        let c = Stock.lastClosing(before: mon, closings: [d("2026-12-06"): 3, d("2026-12-05"): 9])
        #expect(c?.date == d("2026-12-06"))
        #expect(c?.qty == 3)
    }

    @Test func mondayUsesFridayWhenClosedOnWeekends() {
        let c = Stock.lastClosing(before: mon, closings: [d("2026-12-04"): 5])
        #expect(c?.date == d("2026-12-04"))
    }

    @Test func looksBackSevenDaysOnly() {
        #expect(Stock.lastClosing(before: mon, closings: [d("2026-11-30"): 5])?.qty == 5)   // 7 days back
        #expect(Stock.lastClosing(before: mon, closings: [d("2026-11-29"): 5]) == nil)      // 8 days back
    }

    @Test func ignoresTodaysOwnClosing() {
        #expect(Stock.lastClosing(before: mon, closings: [mon: 4]) == nil)
    }

    @Test func prefillAddsDeliveries() {
        #expect(Stock.openingPrefill(lastClosing: 3, deliveries: [delivery(20)]) == 23)
        #expect(Stock.openingPrefill(lastClosing: nil, deliveries: [delivery(20)]) == 20)
        #expect(Stock.openingPrefill(lastClosing: 3, deliveries: []) == 3)
        #expect(Stock.openingPrefill(lastClosing: nil, deliveries: []) == nil)
        #expect(Stock.openingPrefill(lastClosing: .zero, deliveries: []) == .zero)
    }

    @Test func sourceLine() {
        let c = (date: d("2026-12-06"), qty: Qty(3))
        #expect(Stock.prefillSource(lastClosing: c, deliveries: [delivery(20)], today: mon, locale: en)
                == "Pre-filled · Closing 3 + delivered 20 (Fresh Veg Co)")
        #expect(Stock.prefillSource(lastClosing: c, deliveries: [], today: mon, locale: en) == "Pre-filled · Closing 3")
        #expect(Stock.prefillSource(lastClosing: (d("2026-12-04"), q("2.5")), deliveries: [], today: mon, locale: en)
                == "Pre-filled · Closing 2.5 (Fri 4 Dec)")
        #expect(Stock.prefillSource(lastClosing: nil, deliveries: [delivery(5), delivery(5), delivery(2, "Saigon Pantry")], today: mon, locale: en)
                == "Pre-filled · delivered 10 (Fresh Veg Co) + delivered 2 (Saigon Pantry)")
        #expect(Stock.prefillSource(lastClosing: nil, deliveries: [], today: mon) == nil)
    }
}

@Suite("Opening stock and usage")
struct OpeningStockTests {
    let countedAt = Date(timeIntervalSince1970: 5000)

    func opening(_ v: Qty?, state: CountState = .confirmed) -> CountEntry {
        CountEntry(itemId: "i", date: mon, kind: .opening, value: v, state: state, countedBy: "linh", countedAt: countedAt)
    }

    @Test func confirmedOpeningIsUsed() {
        #expect(Stock.openingStock(opening: opening(4), prefill: 9, deliveries: []) == 4)
    }

    @Test func deliveryConfirmedBeforeTheCountIsAlreadyOnTheShelf() {
        let early = delivery(20, at: countedAt.addingTimeInterval(-60))
        #expect(Stock.openingStock(opening: opening(24), prefill: 23, deliveries: [early]) == 24)
    }

    @Test func deliveryConfirmedAfterTheCountIsAdded() {
        let late = delivery(20, at: countedAt.addingTimeInterval(600))
        #expect(Stock.openingStock(opening: opening(4), prefill: 3, deliveries: [late]) == 24)
    }

    @Test func noOpeningCountUsesPrefill() {
        #expect(Stock.openingStock(opening: nil, prefill: 23, deliveries: [delivery(20)]) == 23)
        #expect(Stock.openingStock(opening: opening(nil, state: .skipped), prefill: 7, deliveries: []) == 7)
        #expect(Stock.openingStock(opening: nil, prefill: nil, deliveries: []) == nil)
    }

    @Test func zeroedOpeningCountsAsZero() {
        #expect(Stock.openingStock(opening: opening(.zero, state: .zeroed), prefill: 5, deliveries: []) == .zero)
    }

    @Test func used() {
        #expect(Stock.used(openingStock: 4, closing: q("2.5")) == q("1.5"))
        #expect(Stock.used(openingStock: nil, closing: 1) == nil)
        #expect(Stock.used(openingStock: 1, closing: nil) == nil)
        #expect(Stock.used(openingStock: 1, closing: 3) == -2)   // stock went up: flagged in Cost
    }
}

@Suite("Count checks (spec §6.4)")
struct CountCheckTests {
    func check(_ kind: CountKind, _ value: Qty, expected: Qty?, delivered: Bool = false) -> CountCheck? {
        CountCheck.evaluate(kind: kind, value: value, expected: expected, deliveredToday: delivered)
    }

    @Test func noExpectedAmountNoCheck() {
        #expect(check(.closing, 0, expected: nil) == nil)
        #expect(check(.opening, 100, expected: nil) == nil)
    }

    @Test func rule1Out() {
        #expect(check(.closing, 0, expected: 3) == .out(expected: 3))
        #expect(check(.opening, 0, expected: 3) == .out(expected: 3))
        #expect(check(.closing, 0, expected: 0) == nil)
    }

    @Test func rule2MuchMore() {
        #expect(check(.opening, 7, expected: 3) == .muchMore(expected: 3))
        #expect(check(.closing, 25, expected: q("2.5")) == .muchMore(expected: q("2.5")))   // typed 25 for 2.5
        // More than double but less than 1 unit more: small amounts are fine.
        #expect(check(.opening, q("0.5"), expected: q("0.2")) == nil)
        #expect(check(.opening, 6, expected: 3) == nil)    // exactly double is fine
    }

    @Test func rule3LessThanHalfOnOpeningOnly() {
        #expect(check(.opening, 1, expected: 3) == .lessThanHalf)
        #expect(check(.opening, q("1.5"), expected: 3) == nil)    // exactly half is fine
        #expect(check(.closing, 1, expected: 3) == nil)          // using stock during the day is normal
    }

    @Test func rule4HigherThanOpeningOnClosingOnly() {
        #expect(check(.closing, 4, expected: 3) == .higherThanOpening)
        #expect(check(.closing, 4, expected: 3, delivered: true) == nil)
        #expect(check(.closing, 3, expected: 3) == nil)
        #expect(check(.opening, 4, expected: 3) == nil)
    }

    @Test func firstMatchingRuleWins() {
        // 10 vs 3 on closing matches rule 2 and rule 4: rule 2 is shown.
        #expect(check(.closing, 10, expected: 3) == .muchMore(expected: 3))
    }

    @Test func messages() {
        #expect(CountCheck.out(expected: 3).message(unit: "kg", locale: en) == "Out? Expected 3 kg")
        #expect(CountCheck.muchMore(expected: q("2.5")).message(unit: "kg", locale: en) == "Much more than expected (2.5 kg). Typo?")
        #expect(CountCheck.lessThanHalf.message(unit: "kg") == "Less than half of last closing")
        #expect(CountCheck.higherThanOpening.message(unit: "kg") == "Higher than opening. Missing invoice?")
    }
}

@Suite("Concurrent counting (spec §6.5)")
struct ConcurrentCountingTests {
    let now = Date(timeIntervalSince1970: 100_000)

    func entry(by: String?, value: Qty?, minutesAgo: Double = 1, item: String = "i") -> CountEntry {
        CountEntry(itemId: item, date: mon, kind: .closing, value: value, countedBy: by,
                   countedAt: now.addingTimeInterval(-minutesAgo * 60))
    }

    @Test func overwritingSomeoneElsesValueIsRecorded() {
        let change = entry(by: "linh", value: q("2.5")).change(writing: 2, by: "minh", at: now)
        #expect(change == CountChange(from: q("2.5"), to: 2, by: "minh", at: now))
    }

    @Test func changingYourOwnValueIsNotRecorded() {
        #expect(entry(by: "minh", value: q("2.5")).change(writing: 2, by: "minh", at: now) == nil)
    }

    @Test func sameValueOrEmptyIsNotAChange() {
        #expect(entry(by: "linh", value: 2).change(writing: 2, by: "minh", at: now) == nil)
        #expect(entry(by: "linh", value: nil).change(writing: 2, by: "minh", at: now) == nil)
    }

    @Test func earlierChangeIsKeptWhenYouEditYourOwnValue() {
        var e = entry(by: "minh", value: 2)
        e.lastChange = CountChange(from: q("2.5"), to: 2, by: "minh", at: now)
        #expect(e.change(writing: 1, by: "minh", at: now) == e.lastChange)
    }

    @Test func othersCountingRecently() {
        let entries = [entry(by: "minh", value: 1, minutesAgo: 1), entry(by: "linh", value: 1, minutesAgo: 2),
                       entry(by: "thao", value: 1, minutesAgo: 30), entry(by: "me", value: 1)]
        #expect(CountFlow.othersCounting(entries: entries, me: "me", now: now) == ["minh", "linh"])
        #expect(CountFlow.othersLabel(["Minh"]) == "Minh is counting too")
        #expect(CountFlow.othersLabel(["Minh", "Linh"]) == "Minh and Linh are counting too")
        #expect(CountFlow.othersLabel(["a", "b", "c"]) == "3 others are counting too")
        #expect(CountFlow.othersLabel([]) == nil)
    }

    @Test func documentIdIsStable() {
        #expect(CountEntry.documentId(date: mon, kind: .closing, itemId: "i_onion") == "2026-12-07_closing_i_onion")
    }

    @Test func skippedIsNotCounted() {
        var e = entry(by: "minh", value: nil)
        e.state = .skipped
        #expect(!e.isCounted)
        #expect(entry(by: "minh", value: .zero).isCounted)
    }
}

@Suite("Next item to count")
struct NextUncountedTests {
    let order = ["a", "b", "c", "d"]

    @Test func goesDownTheList() {
        #expect(CountFlow.nextUncounted(after: "a", order: order, counted: ["a"]) == "b")
        #expect(CountFlow.nextUncounted(after: "a", order: order, counted: ["a", "b"]) == "c")
    }

    @Test func wrapsToEarlierUncountedItems() {
        #expect(CountFlow.nextUncounted(after: "d", order: order, counted: ["c", "d"]) == "a")
    }

    @Test func nilWhenEverythingIsCounted() {
        #expect(CountFlow.nextUncounted(after: "d", order: order, counted: Set(order)) == nil)
    }

    @Test func currentItemIsNeverNext() {
        // Saving an empty keypad leaves the current item uncounted; don't loop back to it.
        #expect(CountFlow.nextUncounted(after: "b", order: order, counted: ["a", "c", "d"]) == nil)
    }

    @Test func startsAtTopWithoutCurrent() {
        #expect(CountFlow.nextUncounted(after: nil, order: order, counted: ["a"]) == "b")
        #expect(CountFlow.nextUncounted(after: "gone", order: order, counted: []) == "a")
    }
}

@Suite("Keypad (spec §10.2)")
struct KeypadTests {
    @Test func typingDigitsAndDecimal() {
        var k = KeypadState()
        k.digit(2); k.decimal(); k.digit(5)
        #expect(k.total == q("2.5"))
        #expect(k.display(locale: en) == "2.5")
        #expect(k.display(locale: Locale(identifier: "vi_VN")) == "2,5")
    }

    @Test func emptyMeansNothingToSave() {
        let k = KeypadState()
        #expect(k.total == nil)
        #expect(k.display() == "–")
        #expect(!k.hasInput)
    }

    @Test func leadingDecimalAndZero() {
        var k = KeypadState()
        k.decimal(); k.digit(7)
        #expect(k.total == q("0.7"))
        var z = KeypadState()
        z.digit(0)
        #expect(z.total == .zero)
        z.digit(5)
        #expect(z.total == 5)        // "0" then "5" is 5, not "05"
    }

    @Test func limits() {
        var k = KeypadState()
        for _ in 0..<9 { k.digit(9) }
        #expect(k.total == 999_999)
        var m = KeypadState()
        m.digit(1); m.decimal(); m.decimal(); m.digit(1); m.digit(2); m.digit(3); m.digit(4)
        #expect(m.total == q("1.123"))
        m.digit(11)
        #expect(m.total == q("1.123"))
    }

    @Test func backspace() {
        var k = KeypadState()
        k.digit(1); k.digit(2); k.backspace()
        #expect(k.total == 1)
        k.backspace(); k.backspace()
        #expect(k.total == nil)
        var z = KeypadState()
        z.decimal(); z.backspace()
        #expect(!z.hasInput)          // "0." → "0" → cleared
    }

    @Test func fractions() {
        var k = KeypadState()
        k.digit(2); k.fraction(1)
        #expect(k.total == q("2.25"))
        k.fraction(3)
        #expect(k.total == q("2.75"))
        var e = KeypadState()
        e.fraction(2)
        #expect(e.total == q("0.5"))
        var bad = KeypadState()
        bad.fraction(4)
        #expect(!bad.hasInput)
    }

    @Test func packs() {
        var k = KeypadState(packSize: 10)
        k.addPack(); k.addPack(); k.digit(3)
        #expect(k.total == 23)
        #expect(k.sumLine(packName: "carton", unit: "kg", locale: en) == "2 carton + 3 kg = 23 kg")
        k.removePack()
        #expect(k.total == 13)
        k.removePack(); k.removePack()
        #expect(k.packCount == 0)
        #expect(k.sumLine(packName: "carton", unit: "kg") == nil)
    }

    @Test func packsOnly() {
        var k = KeypadState(packSize: 24)
        k.addPack()
        #expect(k.total == 24)
        #expect(k.display() == "0")
        #expect(k.sumLine(packName: "tray", unit: "can", locale: en) == "1 tray = 24 can")
    }

    @Test func noPackSizeIgnoresPackButtons() {
        var k = KeypadState()
        k.addPack()
        #expect(!k.hasInput)
    }

    @Test func clear() {
        var k = KeypadState(packSize: 5)
        k.addPack(); k.digit(1); k.clear()
        #expect(!k.hasInput)
        #expect(k.packSize == 5)
    }
}

@Suite("A day's counts")
struct DayCountsTests {
    let t0 = Date(timeIntervalSince1970: 50_000)

    func e(_ item: String, _ date: String, _ kind: CountKind, _ v: Qty?, state: CountState = .confirmed,
           checked: Bool = false, at: Date? = nil) -> CountEntry {
        CountEntry(itemId: item, date: d(date), kind: kind, value: v, state: state, countedBy: "linh",
                   countedAt: at ?? t0, checkConfirmed: checked)
    }

    var day: DayCounts {
        DayCounts(date: mon, entries: [
            e("onion", "2026-12-04", .closing, 9),        // Friday
            e("onion", "2026-12-06", .closing, 3),        // Sunday (most recent)
            e("onion", "2026-12-07", .opening, 4, at: t0),
            e("onion", "2026-12-07", .closing, 0),
            e("chilli", "2026-12-04", .closing, 2),
            e("chilli", "2026-12-07", .closing, 7),
            e("salt", "2026-12-06", .closing, nil, state: .skipped),
            e("salt", "2026-12-07", .opening, nil, state: .skipped),
            e("old", "2026-11-20", .closing, 5),          // too old
            e("mint", "2026-12-07", .closing, 0, checked: true),
        ], deliveries: [
            Delivery(itemId: "chilli", date: mon, qty: 5, supplierName: "Fresh Veg Co", confirmedAt: t0),
            Delivery(itemId: "onion", date: mon, qty: 10, supplierName: "Fresh Veg Co", confirmedAt: t0.addingTimeInterval(600)),
            Delivery(itemId: "onion", date: d("2026-12-06"), qty: 99, supplierName: "Other day", confirmedAt: t0),
        ])
    }

    @Test func prefillUsesMostRecentClosingPlusTodaysDeliveries() {
        #expect(day.prefill("onion") == 13)            // 3 (Sun) + 10 delivered today; other day's delivery ignored
        #expect(day.prefill("chilli") == 7)            // 2 (Fri) + 5
        #expect(day.prefill("salt") == nil)            // skipped closing isn't a number
        #expect(day.prefill("old") == nil)
        #expect(day.prefillSource("chilli", locale: en) == "Pre-filled · Closing 2 (Fri 4 Dec) + delivered 5 (Fresh Veg Co)")
    }

    @Test func openingStockAddsDeliveriesAfterTheCount() {
        #expect(day.openingStock("onion") == 14)        // counted 4, then 10 delivered later
        #expect(day.openingStock("chilli") == 7)        // no opening count: pre-fill
    }

    @Test func expectedAndChecks() {
        #expect(day.expected("onion", .closing) == 14)
        #expect(day.check("onion", .closing) == .out(expected: 14))
        // Chilli closing 7 vs opening 7: fine.
        #expect(day.check("chilli", .closing) == nil)
        // "It's right" hides the warning.
        #expect(day.check("mint", .closing) == nil)
        // Opening onion 4 vs pre-fill 13: less than half.
        #expect(day.check("onion", .opening) == .lessThanHalf)
    }

    @Test func prefilledOnlyWhenNoOpeningCount() {
        #expect(!day.isPrefilled("onion"))
        #expect(day.isPrefilled("chilli"))
        #expect(!day.isPrefilled("salt"))
    }

    @Test func countedAndHandled() {
        #expect(day.counted(.closing) == ["onion", "chilli", "mint"])
        #expect(day.counted(.opening) == ["onion"])
        #expect(day.handled(.opening) == ["onion", "salt"])
    }

    @Test func used() {
        #expect(day.used("onion") == 14)               // 14 opening stock − 0 closing
        #expect(day.used("chilli") == .zero)
        #expect(day.used("salt") == nil)
    }
}
