import Foundation
import Testing
@testable import LasenCore

@Suite("Reorder (spec §10.8)")
struct ReorderTests {
    let list = ["a", "b", "c", "d", "e"]

    @Test func moveDown() {
        // Drag "b" to just before "e" (SwiftUI passes the offset in the old list).
        #expect(Reorder.moving(list, fromOffsets: [1], toOffset: 4) == ["a", "c", "d", "b", "e"])
    }

    @Test func moveUp() {
        #expect(Reorder.moving(list, fromOffsets: [3], toOffset: 0) == ["d", "a", "b", "c", "e"])
    }

    @Test func moveToEnd() {
        #expect(Reorder.moving(list, fromOffsets: [0], toOffset: 5) == ["b", "c", "d", "e", "a"])
    }

    @Test func moveSeveral() {
        #expect(Reorder.moving(list, fromOffsets: [0, 2], toOffset: 4) == ["b", "d", "a", "c", "e"])
    }

    @Test func moveOntoItselfChangesNothing() {
        #expect(Reorder.moving(list, fromOffsets: [2], toOffset: 2) == list)
        #expect(Reorder.moving(list, fromOffsets: [2], toOffset: 3) == list)
    }

    @Test func onlyChangedOrdersAreWritten() {
        let current = ["a": 0, "b": 1, "c": 2, "d": 3]
        let changes = Reorder.sortOrderChanges(orderedIds: ["a", "c", "b", "d"], current: current)
        #expect(changes == ["c": 1, "b": 2])
    }

    @Test func messyImportedOrdersAreNormalised() {
        // Imported data may have gaps or duplicates.
        let changes = Reorder.sortOrderChanges(orderedIds: ["x", "y", "z"], current: ["x": 5, "y": 5, "z": 2])
        #expect(changes == ["x": 0, "y": 1])   // "z" is already at 2
    }

    @Test func nextSortOrder() {
        #expect(Reorder.nextSortOrder(after: []) == 0)
        #expect(Reorder.nextSortOrder(after: [0, 4, 2]) == 5)
    }

    @Test func movedItemsGoAfterTheTargetsItems() {
        #expect(Reorder.appended(["p", "q"], after: [0, 1, 2]) == ["p": 3, "q": 4])
        #expect(Reorder.appended(["p"], after: []) == ["p": 0])
    }
}

@Suite("Item editor rules")
struct ItemDraftTests {
    func draft(_ name: String = "Long red chilli") -> ItemDraft {
        ItemDraft(name: name, unit: "kg", par: 1, categoryId: "cat_veg")
    }

    @Test func goodDraftHasNoProblems() {
        #expect(draft().problems(otherNames: ["Onion"]).isEmpty)
    }

    @Test func nameIsRequired() {
        #expect(draft("   ").problems(otherNames: []) == [.noName])
    }

    @Test func duplicateNameIgnoringCaseAndSpaces() {
        #expect(draft("onion ").problems(otherNames: ["Onion"]) == [.duplicateName])
        #expect(draft("Long  red chilli").problems(otherNames: ["long red chilli"]) == [.duplicateName])
    }

    @Test func unitCategoryAndPar() {
        var d = draft()
        d.unit = " "
        d.categoryId = nil
        d.par = Qty(-1)
        #expect(Set(d.problems(otherNames: [])) == [.noUnit, .noCategory, .negativePar])
    }

    @Test func packRules() {
        var d = draft()
        d.packs = [PackDraft(name: "box", size: 5), PackDraft(name: "Box", size: 10)]
        #expect(d.problems(otherNames: []) == [.duplicatePack])
        d.packs = [PackDraft(name: "", size: 5)]
        #expect(d.problems(otherNames: []) == [.packNeedsName])
        d.packs = [PackDraft(name: "box", size: .zero)]
        #expect(d.problems(otherNames: []) == [.packNeedsSize])
        d.packs = [PackDraft(name: "box", size: nil)]
        #expect(d.problems(otherNames: []) == [.packNeedsSize])
    }

    @Test func blankPackRowsAreDropped() {
        var d = draft()
        d.packs = [PackDraft(name: " ", size: nil), PackDraft(name: "box", size: 5)]
        #expect(d.cleaned().packs == [PackDraft(name: "box", size: 5)])
        #expect(d.problems(otherNames: []).isEmpty)
    }

    @Test func alsoCalledIsTidied() {
        var d = draft()
        d.alsoCalled = [" ớt ", "", "Ớt", "ớt sừng", "long red chilli"]
        #expect(d.cleaned().alsoCalled == ["ớt", "ớt sừng"])
    }

