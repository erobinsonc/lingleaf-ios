import Foundation

/// One exercise of a "Review rules" session (S25): an item of a rule in Review.
public struct GrammarReviewCard: Equatable, Sendable, Identifiable {
    public let ruleID: String
    public let itemID: String
    /// A repeat of an item answered wrong earlier in this session; it does not count toward the 10.
    public let isRepeat: Bool

    public var id: String { "\(ruleID)/\(itemID)\(isRepeat ? "/again" : "")" }

    public init(ruleID: String, itemID: String, isRepeat: Bool = false) {
        self.ruleID = ruleID
        self.itemID = itemID
        self.isRepeat = isRepeat
    }
}

/// SPEC.md, Grammar rules data, "Review selection", and the answers of a Review session (S25). Shared logic: the
/// same vectors are in lingleaf-android.
public enum GrammarReview {
    public static let maxItems = 10
    public static let maxRules = 5
    public static let itemsPerRule = 2
    public static let maxNewRules = 1
    /// A wrong answer comes back at least this many cards later (at the end when fewer remain).
    public static let repeatGap = 3
    /// Above this, counts show "50+".
    public static let countCap = 50

    private struct Candidate {
        let id: String
        let position: Int
        let day: Int
        let flagged: Bool
    }

    /// A rule with candidates and its sort key (the oldest candidate day, then its position in the file).
    private struct KeyedRule {
        let rule: GrammarRule
        let key: Int
        let position: Int
        let candidates: [Candidate]
    }

    /// Whether an item is for this learner: an item with `textLang: "es"` only when Spanish is the translation or the
    /// interface language.
    static func eligible(_ item: PracticeItem, spanish: Bool) -> Bool { spanish || item.textLang != "es" }

    private static func flagged(_ item: ItemProgress, today: Int) -> Bool { item.tryMiss.map { $0 < today } ?? false }

    /// An item in Review that has not passed its last box always has a due day. One that has none (a damaged file, or a
    /// clock that went back after saving) is due today, so its rule can never be stuck In Review.
    private static func effectiveDue(_ item: ItemProgress, today: Int) -> Int? {
        item.due ?? (item.box < GrammarProgress.maxBox ? today : nil)
    }

    /// An item that has passed its last box: it was answered right in box 5 (the 30-day interval), which leaves no due day.
    static func passed(_ item: ItemProgress?) -> Bool {
        guard let item else { return false }
        return item.box >= GrammarProgress.maxBox && item.due == nil
    }

    /// The rule's candidates: due (not after today) or flagged by an earlier Try it miss; eligible only.
    private static func candidates(_ rule: GrammarRule, _ progress: RuleProgress, today: Int, spanish: Bool) -> [Candidate] {
        rule.practice.enumerated().compactMap { position, item in
            guard eligible(item, spanish: spanish), let entry = progress.items[item.id] else { return nil }
            let isFlagged = flagged(entry, today: today)
            let due = effectiveDue(entry, today: today)
            let isDue = due.map { $0 <= today } ?? false
            guard isDue || isFlagged else { return nil }
            let day = isFlagged ? min(due ?? Int.max, entry.tryMiss ?? Int.max) : (due ?? Int.max)
            return Candidate(id: item.id, position: position, day: day, flagged: isFlagged)
        }
    }

    /// The items of a rule for one visit: sorted by day, flagged first, file position; the first 2, never the last pair
    /// again when a third exists.
    private static func items(of candidates: [Candidate], lastPair: ItemPair?) -> [String] {
        let sorted = candidates.sorted {
            if $0.day != $1.day { return $0.day < $1.day }
            if $0.flagged != $1.flagged { return $0.flagged }
            return $0.position < $1.position
        }
        var taken = Array(sorted.prefix(itemsPerRule))
        if taken.count == 2, sorted.count > 2, lastPair?.contains(Set(taken.map(\.id))) == true {
            taken = [sorted[0], sorted[2]]
        }
        return taken.map(\.id)
    }

    /// The session's cards in order: the first item of each chosen rule, then the second items.
    public static func session(_ grammar: GrammarRules, progress: GrammarProgress, today: Int, spanish: Bool) -> [GrammarReviewCard] {
        var keyed: [KeyedRule] = []
        for (position, rule) in grammar.rules.enumerated() where progress[rule.id].inReview {
            let found = candidates(rule, progress[rule.id], today: today, spanish: spanish)
            if let key = found.map(\.day).min() { keyed.append(KeyedRule(rule: rule, key: key, position: position, candidates: found)) }
        }
        keyed.sort { ($0.key, $0.position) < ($1.key, $1.position) }
        var visits: [(rule: String, items: [String])] = []
        var newRules = 0
        for entry in keyed where visits.count < maxRules {
            let isNew = !progress[entry.rule.id].items.values.contains(where: \.reviewed)
            if isNew {
                guard newRules < maxNewRules else { continue }
                newRules += 1
            }
            visits.append((entry.rule.id, items(of: entry.candidates, lastPair: progress[entry.rule.id].lastPair)))
        }
        var cards: [GrammarReviewCard] = []
        for round in 0..<itemsPerRule {
            for visit in visits where visit.items.indices.contains(round) && cards.count < maxItems {
                cards.append(GrammarReviewCard(ruleID: visit.rule, itemID: visit.items[round]))
            }
        }
        return cards
    }

