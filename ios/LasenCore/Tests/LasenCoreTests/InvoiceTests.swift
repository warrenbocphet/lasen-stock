import Foundation
import Testing
@testable import LasenCore

@Suite("Invoice text (same vectors as the server)")
struct InvoiceTextTests {
    @Test func normaliseMatchesServer() {
        // Keep in sync with firebase/functions/src/invoice/postprocess.test.ts
        #expect(InvoiceText.normalise("CHIPS 3/8 CUT 2X10KG CTN ... 1 $42.00") == "chips cut 2x10kg ctn")
        #expect(InvoiceText.normalise("BEEF BRISKET 2 x 10KG CTN") == "beef brisket 10kg ctn")
        #expect(InvoiceText.normalise("  Ớt   đỏ  1kg ") == "ớt đỏ 1kg")
        #expect(InvoiceText.normalise("12 34.50") == "")
    }

    @Test func matchIds() {
        #expect(InvoiceText.matchId(supplierId: "sup_veg", rawText: "LONG RED CHILLI 1 BOX") == "sup_veg_long_red_chilli_box")
        #expect(InvoiceText.matchId(supplierId: "s", rawText: "12 $4") == nil)
    }
}

@Suite("Invoice review (spec §10.6)")
struct InvoiceReviewTests {
    let mon = LocalDate(iso: "2026-12-07")!

    func l(_ i: Int, _ type: InvoiceLineType = .product, item: String? = "x", _ r: LineResolution = .matched, qty: Qty? = 1) -> ReviewLine {
        ReviewLine(index: i, type: type, itemId: item, resolution: r, qty: qty)
    }

    @Test func everyProductLineNeedsADecision() {
        let lines = [l(0), l(1, item: nil, .pending, qty: nil), l(2, .freight, item: nil, .none, qty: nil)]
        #expect(InvoiceReview.linesNeedingChoice(lines) == 1)
        #expect(!InvoiceReview.canConfirm(lines))
        #expect(InvoiceReview.hint(lines, deliveryDate: mon, priceUpdates: nil) == "1 line needs a choice: match, add as new, or ignore")
    }

    @Test func ignoredLinesAreDecided() {
        let lines = [l(0), l(1, item: nil, .ignored, qty: nil)]
        #expect(InvoiceReview.canConfirm(lines))
        #expect(InvoiceReview.confirmTitle(lines) == "Confirm 1 line")
    }

    @Test func matchedLineWithoutQuantityStillNeedsAChoice() {
        #expect(l(0, qty: nil).needsChoice)
        #expect(l(0, qty: .zero).needsChoice)
        #expect(!InvoiceReview.canConfirm([l(0, qty: nil)]))
    }

    @Test func nothingToDeliverCannotConfirm() {
        // Only ignored lines: use "Save invoice only" instead.
        #expect(!InvoiceReview.canConfirm([l(0, item: nil, .ignored, qty: nil)]))
    }

    @Test func deliveriesPerLine() {
        let lines = [l(0, item: "a", qty: 20), l(1, item: "a", qty: 5), l(2, item: nil, .ignored, qty: nil)]
        let d = InvoiceReview.deliveries(lines)
        #expect(d.map(\.index) == [0, 1])
        #expect(d.map(\.qty) == [20, 5])
        #expect(InvoiceReview.confirmTitle(lines) == "Confirm 2 lines")
    }

    @Test func hintWithPrices() {
        let lines = [l(0)]
        #expect(InvoiceReview.hint(lines, deliveryDate: mon, priceUpdates: 2) == "Adds quantities to Mon 7 Dec opening and updates 2 prices")
        #expect(InvoiceReview.hint(lines, deliveryDate: mon, priceUpdates: nil) == "Adds quantities to Mon 7 Dec opening")
        #expect(InvoiceReview.hint(lines, deliveryDate: mon, priceUpdates: 1).hasSuffix("updates 1 price"))
    }

    @Test func statusLabels() {
        #expect(InvoiceStatus.reading.label == "Reading…")
        #expect(InvoiceStatus.ready.label == "Ready to check")
        #expect(InvoiceStatus.failed.label == "Couldn't read")
        #expect(InvoiceStatus(rawValue: "saved_only") == .savedOnly)
    }
}

@Suite("Price change text")
struct PriceTextTests {
    @Test func change() {
        #expect(PriceText.change(current: Qty("8.2")!, new: 9, unit: "kg", pct: 9.8) == "Now $8.20 → $9.00 /kg (+9.8%)")
        #expect(PriceText.change(current: 10, new: 9, unit: "kg", pct: -10) == "Now $10.00 → $9.00 /kg (-10.0%)")
        #expect(PriceText.change(current: nil, new: 9, unit: "kg", pct: nil) == "New price $9.00 /kg")
    }

    @Test func storeWideThreshold() {
        #expect(PriceText.isAlert(pct: 5.1, threshold: 5))
        #expect(!PriceText.isAlert(pct: 5, threshold: 5))
        #expect(PriceText.isAlert(pct: -12, threshold: 5))
        #expect(!PriceText.isAlert(pct: nil, threshold: 5))
    }
}
