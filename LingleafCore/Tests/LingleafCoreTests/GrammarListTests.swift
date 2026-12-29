import XCTest
@testable import LingleafCore

/// The Grammar list (SPEC.md S20, S21): its layout, "Recent", and the language of the rule text.
final class GrammarListTests: XCTestCase {
    private var grammar: GrammarRules { GrammarRules.shared }
    private let moment = Date(timeIntervalSince1970: 1_800_000_000)

    // MARK: Layout

    func testTheLayoutChangesAtThirteenRules() {
        XCTAssertEqual(GrammarListLayout.layout(ruleCount: 0), .a)
        XCTAssertEqual(GrammarListLayout.layout(ruleCount: 12), .a)
        XCTAssertEqual(GrammarListLayout.layout(ruleCount: 13), .b)
        XCTAssertEqual(GrammarListLayout.layout(ruleCount: 25), .b)
        XCTAssertEqual(GrammarListLayout.layout(ruleCount: 200), .b)
        XCTAssertEqual(GrammarListLayout.layout(ruleCount: grammar.rules.count), .b, "the bundled rules: one row per category")
    }

    func testAPracticedRuleStaysCountedWhenItIsAddedToReviewAndAnUnpracticedOneIsNeverCounted() {
        let verbs = grammar.rules(in: "verbs")
        XCTAssertGreaterThanOrEqual(verbs.count, 3)
        var progress = GrammarProgress()
        XCTAssertEqual(GrammarListLayout.practicedCount(in: verbs, progress: progress), 0, "nothing practiced: nothing to show")
        for rule in verbs.prefix(2) {
            progress.answered(rule, item: rule.practice[0].id, right: true, day: 100, in: .tryIt)
            progress.answered(rule, item: rule.practice[1].id, right: true, day: 101, in: .tryIt)
        }
        XCTAssertEqual(GrammarListLayout.practicedCount(in: verbs, progress: progress), 2)
        progress.addToReview(verbs[0], today: 101)
        XCTAssertEqual(GrammarListLayout.practicedCount(in: verbs, progress: progress), 2, "adding to Review never lowers the count")
        progress.addToReview(verbs[2], today: 101)
        XCTAssertEqual(GrammarListLayout.practicedCount(in: verbs, progress: progress), 2, "only In Review, never practiced: not counted")
        _ = progress.removeFromReview(verbs[0].id)
        XCTAssertEqual(GrammarListLayout.practicedCount(in: verbs, progress: progress), 2, "removing it keeps the count")
    }

    func testSoundsAndWordsComeFirstOnlyForASpanishSpeaker() {
        let fileOrder = GrammarListLayout.sections(in: grammar).map(\.category.id)
        XCTAssertEqual(fileOrder.suffix(3), ["sounds", "words", "phrasal-verbs"], "file order, last")
        let first = GrammarListLayout.sections(in: grammar, spanishFirst: true).map(\.category.id)
        let expected = ["sounds", "words", "sentence", "verbs", "prepositions", "phrasal-verbs"]
        XCTAssertEqual(first, expected, "first, the others keep their order")
        let kept: Set<String> = ["sentence", "verbs", "prepositions"]
        let withoutShortcuts = GrammarRules(categories: grammar.categories, rules: grammar.rules.filter { kept.contains($0.category) })
        XCTAssertEqual(
            GrammarListLayout.sections(in: withoutShortcuts, spanishFirst: true).map(\.category.id),
            ["sentence", "verbs", "prepositions"], "nothing to move"
        )
    }

    func testTheSectionsFollowTheFileAndSortEachCategoryByLevel() throws {
        let sections = GrammarListLayout.sections(in: grammar)
        XCTAssertEqual(sections.map(\.category.id), grammar.categories.map(\.id), "categories in file order")
        XCTAssertEqual(sections.flatMap(\.rules).count, grammar.rules.count, "every rule once")
        for section in sections {
            let levels = section.rules.map { GrammarLevel.rank($0.level) }
            XCTAssertEqual(levels, levels.sorted(), "\(section.category.id): levels never decrease")
            XCTAssertTrue(section.rules.allSatisfy { $0.category == section.category.id })
        }
        let firsts = try sections.map { GrammarLevel.rank(try XCTUnwrap($0.rules.first).level) }
        XCTAssertEqual(firsts, firsts.sorted(), "the first rule of each category is not harder than the first of the next")
    }