    /// Every eligible candidate across all rules in Review, uncapped by the session limits (S25 counts).
    public static func dueCount(_ grammar: GrammarRules, progress: GrammarProgress, today: Int, spanish: Bool) -> Int {
        grammar.rules.filter { progress[$0.id].inReview }
            .reduce(0) { $0 + candidates($1, progress[$1.id], today: today, spanish: spanish).count }
    }

    /// Eligible items of rules in Review due tomorrow (`due` = today + 1).
    public static func tomorrowCount(_ grammar: GrammarRules, progress: GrammarProgress, today: Int, spanish: Bool) -> Int {
        grammar.rules.filter { progress[$0.id].inReview }.reduce(0) { total, rule in
            total + rule.practice.filter { item in
                eligible(item, spanish: spanish) && progress[rule.id].items[item.id]?.due == today + 1
            }.count
        }
    }

    /// Whether any rule is in Review.
    public static func hasRulesInReview(_ progress: GrammarProgress) -> Bool {
        progress.rules.values.contains(where: \.inReview)
    }

    /// The box and due day after an answer, as S7's: right and due → the next box, due `Srs.intervals[box]` days on (box 4
    /// goes to box 5, due 30 days on); right in box 5, due → passed: box 5 with no due day; right, flagged but not due →
    /// box and due day kept; wrong → the first box, due now.
    public static func next(box: Int, due: Int?, right: Bool, today: Int) -> (box: Int, due: Int?) {
        let box = min(max(box, 0), GrammarProgress.maxBox)
        guard right else { return (0, today) }
        guard let due, due <= today else { return (box, due) }
        guard box < GrammarProgress.maxBox else { return (box, nil) }
        return (box + 1, today + Srs.intervals[box])
    }

    /// Records a Review answer: counts (as `answered` in `.review`), the item's next box and due day (its flag cleared),
    /// and the rule leaves Review when every eligible item has passed its last box (answered right in box 5).
    public static func answer(
        _ progress: inout GrammarProgress, rule: GrammarRule, item: String, right: Bool, today: Int, spanish: Bool
    ) {
        guard rule.practice.contains(where: { $0.id == item }) else { return }
        let entry = progress[rule.id].items[item] ?? ItemProgress()
        let result = next(box: entry.box, due: effectiveDue(entry, today: today), right: right, today: today)
        progress.answered(rule, item: item, right: right, day: today, in: .review)
        progress.scheduled(rule.id, item: item, box: result.box, due: result.due)
        let eligibleItems = rule.practice.filter { eligible($0, spanish: spanish) }
        let allPassed = !eligibleItems.isEmpty && eligibleItems.allSatisfy { passed(progress[rule.id].items[$0.id]) }
        if allPassed { progress.leaveReview(rule.id) }
    }

    /// Sets a rule's `lastPair` once every item of its visit in this session has been answered (not when the session
    /// starts: a visit left after its first card was not practised): its 2 items, or nothing when the visit had fewer.
    /// `answered` holds the keys ("rule/item") of the cards answered so far.
    public static func recordVisit(_ progress: inout GrammarProgress, rule: String, cards: [GrammarReviewCard], answered: Set<String>) {
        let items = cards.filter { !$0.isRepeat && $0.ruleID == rule }.map(\.itemID)
        guard !items.isEmpty, items.allSatisfy({ answered.contains("\(rule)/\($0)") }) else { return }
        progress.setLastPair(rule, items.count == 2 ? ItemPair(items[0], items[1]) : nil)
    }

    /// Where the repeat of a card answered wrong at `index` goes in a session of `count` cards: at least `repeatGap`
    /// cards later, at the end when fewer remain.
    public static func repeatPosition(after index: Int, count: Int) -> Int { min(index + 1 + repeatGap, count) }
}

public extension GrammarProgress {
    /// A rule whose every eligible item passed its last box leaves Review by itself (S25): it shows its state of S20
    /// again. Its boxes stay, so a rule added again starts from box 0 through `addToReview`.
    mutating func leaveReview(_ id: String) {
        guard self[id].inReview else { return }
        var entry = self[id]
        entry.inReview = false
        entry.lastPair = nil
        restore(id, to: entry)
    }
}
