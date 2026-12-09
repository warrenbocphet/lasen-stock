import Foundation
import Testing
import LasenCore
@testable import LasenStock

/// The app must read exactly what the readInvoice Cloud Function writes (firebase/functions/src/index.ts).
@Suite("Invoice records from the server")
struct InvoiceDecodingTests {
    @Test func readyInvoice() throws {
        let inv = try Fixture.decode(InvoiceDoc.self, [
            "status": "ready", "deliveryTradingDate": "2026-12-08", "pagePaths": ["restaurants/demo/invoices/x/page-1.jpg"],
            "pageCount": 1, "isPDF": false, "scannedBy": "linh", "scannedAt": Date(), "supplierId": "sup_freshveg",
            "supplierName": "Fresh Veg Co", "invoiceNumber": "FV-20419", "invoiceDate": "2026-12-08", "lineCount": 5,
            "duplicateOf": NSNull(), "readAt": Date(), "model": "claude-sonnet-5-5",
        ], id: "x")
        #expect(inv.status == .ready)
        #expect(inv.title == "Fresh Veg Co")
        #expect(inv.duplicateOf == nil)
    }

    @Test func readingInvoiceHasAPlaceholderTitle() throws {
        let inv = try Fixture.decode(InvoiceDoc.self, ["status": "reading", "deliveryTradingDate": "2026-12-08"])
        #expect(inv.title == "New invoice")
        #expect(inv.status.label == "Reading…")
    }

    @Test func lineFromServer() throws {
        let l = try Fixture.decode(InvoiceLineDoc.self, [
            "invoiceId": "x", "index": 0, "rawText": "LONG RED CHILLI 1 BOX 5KG $45.00", "rawNorm": "long red chilli box 5kg",
            "lineType": "product", "matchedItemId": "i_chilli", "resolution": "matched", "qtyOnInvoice": 1, "packName": "box",
            "qtyInItemUnit": 5, "checkNote": NSNull(), "page": 1, "fromMemory": false,
        ])
        #expect(l.review == ReviewLine(index: 0, type: .product, itemId: "i_chilli", resolution: .matched, qty: 5))
        #expect(l.review.delivers)
    }

    @Test func freightLineNeedsNothing() throws {
        let l = try Fixture.decode(InvoiceLineDoc.self, [
            "invoiceId": "x", "index": 4, "rawText": "DELIVERY FEE", "lineType": "freight", "matchedItemId": NSNull(),
            "resolution": "none", "qtyOnInvoice": NSNull(), "packName": NSNull(), "qtyInItemUnit": NSNull(),
        ])
        #expect(!l.review.needsChoice)
        #expect(!l.review.delivers)
    }

    @Test func ownerPrices() throws {
        let p = try Fixture.decode(InvoicePriceDoc.self, [
            "kind": "line", "invoiceId": "x", "index": 0, "itemId": "i_chilli", "unitPrice": 9, "currentPrice": 8.2,
            "changePct": 9.8, "flagged": true, "note": NSNull(),
        ])
        #expect(p.unitPrice == 9)
        #expect(p.currentPrice == Qty("8.2")!)
        let total = try Fixture.decode(InvoicePriceDoc.self, ["kind": "total", "invoiceId": "x", "total": 77.5, "pricesInclGst": false])
        #expect(total.total == Qty("77.5")!)
    }

    @Test func memberAINotice() throws {
        let m = try Fixture.decode(Member.self, ["name": "Linh", "email": "l@x", "role": "staff", "status": "active", "aiNoticeAcceptedAt": Date()])
        #expect(m.aiNoticeAcceptedAt != nil)
    }
}

@Suite("Invoice list")
struct InvoiceListTests {
    func inv(_ status: InvoiceStatus) -> InvoiceDoc {
        InvoiceDoc(id: UUID().uuidString, status: status, deliveryTradingDate: LocalDate(iso: "2026-12-08")!)
    }

    @Test func summaryForTheOpeningCard() {
        let s = InvoicesModel.summary([inv(.ready), inv(.ready), inv(.reading), inv(.uploading), inv(.queued), inv(.confirmed), inv(.failed)])
        #expect(s.ready == 2)
        #expect(s.reading == 3)
    }

    @MainActor
    @Test func uploadPaths() {
        #expect(InvoiceUploader.storagePath(restaurantId: "demo", invoiceId: "abc", file: "page-1.jpg")
                == "restaurants/demo/invoices/abc/page-1.jpg")
    }
}
