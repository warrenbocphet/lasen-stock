import Foundation

// Recipes and Prep (spec §6.7, §6.8).

public struct RecipeIngredientSpec: Hashable, Sendable {
    public var itemId: String
    public var qty: Qty
    public init(itemId: String, qty: Qty) {
        self.itemId = itemId
        self.qty = qty
    }
}

/// A recipe reduced to what the rules need.
public struct RecipeSpec: Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var section: StockSection
    public var sortOrder: Int
    /// The item one batch makes, and how much.
    public var yieldItemId: String?
    public var yieldQty: Qty?
    /// Per 1 batch.
    public var ingredients: [RecipeIngredientSpec]

    public init(id: String, name: String, section: StockSection = .boh, sortOrder: Int = 0,
                yieldItemId: String? = nil, yieldQty: Qty? = nil, ingredients: [RecipeIngredientSpec]) {
        self.id = id
        self.name = name
        self.section = section
        self.sortOrder = sortOrder
        self.yieldItemId = yieldItemId
        self.yieldQty = yieldQty
        self.ingredients = ingredients
    }
}

/// "How many can I make?" result.
public struct BatchesPossible: Hashable, Sendable {
    /// Rounded down to 0.01 batch.
    public var batches: Qty
    /// The ingredient that runs out first.
    public var limitingItemId: String?
    /// Ingredients with no stock number today (treated as 0).
    public var uncounted: [String]
}

public enum IngredientStatus: Hashable, Sendable {
    case ok
    case short(Qty)
    case noCount
}

public struct IngredientNeed: Hashable, Sendable {
    public var itemId: String
    public var need: Qty
    public var have: Qty?
    public var status: IngredientStatus
}

/// A sub-recipe output the plan needs more of than is on hand (spec: "Made in-house").
public struct MadeInHouse: Hashable, Sendable {
    public var itemId: String
    public var need: Qty
    public var have: Qty?
    public var recipeId: String
    /// Extra batches to make, rounded up to 0.1.
    public var makeBatches: Qty?
}

public struct RecipeBook: Sendable {
    public let recipes: [RecipeSpec]
    private let byId: [String: RecipeSpec]
    private let producerByItem: [String: String]

