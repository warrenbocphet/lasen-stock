import Foundation
import Testing
@testable import LasenCore

@Suite("Search (spec §10: also searches 'Also called')")
struct TextSearchTests {
    @Test func emptyOrBlankQueryMatchesEverything() {
        #expect(TextSearch.matches(query: "", name: "Onion"))
        #expect(TextSearch.matches(query: "   ", name: "Onion"))
    }

    @Test func caseInsensitivePartialName() {
        #expect(TextSearch.matches(query: "onio", name: "Onion"))
        #expect(TextSearch.matches(query: "RED CHI", name: "Long red chilli"))
        #expect(!TextSearch.matches(query: "garlic", name: "Onion"))
    }

    @Test func findsAlsoCalledNames() {
        #expect(TextSearch.matches(query: "ớt", name: "Long red chilli", otherNames: ["ớt"]))
        #expect(TextSearch.matches(query: "hành phi", name: "Fried Shallots", otherNames: ["hành phi"]))
    }

    @Test func ignoresVietnameseAccents() {
        // Staff often type without accents.
        #expect(TextSearch.matches(query: "ot", name: "Long red chilli", otherNames: ["ớt"]))
        #expect(TextSearch.matches(query: "dau phong", name: "Crushed Peanut", otherNames: ["đậu phộng"]))
        #expect(TextSearch.matches(query: "DAU", name: "Crushed Peanut", otherNames: ["Đậu phộng"]))
        #expect(TextSearch.matches(query: "đậu", name: "Crushed Peanut", otherNames: ["đậu phộng"]))
        #expect(TextSearch.matches(query: "nuoc mam", name: "Fish sauce", otherNames: ["nước mắm"]))
        #expect(TextSearch.matches(query: "Thao", name: "Thảo"))
    }

    @Test func trimsSurroundingSpaces() {
        #expect(TextSearch.matches(query: "  onion ", name: "Onion"))
    }
}

@Suite("Owner order (spec §5)")
struct OwnerOrderTests {
    @Test func sortOrderFirst() {
        #expect(OwnerOrder.inIncreasingOrder((0, "Zucchini"), (1, "Apple")))
        #expect(!OwnerOrder.inIncreasingOrder((2, "Apple"), (1, "Zucchini")))
    }

    @Test func nameBreaksTies() {
        #expect(OwnerOrder.inIncreasingOrder((0, "Beef bones"), (0, "Crispy Pork")))
        #expect(!OwnerOrder.inIncreasingOrder((0, "Crispy Pork"), (0, "Beef bones")))
    }

    @Test func naturalNumberOrderInNames() {
        #expect(OwnerOrder.inIncreasingOrder((0, "Tray 2"), (0, "Tray 10")))
    }

    @Test func equalIsNotLess() {
        // Strict weak ordering: an element is never before itself.
        #expect(!OwnerOrder.inIncreasingOrder((0, "Onion"), (0, "Onion")))
    }

    @Test func sortsAWholeList() {
        let input = [(2, "Chips"), (0, "Pepsi Max"), (1, "Lemonade"), (0, "Pepsi")]
        let sorted = input.sorted { OwnerOrder.inIncreasingOrder($0, $1) }.map(\.1)
        #expect(sorted == ["Pepsi", "Pepsi Max", "Lemonade", "Chips"])
    }
}

@Suite("Section decoding")
struct SectionDecodingTests {
    @Test func acceptsBothCases() throws {
        let decoded = try JSONDecoder().decode([StockSection].self, from: Data(#"["foh","BOH","Foh"]"#.utf8))
        #expect(decoded == [.foh, .boh, .foh])
    }

    @Test func writesLowercase() throws {
        let data = try JSONEncoder().encode([StockSection.boh])
        #expect(String(data: data, encoding: .utf8) == #"["boh"]"#)
    }

    @Test func rejectsUnknownSection() {
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode([StockSection].self, from: Data(#"["bar"]"#.utf8))
        }
    }
}