    func testRulesOfOneLevelKeepTheirFileOrder() {
        let file = grammar.rules(in: "verbs").map(\.id)
        let sorted = GrammarListLayout.sorted(grammar.rules(in: "verbs"))
        for level in ["A1", "A2", "B1"] {
            let expected = grammar.rules(in: "verbs").filter { $0.level == level }.map(\.id)
            XCTAssertEqual(sorted.filter { $0.level == level }.map(\.id), expected)
        }
        XCTAssertEqual(Set(file), Set(sorted.map(\.id)))
        XCTAssertEqual(GrammarListLayout.sorted([]), [])
    }

    func testACategoryWithoutRulesIsLeftOut() {
        let empty = GrammarRules(categories: grammar.categories, rules: grammar.rules.filter { $0.category == "verbs" })
        XCTAssertEqual(GrammarListLayout.sections(in: empty).map(\.category.id), ["verbs"])
    }

    // MARK: Recent

    /// Rules a, b, c, d in file order with these `opened` values (nil: never opened).
    private func recent(_ opened: [Int?], limit: Int = 3) -> [String] {
        let ids = ["a", "b", "c", "d"]
        var base = grammar.rules[0]
        var rules: [GrammarRule] = []
        for id in ids.prefix(opened.count) {
            base = GrammarRule(
                id: id, category: base.category, level: base.level, title: base.title, lines: base.lines, examples: base.examples,
                contrast: base.contrast, note: nil, spanish: nil, aliases: base.aliases, books: base.books, practice: base.practice
            )
            rules.append(base)
        }
        var entries: [String: RuleProgress] = [:]
        for (index, value) in opened.enumerated() {
            var entry = RuleProgress()
            entry.opened = value
            entries[ids[index]] = entry
        }
        let progress = GrammarProgress(rules: entries)
        let file = GrammarRules(categories: grammar.categories, rules: rules)
        return GrammarRecent.rules(progress: progress, in: file, limit: limit).map(\.id)
    }

    func testRecentVectorsOfTheSpec() {
        XCTAssertEqual(recent([100, 100, 100, 99]), ["a", "b", "c"], "equal values: the earlier rule in the file first")
        XCTAssertEqual(recent([99, 100, 100, 100]), ["b", "c", "d"])
        XCTAssertEqual(recent([100, 300, 200, 50]), ["b", "c", "a"])
        XCTAssertEqual(recent([100, 300, nil, nil]), [], "fewer than 3 opened: no Recent")
        XCTAssertEqual(recent([100, 300, 200, nil]), ["b", "c", "a"], "exactly 3 opened")
        XCTAssertEqual(recent([nil, nil, nil, nil]), [])
        XCTAssertEqual(recent([100, 300, 200, 50], limit: 1), ["b"])
        XCTAssertEqual(recent([100, 300, 200, 50], limit: 0), [])
    }

    func testRecentIgnoresRulesThatAreNotInTheBundledFileAndReflectsOpeningOrder() throws {
        var progress = GrammarProgress()
        let ids = grammar.rules.prefix(4).map(\.id)
        XCTAssertEqual(GrammarRecent.rules(progress: progress, in: grammar), [])
        for (index, id) in ids.enumerated() { progress.opened(id, at: moment.addingTimeInterval(Double(index))) }
        progress.opened("not-a-rule", at: moment.addingTimeInterval(99))
        XCTAssertEqual(GrammarRecent.rules(progress: progress, in: grammar).map(\.id), [ids[3], ids[2], ids[1]])
        progress.opened(ids[0], at: moment.addingTimeInterval(10))
        XCTAssertEqual(GrammarRecent.rules(progress: progress, in: grammar).map(\.id), [ids[0], ids[3], ids[2]])
        XCTAssertEqual(GrammarProgress.recentCount, 3)
    }