    public init(_ recipes: [RecipeSpec]) {
        self.recipes = recipes
        byId = Dictionary(recipes.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var producers: [String: String] = [:]
        for r in recipes.sorted(by: { ($0.sortOrder, $0.name) < ($1.sortOrder, $1.name) }) {
            if let out = r.yieldItemId, producers[out] == nil { producers[out] = r.id }
        }
        producerByItem = producers
    }

    public func recipe(_ id: String) -> RecipeSpec? { byId[id] }

    /// The recipe that makes this item ("made by Chilli Paste").
    public func producer(of itemId: String) -> RecipeSpec? { producerByItem[itemId].flatMap { byId[$0] } }

    /// Items no recipe makes: bought in.
    public func isRaw(_ itemId: String) -> Bool { producerByItem[itemId] == nil }

    // MARK: How many can I make (spec §6.7)

    public func batchesPossible(_ recipeId: String, onHand: (String) -> Qty?) -> BatchesPossible? {
        guard let r = byId[recipeId] else { return nil }
        let used = r.ingredients.filter { $0.qty > .zero }
        guard !used.isEmpty else { return nil }
        var best: (Qty, String)?
        var uncounted: [String] = []
        for ing in used {
            let have = onHand(ing.itemId)
            if have == nil { uncounted.append(ing.itemId) }
            let b = ((have ?? .zero).clampedAtZero()) / ing.qty
            if best == nil || b < best!.0 { best = (b, ing.itemId) }
        }
        guard let best else { return nil }
        return BatchesPossible(batches: Self.roundDown(best.0, 2), limitingItemId: best.1, uncounted: uncounted)
    }

    /// "I have 2.5 kg Long red chilli" → batches that makes.
    public func batches(_ recipeId: String, ifIHave amount: Qty, of itemId: String) -> Qty? {
        guard let ing = byId[recipeId]?.ingredients.first(where: { $0.itemId == itemId }), ing.qty > .zero else { return nil }
        return Self.roundDown(amount / ing.qty, 2)
    }

    /// Ingredient amounts for a number of batches (cook view).
    public func scaled(_ recipeId: String, batches: Qty) -> [RecipeIngredientSpec] {
        (byId[recipeId]?.ingredients ?? []).map { RecipeIngredientSpec(itemId: $0.itemId, qty: $0.qty * batches) }
    }

    /// What `batches` of a recipe yields.
    public func yield(_ recipeId: String, batches: Qty) -> Qty? {
        byId[recipeId]?.yieldQty.map { $0 * batches }
    }

    // MARK: Planning (spec §6.8)

    /// Recipes whose output is below par: `ceil_to_half((par − on_hand) / yield)` batches.
    /// Outputs with no stock number are skipped (nothing to compare).
    public func suggestions(section: StockSection, par: (String) -> Qty, onHand: (String) -> Qty?) -> [(recipeId: String, batches: Qty)] {
        recipes.filter { $0.section == section }
            .sorted { OwnerOrder.inIncreasingOrder(($0.sortOrder, $0.name), ($1.sortOrder, $1.name)) }
            .compactMap { r in
                guard let out = r.yieldItemId, let y = r.yieldQty, y > .zero, let have = onHand(out) else { return nil }
                let short = par(out) - have
                guard short > .zero else { return nil }
                return (r.id, (short / y).roundedUp(toMultipleOf: Qty("0.5")!))
            }
    }

    /// Total of each ingredient the plan uses.
    public func needs(plan: [String: Qty]) -> [String: Qty] {
        var total: [String: Qty] = [:]
        for (rid, batches) in plan where batches > .zero {
            for ing in byId[rid]?.ingredients ?? [] {
                total[ing.itemId, default: .zero] = total[ing.itemId, default: .zero] + ing.qty * batches
            }
        }
        return total
    }

    /// Sub-recipe outputs the plan needs. When there isn't enough, how many extra batches to make
    /// (counting what is already planned for that sub-recipe).
    public func madeInHouse(plan: [String: Qty], onHand: (String) -> Qty?) -> [MadeInHouse] {
        needs(plan: plan).compactMap { itemId, need -> MadeInHouse? in
            guard let producer = producer(of: itemId) else { return nil }
            let have = onHand(itemId)
            let planned = (plan[producer.id] ?? .zero) * (producer.yieldQty ?? .zero)
            let short = need - (have ?? .zero) - planned
            var make: Qty?
            if short > .zero, let y = producer.yieldQty, y > .zero {
                make = (short / y).roundedUp(toMultipleOf: Qty("0.1")!)
            }
            return MadeInHouse(itemId: itemId, need: need, have: have, recipeId: producer.id, makeBatches: make)
        }
        .sorted { $0.itemId < $1.itemId }
    }

    /// Raw (bought-in) ingredients the plan needs vs what is on hand.
    public func ingredientCheck(plan: [String: Qty], onHand: (String) -> Qty?) -> [IngredientNeed] {
        needs(plan: plan).filter { isRaw($0.key) }.map { itemId, need in
            let have = onHand(itemId)
            let status: IngredientStatus
            if let have {
                status = have >= need ? .ok : .short(need - have)
            } else {
                status = .noCount
            }
            return IngredientNeed(itemId: itemId, need: need, have: have, status: status)
        }
        .sorted { a, b in
            func rank(_ s: IngredientStatus) -> Int { if case .short = s { return 0 }; return s == .noCount ? 1 : 2 }
            return rank(a.status) != rank(b.status) ? rank(a.status) < rank(b.status) : a.itemId < b.itemId
        }
    }

    /// Sub-recipes before the recipes that use them (spec §6.8), otherwise the owner's order.
    /// Falls back to the owner's order if recipes use each other in a loop.
    public func prepOrder(_ ids: [String]) -> [String] {
        let set = Set(ids)
        let ordered = ids.compactMap { byId[$0] }
            .sorted { OwnerOrder.inIncreasingOrder(($0.sortOrder, $0.name), ($1.sortOrder, $1.name)) }
            .map(\.id)
        // depends[x] = recipes in the list whose output x uses.
        var depends: [String: Set<String>] = [:]
        for id in ordered {
            depends[id] = Set((byId[id]?.ingredients ?? []).compactMap { producerByItem[$0.itemId] }
                .filter { set.contains($0) && $0 != id })
        }
        var result: [String] = []
        var done = Set<String>()
        while result.count < ordered.count {
            guard let next = ordered.first(where: { !done.contains($0) && depends[$0]!.isSubset(of: done) }) else {
                return ordered   // loop: keep the owner's order
            }
            result.append(next)
            done.insert(next)
        }
        return result + ids.filter { byId[$0] == nil }
    }

    /// True when this recipe's output is used by another recipe (a sauce, stock or paste).
    public func isSubRecipe(_ recipeId: String) -> Bool {
        guard let out = byId[recipeId]?.yieldItemId else { return false }
        return recipes.contains { r in r.id != recipeId && r.ingredients.contains { $0.itemId == out } }
    }

    static func roundDown(_ q: Qty, _ places: Int) -> Qty {
        var v = q.value, out = Decimal()
        NSDecimalRound(&out, &v, places, .down)
        return Qty(out)
    }
}

extension DayCounts {
    /// Stock on hand now (spec §6.7): today's closing if done, else today's opening stock
    /// (which already includes deliveries; the pre-fill when nobody counted yet).
    public func onHand(_ itemId: String) -> Qty? {
        if let c = value(itemId, .closing) { return c }
        return openingStock(itemId)
    }
}

public enum PrepTaskStatus: String, Codable, Sendable {
    case todo, done, skipped
}

public enum PrepIssueType: String, Codable, Sendable, CaseIterable, Identifiable {
    case outOfIngredient = "out_of_ingredient"
    case equipment
    case other

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .outOfIngredient: "Out of an ingredient"
        case .equipment: "Equipment"
        case .other: "Other"
        }
    }
}