    @Test func nameSpacesCollapsed() {
        #expect(draft("  Long   red  chilli ").cleaned().name == "Long red chilli")
    }

    @Test func everyProblemHasAMessage() {
        for p in [ItemProblem.noName, .duplicateName, .noUnit, .noCategory, .negativePar, .packNeedsName, .packNeedsSize, .duplicatePack] {
            #expect(!p.message.isEmpty)
        }
    }

    @Test func unitChoicesKeepImportedUnit() {
        #expect(Units.choices(including: "kg") == Units.common)
        #expect(Units.choices(including: "jar").last == "jar")
        #expect(Units.choices(including: nil) == Units.common)
    }
}

@Suite("Suppliers")
struct SupplierTests {
    @Test func cutoffDayLabels() {
        #expect(CutoffDays.label(CutoffDays.all) == "daily")
        #expect(CutoffDays.label([1, 2, 3, 4, 5, 6]) == "Mon–Sat")
        #expect(CutoffDays.label([1, 4]) == "Mon, Thu")
        #expect(CutoffDays.label([6, 7]) == "Sat, Sun")
        #expect(CutoffDays.label([3, 1, 2]) == "Mon–Wed")
        #expect(CutoffDays.label([]) == "no days")
        #expect(CutoffDays.label([1, 1, 2, 9]) == "Mon, Tue")
    }

    @Test func weekdayConversion() {
        #expect(CutoffDays.fromCalendarWeekday(1) == 7)   // Sunday
        #expect(CutoffDays.fromCalendarWeekday(2) == 1)   // Monday
        #expect(CutoffDays.fromCalendarWeekday(7) == 6)   // Saturday
    }

    @Test func summary() {
        #expect(SupplierDraft(name: "Fresh Veg Co").summary == "SMS · cut-off 4:00 pm daily")
        let meats = SupplierDraft(name: "Southside Meats", channel: .whatsapp, cutoff: TimeOfDay(hour: 14), days: [1, 2, 3, 4, 5, 6])
        #expect(meats.summary == "WhatsApp · cut-off 2:00 pm Mon–Sat")
    }

    @Test func validation() {
        #expect(SupplierDraft(name: "Fresh Veg Co", contact: "0412 555 018").problems(otherNames: []).isEmpty)
        #expect(SupplierDraft(name: "Fresh Veg Co", contact: "").problems(otherNames: []).isEmpty)
        #expect(SupplierDraft(name: " ").problems(otherNames: []) == [.noName])
        #expect(SupplierDraft(name: "fresh veg co").problems(otherNames: ["Fresh Veg Co"]) == [.duplicateName])
        #expect(SupplierDraft(name: "X", days: []).problems(otherNames: []) == [.noDays])
        #expect(SupplierDraft(name: "X", contact: "12ab").problems(otherNames: []) == [.badPhone])
        #expect(SupplierDraft(name: "X", contact: "+61 412 555 018", channel: .whatsapp).problems(otherNames: []).isEmpty)
        #expect(SupplierDraft(name: "X", contact: "orders@harbour.example", channel: .email).problems(otherNames: []).isEmpty)
        #expect(SupplierDraft(name: "X", contact: "orders at harbour", channel: .email).problems(otherNames: []) == [.badEmail])
        #expect(SupplierDraft(name: "X", contact: "0412 555 018", channel: .email).problems(otherNames: []) == [.badEmail])
    }

    @Test func channelLabels() {
        #expect(OrderChannel.allCases.map(\.label) == ["SMS", "WhatsApp", "Email", "Phone"])
    }
}

@Suite("Photo sizing")
struct ImageSizingTests {
    @Test func shrinksLongEdge() {
        let s = ImageSizing.fit(width: 4032, height: 3024, maxLongEdge: 800)
        #expect(s.width == 800 && s.height == 600)
        let p = ImageSizing.fit(width: 3024, height: 4032, maxLongEdge: 800)
        #expect(p.width == 600 && p.height == 800)
    }

    @Test func neverEnlarges() {
        let s = ImageSizing.fit(width: 400, height: 300, maxLongEdge: 800)
        #expect(s.width == 400 && s.height == 300)
    }

    @Test func zeroSizeIsSafe() {
        let s = ImageSizing.fit(width: 0, height: 100, maxLongEdge: 800)
        #expect(s.width == 0 && s.height == 0)
    }
}