    func testRecentLeavesOutTheRulesOfTheFirstScreenInLayoutAAndNoneInLayoutB() {
        // Layout A is the one that lists rules: a list of at most 12 rules (the first 12 of the file).
        let small = GrammarRules(categories: grammar.categories, rules: Array(grammar.rules.prefix(GrammarListLayout.maxDirect)))
        XCTAssertEqual(GrammarListLayout.layout(ruleCount: small.rules.count), .a)
        let ordered = GrammarListLayout.sections(in: small).flatMap(\.rules)
        let late = ordered.suffix(from: GrammarRecent.initiallyVisible).prefix(3).map(\.id)
        var progress = GrammarProgress()
        for (index, id) in (late + [ordered[0].id]).enumerated() { progress.opened(id, at: moment.addingTimeInterval(Double(index))) }
        XCTAssertEqual(GrammarRecent.rules(progress: progress, in: small).count, 3)
        XCTAssertTrue(GrammarRecent.rules(progress: progress, in: small).contains { $0.id == ordered[0].id })
        let shown = GrammarRecent.shown(progress: progress, in: small).map(\.id)
        XCTAssertFalse(shown.contains(ordered[0].id), "a rule of the first screen is not repeated under Recent")
        XCTAssertEqual(shown.count, 2)
        var firstOnly = GrammarProgress()
        for (index, rule) in ordered.prefix(3).enumerated() { firstOnly.opened(rule.id, at: moment.addingTimeInterval(Double(index))) }
        XCTAssertEqual(GrammarRecent.shown(progress: firstOnly, in: small), [], "nothing left: Recent is not drawn")
        // Layout B lists categories, not rules: the three rules opened all show under Recent.
        XCTAssertEqual(GrammarListLayout.layout(ruleCount: grammar.rules.count), .b)
        XCTAssertEqual(GrammarRecent.shown(progress: firstOnly, in: grammar).count, 3, "even the first rules of the list: none is left out")
        XCTAssertEqual(GrammarRecent.shown(progress: progress, in: grammar).count, 3)
    }

    // MARK: Language of the rule text

    func testTheLanguageVectorsOfTheSpec() {
        func effective(_ setting: Any?, _ translation: String, _ interface: String) -> GrammarLanguage {
            GrammarLanguage.effective(setting: setting, translationLanguage: translation, interfaceLanguage: interface)
        }
        XCTAssertEqual(effective(true, "en", "en"), .es)
        XCTAssertEqual(effective(false, "es", "es"), .en)
        XCTAssertEqual(effective(nil, "es", "en"), .es)
        XCTAssertEqual(effective(nil, "fr", "en"), .en)
        XCTAssertEqual(effective(nil, "en", "en"), .en)
        XCTAssertEqual(effective(nil, "en", "es"), .es)
        XCTAssertEqual(effective(nil, "es", "es"), .es)
        XCTAssertEqual(effective(nil, "es", "fr"), .en)
        XCTAssertEqual(effective(nil, "fr", "de"), .en)
        // Not a boolean is absent.
        XCTAssertEqual(effective("true", "es", "en"), .es)
        XCTAssertEqual(effective("yes", "en", "es"), .es)
        XCTAssertEqual(effective(1, "en", "en"), .en)
        XCTAssertEqual(effective(0, "es", "en"), .es)
        XCTAssertEqual(effective(1.0, "en", "en"), .en)
        XCTAssertEqual(effective(NSNull(), "es", "fr"), .en)
        XCTAssertEqual(effective([1, 2], "en", "es"), .es)
        XCTAssertEqual(effective(["a": 1], "es", "en"), .es)
    }

    func testARegionOrACaseInALanguageCodeDoesNotMatter() {
        func effective(_ translation: String?, _ interface: String) -> GrammarLanguage {
            GrammarLanguage.effective(setting: nil, translationLanguage: translation, interfaceLanguage: interface)
        }
        XCTAssertEqual(effective("es-419", "en-US"), .es)
        XCTAssertEqual(effective("ES", "EN"), .es)
        XCTAssertEqual(effective("pt_BR", "es_CO"), .es)
        XCTAssertEqual(effective(nil, "en"), .en, "no translation language yet")
        XCTAssertEqual(effective("es", "pt-BR"), .en)
    }