// MARK: - Recipe editor

public enum RecipeProblem: Hashable, Sendable {
    case noName
    case duplicateName
    case yieldNeedsItem
    case yieldNeedsAmount
    case ingredientNeedsItem
    case ingredientNeedsAmount
    case duplicateIngredient
    case usesItsOwnOutput

    public var message: String {
        switch self {
        case .noName: "Type a name."
        case .duplicateName: "A recipe with this name is already in this section."
        case .yieldNeedsItem: "Choose what one batch makes."
        case .yieldNeedsAmount: "Type how much one batch makes."
        case .ingredientNeedsItem: "Choose an item for each ingredient."
        case .ingredientNeedsAmount: "Each ingredient needs an amount above 0."
        case .duplicateIngredient: "An ingredient is listed twice."
        case .usesItsOwnOutput: "A recipe can't use the item it makes."
        }
    }
}

public struct RecipeDraft: Hashable, Sendable {
    public var name: String
    public var yieldItemId: String?
    public var yieldQty: Qty?
    public var yieldIsEstimate: Bool
    public var notes: String
    public var ingredients: [IngredientDraft]

    public struct IngredientDraft: Hashable, Sendable {
        public var itemId: String?
        public var qty: Qty?
        public init(itemId: String?, qty: Qty?) {
            self.itemId = itemId
            self.qty = qty
        }
    }

    public init(name: String = "", yieldItemId: String? = nil, yieldQty: Qty? = nil, yieldIsEstimate: Bool = false,
                notes: String = "", ingredients: [IngredientDraft] = []) {
        self.name = name
        self.yieldItemId = yieldItemId
        self.yieldQty = yieldQty
        self.yieldIsEstimate = yieldIsEstimate
        self.notes = notes
        self.ingredients = ingredients
    }

    /// Blank ingredient rows (no item, no amount) are ignored.
    public var filledIngredients: [IngredientDraft] {
        ingredients.filter { $0.itemId != nil || $0.qty != nil }
    }

    public func problems(otherNames: [String]) -> [RecipeProblem] {
        var p: [RecipeProblem] = []
        let n = name.collapsingSpaces()
        if n.isEmpty { p.append(.noName) }
        if !n.isEmpty, otherNames.contains(where: { $0.collapsingSpaces().caseInsensitiveCompare(n) == .orderedSame }) {
            p.append(.duplicateName)
        }
        if yieldItemId == nil && yieldQty != nil { p.append(.yieldNeedsItem) }
        if yieldItemId != nil && (yieldQty ?? .zero) <= .zero { p.append(.yieldNeedsAmount) }
        let ings = filledIngredients
        if ings.contains(where: { $0.itemId == nil }) { p.append(.ingredientNeedsItem) }
        if ings.contains(where: { ($0.qty ?? .zero) <= .zero }) { p.append(.ingredientNeedsAmount) }
        let ids = ings.compactMap(\.itemId)
        if Set(ids).count != ids.count { p.append(.duplicateIngredient) }
        if let out = yieldItemId, ids.contains(out) { p.append(.usesItsOwnOutput) }
        return p
    }
}
