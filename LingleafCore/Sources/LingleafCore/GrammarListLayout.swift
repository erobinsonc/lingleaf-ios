import Foundation

/// How the Grammar list is laid out (SPEC.md S20) and which rules "Recent" shows.
public enum GrammarListLayout: Equatable, Sendable {
    /// 0 to 12 rules: the categories as sections, each with its rules sorted by level.
    case a
    /// 13 rules or more: one row per category with its rule count and how many are Practiced; a category opens a page with
    /// its rules as in A. With more rules than this a flat list is a long scroll that hides the categories (SPEC.md S20).
    case b

    /// Most rules the list shows directly.
    public static let maxDirect = 12

    public static func layout(ruleCount: Int) -> GrammarListLayout { ruleCount <= maxDirect ? .a : .b }

    public struct Section: Equatable, Sendable {
        public let category: GrammarCategory
        public let rules: [GrammarRule]
    }

    /// How many of `rules` have earned Practiced (2 right answers on 2 different days), even when a rule is also In Review: adding a
    /// rule to Review never lowers the count. A rule that is only In Review (never practiced) is not counted.
    public static func practicedCount(in rules: [GrammarRule], progress: GrammarProgress) -> Int {
        rules.filter { progress[$0.id].rightDays.count >= 2 }.count
    }

    /// The categories in file order, each with its rules by level (A1, A2, B1), file order inside a level. A
    /// category without rules is left out.
    /// With `spanishFirst` (the translation or interface language is Spanish) the categories of `spanishFirstCategories`
    /// (Sounds, Words and word parts) come first, in their file order, before the others; for any other learner they keep
    /// their place in the file, last.
    public static func sections(in grammar: GrammarRules, spanishFirst: Bool = false) -> [Section] {
        let all = grammar.categories.compactMap { category -> Section? in
            let rules = sorted(grammar.rules(in: category.id))
            return rules.isEmpty ? nil : Section(category: category, rules: rules)
        }
        guard spanishFirst else { return all }
        let first = all.filter { spanishFirstCategories.contains($0.category.id) }
        return first + all.filter { !spanishFirstCategories.contains($0.category.id) }
    }

    /// The categories that come first for a Spanish speaker: the shortcuts, now Sounds and Words (SPEC.md S20).
    public static let spanishFirstCategories: Set<String> = ["sounds", "words"]

    /// Rules by level, stable: file order inside a level.
    public static func sorted(_ rules: [GrammarRule]) -> [GrammarRule] {
        rules.enumerated().sorted { lhs, rhs in
            let left = GrammarLevel.rank(lhs.element.level), right = GrammarLevel.rank(rhs.element.level)
            return left != right ? left < right : lhs.offset < rhs.offset
        }.map(\.element)
    }
}

/// "Recent" (SPEC.md S20): the 3 rules with the greatest `opened`, the greatest first, equal values in file order.
/// It shows only once 3 rules have been opened.
public enum GrammarRecent {
    public static func rules(
        progress: GrammarProgress, in grammar: GrammarRules, limit: Int = GrammarProgress.recentCount
    ) -> [GrammarRule] {
        let opened = grammar.rules.enumerated().compactMap { position, rule in
            progress[rule.id].opened.map { (position: position, rule: rule, opened: $0) }
        }
        guard opened.count >= GrammarProgress.recentCount else { return [] }
        let ordered = opened.sorted { $0.opened != $1.opened ? $0.opened > $1.opened : $0.position < $1.position }
        return ordered.prefix(max(limit, 0)).map(\.rule)
    }

    /// How many rules of layout A the first screen of the list shows below "Recent".
    public static let initiallyVisible = 4

    /// What the list shows under "Recent": the rules of `rules(progress:in:)` that are not already among the first rules
    /// of the list (a rule is never twice in the first scroll). Layout B lists categories, not rules, so it drops none.
    public static func shown(progress: GrammarProgress, in grammar: GrammarRules, spanishFirst: Bool = false) -> [GrammarRule] {
        let recent = rules(progress: progress, in: grammar)
        guard GrammarListLayout.layout(ruleCount: grammar.rules.count) == .a else { return recent }
        let visible = GrammarListLayout.sections(in: grammar, spanishFirst: spanishFirst).flatMap(\.rules).prefix(initiallyVisible)
        let first = Set(visible.map(\.id))
        return recent.filter { !first.contains($0.id) }
    }
}
