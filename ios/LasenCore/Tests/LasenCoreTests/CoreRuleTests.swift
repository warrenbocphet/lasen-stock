import Foundation
import Testing
@testable import LasenCore

@Suite("Permissions (spec §4)")
struct PermissionsTests {
    @Test func staffNeverSeesMoney() {
        let p = Permissions(role: .staff)
        #expect(!p.canSeeMoney)
        #expect(!p.canSeeCostTab)
        #expect(!p.canManageStaff)
        #expect(!p.canConfirmPriceUpdates)
        #expect(!p.canUndoInvoice)
        #expect(!p.canEditRestaurantSettings)
        #expect(p.canCount)
        #expect(p.canEditItems)
        #expect(p.canScanInvoices)
    }

    @Test func ownerSeesEverything() {
        let p = Permissions(role: .owner)
        #expect(p.canSeeMoney)
        #expect(p.canSeeCostTab)
        #expect(p.canManageStaff)
        #expect(p.canResolvePrepIssues)
        #expect(p.canSeeOwnerDayStatus)
    }

    @Test func sharedDeviceHidesOwnerThingsEvenForOwnerPIN() {
        let p = Permissions(role: .owner, isSharedDevice: true)
        #expect(!p.canSeeMoney)
        #expect(!p.canSeeCostTab)
        #expect(!p.canManageStaff)
        #expect(!p.canEditRestaurantSettings)
        #expect(p.canCount)
    }
}

@Suite("Quantities")
struct QtyTests {
    @Test func roundsBinaryNoise() {
        #expect(Qty(double: 0.1 + 0.2) == Qty("0.3")!)
        #expect(Qty(double: 0.03).description == "0.03")
    }

    @Test func arithmetic() {
        #expect(Qty("2.5")! + Qty("0.25")! == Qty("2.75")!)
        #expect(Qty(10) / Qty(4) == Qty("2.5")!)
        #expect(Qty(1) / .zero == .zero)
        #expect((Qty(1) - Qty(3)).clampedAtZero() == .zero)
    }

    @Test func roundUpToHalf() {
        #expect(Qty("1.2")!.roundedUp(toMultipleOf: Qty("0.5")!) == Qty("1.5")!)
        #expect(Qty("1.5")!.roundedUp(toMultipleOf: Qty("0.5")!) == Qty("1.5")!)
        #expect(Qty("0.01")!.roundedUp(toMultipleOf: Qty("0.25")!) == Qty("0.25")!)
    }

    @Test func regionAwareFormatting() {
        #expect(Qty("0.25")!.formatted(locale: Locale(identifier: "en_AU")) == "0.25")
        #expect(Qty("0.25")!.formatted(locale: Locale(identifier: "vi_VN")) == "0,25")
        #expect(Qty(3).formatted(locale: Locale(identifier: "en_AU")) == "3")
        #expect(Qty("1284.5")!.money() == "$1,284.50")
    }

    @Test func codableAsNumber() throws {
        let data = try JSONEncoder().encode(["q": Qty("2.5")!])
        #expect(String(data: data, encoding: .utf8) == #"{"q":2.5}"#)
        let back = try JSONDecoder().decode([String: Qty].self, from: Data(#"{"q":0.30000000000000004}"#.utf8))
        #expect(back["q"] == Qty("0.3")!)
    }
}

@Suite("Stepper (spec §10.2)")
struct StepRuleTests {
    @Test func stepByUnit() {
        #expect(StepRule.step(forUnit: "kg") == Qty("0.5")!)
        #expect(StepRule.step(forUnit: "L") == Qty("0.5")!)
        #expect(StepRule.step(forUnit: "can") == 1)
        #expect(StepRule.step(forUnit: "portion") == 1)
    }

    @Test func minusOnUncountedStartsFromExpected() {
        #expect(StepRule.next(current: nil, expected: 3, unit: "kg", up: false) == Qty("2.5")!)
        #expect(StepRule.next(current: nil, expected: nil, unit: "kg", up: false) == .zero)
    }

    @Test func plusOnUncountedStartsFromZero() {
        #expect(StepRule.next(current: nil, expected: 3, unit: "can", up: true) == 1)
    }

    @Test func neverBelowZero() {
        #expect(StepRule.next(current: Qty("0.25")!, expected: nil, unit: "kg", up: false) == .zero)
        #expect(StepRule.next(current: .zero, expected: nil, unit: "can", up: false) == .zero)
    }
}

@Suite("Display text")
struct DisplayTests {
    let now = melb(2026, 12, 7, 21, 0)

    @Test func whoWhen() {
        #expect(WhoWhen.label(name: "Linh", date: now.addingTimeInterval(-20), now: now) == "Linh · just now")
        #expect(WhoWhen.label(name: "Linh", date: now.addingTimeInterval(-120), now: now) == "Linh · 2 min ago")
        #expect(WhoWhen.label(name: "Minh", date: melb(2026, 12, 7, 7, 40), now: now) == "Minh · 7:40 am")
        #expect(WhoWhen.label(name: "Minh", date: melb(2026, 12, 6, 22, 5), now: now) == "Minh · Sun 6 Dec, 10:05 pm")
    }

    @Test func syncStatus() {
        #expect(SyncStatusText.text(online: true, pending: 0) == "All synced")
        #expect(SyncStatusText.text(online: true, pending: 1) == "Syncing 1 change…")
        #expect(SyncStatusText.text(online: true, pending: 3) == "Syncing 3 changes…")
        #expect(SyncStatusText.text(online: false, pending: 3) == "Offline · Saved on phone · 3 waiting")
        #expect(SyncStatusText.text(online: false, pending: 0) == "Offline · Saved on phone")
    }

    @Test func passwordRules() {
        #expect(PasswordRules.problems(password: "kitchen2026", again: "kitchen2026") == (true, true))
        #expect(PasswordRules.problems(password: "short", again: "short") == (false, true))
        #expect(PasswordRules.problems(password: "kitchen2026", again: "kitchen2027") == (true, false))
        #expect(PasswordRules.problems(password: "", again: "") == (false, false))
    }
}

@Suite("Typed quantities")
struct QtyInputTests {
    @Test func dotOrComma() {
        #expect(QtyInput.parse("1.5") == Qty("1.5")!)
        #expect(QtyInput.parse("1,5") == Qty("1.5")!)
        #expect(QtyInput.parse(" 2 ") == 2)
        #expect(QtyInput.parse(".25") == Qty("0.25")!)
        #expect(QtyInput.parse("3.") == 3)
    }

    @Test func rejectsJunk() {
        #expect(QtyInput.parse("") == nil)
        #expect(QtyInput.parse(".") == nil)
        #expect(QtyInput.parse("1.2.3") == nil)
        #expect(QtyInput.parse("1,2.3") == nil)
        #expect(QtyInput.parse("-1") == nil)
        #expect(QtyInput.parse("abc") == nil)
        #expect(QtyInput.parse("2kg") == nil)
        #expect(QtyInput.parse("١٢") == nil)   // non-ASCII digits
    }

    @Test func textRoundTrip() {
        #expect(QtyInput.text(Qty("0.75")!, locale: Locale(identifier: "vi_VN")) == "0,75")
        #expect(QtyInput.text(Qty("0.025")!, locale: Locale(identifier: "en_AU")) == "0.025")
        #expect(QtyInput.text(nil) == "")
        #expect(QtyInput.parse(QtyInput.text(Qty("12.5")!, locale: Locale(identifier: "vi_VN"))) == Qty("12.5")!)
    }
}