    func testTheChoiceIsStoredAsABooleanAndIsNeverAbsentAgain() {
        XCTAssertEqual(GrammarLanguage.settingKey, "grammarInSpanish")
        XCTAssertTrue(GrammarLanguage.es.stored)
        XCTAssertFalse(GrammarLanguage.en.stored)
        // (absent, translation es, interface en) selects Español; choosing English stores false and shows English; choosing
        // Español stores true; the stored value then wins over any language.
        XCTAssertEqual(GrammarLanguage.effective(setting: nil, translationLanguage: "es", interfaceLanguage: "en"), .es)
        func effective(_ setting: Any?, _ translation: String) -> GrammarLanguage {
            GrammarLanguage.effective(setting: setting, translationLanguage: translation, interfaceLanguage: "en")
        }
        XCTAssertEqual(effective(GrammarLanguage.en.stored, "es"), .en)
        XCTAssertEqual(effective(GrammarLanguage.es.stored, "fr"), .es)
        XCTAssertEqual(GrammarText(en: "a", es: "b").text(for: GrammarLanguage.es.rawValue), "b")
    }
}

#if canImport(Darwin)
/// The Apple branch of `GrammarLanguage.boolean`, which cannot run on Linux: a Boolean read back from `UserDefaults` is
/// an NSNumber that `as? Bool` would also accept for 1 and 0, so only the number's own type may decide (SPEC S21).
/// Runs in the core job on macOS in CI.
final class GrammarLanguageDefaultsTests: XCTestCase {
    // Each write is preceded by removing the key: CoreFoundation treats the number 0 and `false` (1 and `true`) as
    // equal and may skip an overwrite, which would leave the old boolean in place.
    private var defaults: UserDefaults!
    private let suite = "grammar-language-tests"

    override func setUp() {
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
    }

    func testABooleanWrittenToTheDefaultsReadsAsABooleanAndANumberAsAbsent() {
        let key = GrammarLanguage.settingKey
        XCTAssertNil(GrammarLanguage.boolean(defaults.object(forKey: key)), "nothing written")
        defaults.removeObject(forKey: key)
        defaults.set(true, forKey: key)
        XCTAssertEqual(GrammarLanguage.boolean(defaults.object(forKey: key)), true)
        defaults.removeObject(forKey: key)
        defaults.set(false, forKey: key)
        XCTAssertEqual(GrammarLanguage.boolean(defaults.object(forKey: key)), false)
        defaults.removeObject(forKey: key)
        defaults.set(1, forKey: key)
        XCTAssertNil(GrammarLanguage.boolean(defaults.object(forKey: key)), "the number 1 is not true")
        defaults.removeObject(forKey: key)
        defaults.set(0, forKey: key)
        XCTAssertNil(GrammarLanguage.boolean(defaults.object(forKey: key)), "the number 0 is not false")
        defaults.removeObject(forKey: key)
        defaults.set(1.0, forKey: key)
        XCTAssertNil(GrammarLanguage.boolean(defaults.object(forKey: key)))
        defaults.removeObject(forKey: key)
        defaults.set("true", forKey: key)
        XCTAssertNil(GrammarLanguage.boolean(defaults.object(forKey: key)))
        XCTAssertNil(GrammarLanguage.boolean(NSNumber(value: 1)))
        XCTAssertNil(GrammarLanguage.boolean(NSNumber(value: 0)))
        XCTAssertEqual(GrammarLanguage.boolean(NSNumber(value: true)), true)
        XCTAssertEqual(GrammarLanguage.boolean(NSNumber(value: false)), false)
        XCTAssertEqual(GrammarLanguage.boolean(true), true)
        XCTAssertEqual(GrammarLanguage.boolean(false), false)
        XCTAssertNil(GrammarLanguage.boolean(1))
    }

    func testTheEffectiveLanguageFollowsOnlyARealBooleanFromTheDefaults() {
        let key = GrammarLanguage.settingKey
        func effective() -> GrammarLanguage {
            GrammarLanguage.effective(setting: defaults.object(forKey: key), translationLanguage: "es", interfaceLanguage: "en")
        }
        XCTAssertEqual(effective(), .es, "absent: Spanish translation on an English interface")
        defaults.removeObject(forKey: key)
        defaults.set(false, forKey: key)
        XCTAssertEqual(effective(), .en)
        defaults.removeObject(forKey: key)
        defaults.set(0, forKey: key)
        XCTAssertEqual(effective(), .es, "the number 0 is absent, not false")
        defaults.removeObject(forKey: key)
        defaults.set(true, forKey: key)
        XCTAssertEqual(effective(), .es)
    }
}
#endif
