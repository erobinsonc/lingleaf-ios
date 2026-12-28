import XCTest
@testable import LingleafCore

/// The Grammar rules: the bundled file loads, a crafted one is refused at the first problem, and the
/// search finds rules as SPEC.md S20 says.
final class GrammarRulesTests: XCTestCase {
    // MARK: Loading

    func testTheBundledRulesLoad() throws {
        let grammar = GrammarRules.shared
        XCTAssertEqual(grammar.rules.count, 79, "the bundled grammar-rules.json must load")
        XCTAssertEqual(grammar.categories.map(\.id), ["sentence", "verbs", "prepositions", "sounds", "words", "phrasal-verbs"])
        XCTAssertEqual(grammar.rules(in: "sounds").map(\.id), ["ed-sounds", "s-sounds", "no-e-before-s", "stress-tion",
                                                              "ship-sheep", "magic-e", "silent-letters"])
        let words = ["false-friends", "less-ful", "ly-adverbs", "como-how-like-as", "esperar-wait-hope-expect",
                     "llevar-take-bring-carry-wear", "tiempo-time-times-weather",
                     "say-tell", "ing-ed-adjectives", "false-friends-things", "false-friends-verbs",
                     "un-in-dis", "re-mis-over", "er-or-ist", "ness-ity-ment", "able-ible", "y-ous",
                     "make-do-take", "spelling-ph-th"]
        XCTAssertEqual(grammar.rules(in: "words").map(\.id), words)
        let phrasal = ["phrasal-routine", "phrasal-movement", "phrasal-look", "phrasal-story", "phrasal-it",
                       "phrasal-up-out-off"]
        XCTAssertEqual(grammar.rules(in: "phrasal-verbs").map(\.id), phrasal)
        XCTAssertEqual(grammar.rules.reduce(0) { $0 + $1.practice.count }, 500, "every item of every rule")
        let prepositions = ["time-prepositions", "place-prepositions", "for-since-ago", "preposition-ing"]
        XCTAssertEqual(grammar.rules(in: "prepositions").map(\.id), prepositions)
        XCTAssertNil(grammar.rule(id: "nope"))
        let time = try XCTUnwrap(grammar.rule(id: "time-prepositions"))
        XCTAssertEqual(time.level, "A1")
        XCTAssertEqual(time.title.text(for: "es"), "In, on, at: tiempo")
        XCTAssertEqual(time.title.text(for: "fr"), "In, on, at: time")
        XCTAssertEqual(time.lines.lines(for: "es").count, time.lines.lines(for: "en").count)
        XCTAssertNotNil(time.note)
        XCTAssertNotNil(time.spanish)
        XCTAssertEqual(time.books.mode, .patterns)
        XCTAssertEqual(try XCTUnwrap(grammar.rule(id: "his-her-its")).books, GrammarBooks(mode: .none, patterns: []))
        XCTAssertNil(try XCTUnwrap(grammar.rule(id: "present-s")).note)
    }

    func testAPracticeItemFillsItsGapAndKnowsTheRightOption() throws {
        let time = try XCTUnwrap(GrammarRules.shared.rule(id: "time-prepositions"))
        let item = time.practice[0]
        XCTAssertEqual(item.kind, .gap)
        XCTAssertEqual(item.correct, "on")
        XCTAssertTrue(item.isRight(1))
        XCTAssertFalse(item.isRight(0))
        XCTAssertEqual(item.filled(with: 1), "I'll see you on Monday.")
        XCTAssertEqual(item.filled(with: 9), "")
        let order = try XCTUnwrap(GrammarRules.shared.rule(id: "question-order"))
        XCTAssertEqual(order.practice[0].kind, .choose)
        XCTAssertEqual(order.practice[0].filled(with: 1), "Where she lives?")
        XCTAssertEqual(order.practice[0].ask?.text(for: "es"), "Elige la pregunta.")
    }

    func testAnItemKeepsItsFixedOrderAndItsSpanishStimulus() throws {
        let time = try XCTUnwrap(GrammarRules.shared.rule(id: "time-prepositions"))
        XCTAssertTrue(time.practice[0].fixedOrder)
        XCTAssertNil(time.practice[0].textLang)
        let there = try XCTUnwrap(GrammarRules.shared.rule(id: "subject-it-there"))
        XCTAssertFalse(there.practice[0].fixedOrder, "absent means shuffled")
        let spanish = try XCTUnwrap(there.practice.last)
        XCTAssertEqual(spanish.textLang, "es")
        XCTAssertEqual(spanish.kind, .choose)
    }

    func testEveryBundledItemHasExactlyOneRightOptionWithItsFeedback() {
        for rule in GrammarRules.shared.rules {
            for item in rule.practice {
                XCTAssertEqual(item.options.indices.filter { item.isRight($0) }.count, 1, item.id)
                XCTAssertEqual(item.feedback.count, item.options.count, item.id)
            }
        }
    }

    // MARK: Refusals

    private static let bundled: Data = {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appending(path: "../../Sources/LingleafCore/Resources/grammar-rules.json").standardizedFileURL
        return (try? Data(contentsOf: url)) ?? Data()
    }()

    /// The bundled file with `edit` applied to its top level.
    private func edited(_ edit: (inout [String: Any]) -> Void) throws -> Data {
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: Self.bundled) as? [String: Any])
        edit(&json)
        return try JSONSerialization.data(withJSONObject: json)
    }

    /// The bundled file with `edit` applied to its first rule.
    private func rule(_ edit: (inout [String: Any]) -> Void) throws -> Data {
        try edited { json in
            var rules = json["rules"] as? [[String: Any]] ?? []
            edit(&rules[0])
            json["rules"] = rules
        }
    }

    /// The bundled file with `edit` applied to the first practice item of its first rule.
    private func item(_ edit: (inout [String: Any]) -> Void) throws -> Data {
        try rule { rule in
            var items = rule["practice"] as? [[String: Any]] ?? []
            edit(&items[0])
            rule["practice"] = items
        }
    }

    private func refused(_ data: Data, _ message: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try GrammarRules.load(data), message, file: file, line: line)
    }

    func testTheBundledDataLoadsFromBytes() throws {
        XCTAssertEqual(try GrammarRules.load(Self.bundled).rules.count, 79)
    }

    func testAFileThatIsTooLargeTooDeepOrAnotherSchemaIsRefused() throws {
        XCTAssertThrowsError(try GrammarRules.load(Data(repeating: 0x20, count: GrammarRules.maxBytes + 1))) {
            XCTAssertEqual($0 as? GrammarRulesError, .tooLarge)
        }
        let deep = Data((String(repeating: "[", count: 9) + String(repeating: "]", count: 9)).utf8)
        XCTAssertThrowsError(try GrammarRules.load(deep)) { XCTAssertEqual($0 as? GrammarRulesError, .tooDeep) }
        refused(try edited { $0["schema"] = 2 }, "schema 2")
        refused(try edited { $0["extra"] = 1 }, "unknown top-level key")
        refused(try edited { $0["schema"] = nil }, "missing schema")
        refused(Data("[]".utf8), "not an object")
    }

    func testAnUnknownOrMissingFieldIsRefused() throws {
        refused(try rule { $0["extra"] = "x" }, "unknown key in a rule")
        refused(try rule { $0["title"] = nil }, "missing title")
        refused(try rule { $0["title"] = ["en": "A", "es": "B", "fr": "C"] }, "unknown language")
        refused(try item { $0["hint"] = "x" }, "unknown key in an item")
        refused(try item { $0["kind"] = "type" }, "unknown kind")
        refused(try rule { $0["contrast"] = ["forms": ["a", "b"], "extra": 1] }, "unknown key in contrast")
    }

    func testARuleOutOfShapeIsRefused() throws {
        refused(try rule { $0["id"] = "Time" }, "id with capitals")
        refused(try rule { $0["id"] = String(repeating: "a", count: 41) }, "id too long")
        refused(try rule { $0["category"] = "grammar" }, "unknown category")
        refused(try rule { $0["level"] = "C3" }, "unknown level")
        refused(try rule { $0["level"] = "b2" }, "a level in lower case")
        refused(try rule { $0["rule"] = ["en": ["1", "2", "3", "4", "5"], "es": ["1", "2", "3", "4", "5"]] }, "5 rule lines")
        refused(try rule { $0["rule"] = ["en": ["1", "2"], "es": ["1"]] }, "lines differ by language")
        refused(try rule { $0["rule"] = ["en": [String](), "es": [String]()] }, "no rule lines")
        refused(try rule { $0["examples"] = [["en": "One.", "es": "Uno."]] }, "1 example")
        refused(try rule { $0["contrast"] = ["forms": ["only one"]] }, "one contrast form")
        refused(try rule { $0["contrast"] = ["forms": ["a", "b"], "gloss": ["en": "", "es": "x"]] }, "empty gloss")
        refused(try rule { $0["note"] = ["en": "x", "es": ""] }, "empty note")
        refused(try rule { $0["aliases"] = [String]() }, "no aliases")
        refused(try rule { $0["aliases"] = [String(repeating: "a", count: 41)] }, "alias too long")
        refused(try rule { $0["practice"] = [] }, "no practice")
        refused(try rule { $0["title"] = ["en": String(repeating: "a", count: 401), "es": "x"] }, "text too long")
        refused(try rule { $0["title"] = ["en": "bad\u{202E}text", "es": "x"] }, "bidirectional control")
        refused(try rule { $0["title"] = ["en": "bad\ntext", "es": "x"] }, "newline")
    }

    func testAPracticeItemOutOfShapeIsRefused() throws {
        refused(try item { $0["answer"] = 3 }, "answer out of range")
        refused(try item { $0["answer"] = -1 }, "negative answer")
        refused(try item { $0["options"] = ["in"]; $0["feedback"] = [["en": "a", "es": "b"]] }, "one option")
        refused(try item { $0["options"] = ["in", "in", "at"] }, "repeated option")
        refused(try item { $0["options"] = ["in", "on", ""] }, "empty option")
        refused(try item { $0["feedback"] = [["en": "a", "es": "b"]] }, "feedback count")
        refused(try item { $0["text"] = "No gap here." }, "no gap")
        refused(try item { $0["text"] = "___ and ___" }, "two gaps")
        refused(try item { $0["text"] = nil }, "gap item without text")
        refused(try item { $0["kind"] = "choose" }, "choose without ask")
        refused(try item { $0["kind"] = "choose"; $0["ask"] = ["en": "Pick.", "es": "Elige."]; $0["text"] = "" }, "choose with empty text")
        refused(try item { $0["level"] = "C3" }, "item level")
        for level in ["A1", "A2", "B1", "B2", "C1", "C2"] {
            XCTAssertNoThrow(try GrammarRules.load(try item { $0["level"] = level }), level)
            XCTAssertNoThrow(try GrammarRules.load(try rule { $0["level"] = level }), level)
        }
        refused(try item { $0["id"] = "A B" }, "item id")
    }

    func testDuplicatesAreRefused() throws {
        refused(try edited { json in
            var rules = json["rules"] as? [[String: Any]] ?? []
            rules[1]["id"] = rules[0]["id"]
            json["rules"] = rules
        }, "duplicate rule id")
        refused(try edited { json in
            var rules = json["rules"] as? [[String: Any]] ?? []
            let first = rules[0]["practice"] as? [[String: Any]] ?? []
            var second = rules[1]["practice"] as? [[String: Any]] ?? []
            second[0]["id"] = first[0]["id"]
            rules[1]["practice"] = second
            json["rules"] = rules
        }, "duplicate item id across rules")
        refused(try edited { json in
            var categories = json["categories"] as? [[String: Any]] ?? []
            categories[1]["id"] = categories[0]["id"]
            json["categories"] = categories
        }, "duplicate category id")
        refused(try edited { json in
            var categories = json["categories"] as? [[String: Any]] ?? []
            categories[0]["id"] = "Bad Id"
            json["categories"] = categories
        }, "category id")
        refused(try edited { json in
            var categories = json["categories"] as? [[String: Any]] ?? []
            categories[0]["title"] = ["en": "", "es": "x"]
            json["categories"] = categories
        }, "category title")
    }

    func testTheBundledRulesPassThroughSharedReadingTwice() {
        // `shared` is read once and is the same value every time.
        XCTAssertEqual(GrammarRules.shared.rules.map(\.id), GrammarRules.shared.rules.map(\.id))
        XCTAssertTrue(GrammarRules.isSlug("time-prepositions-1"))
        XCTAssertFalse(GrammarRules.isSlug(""))
    }

    // MARK: Search

    private var rules: [GrammarRule] { GrammarRules.shared.rules }

    private func ids(_ query: String) -> [String] { GrammarSearch.search(query, in: rules).map(\.id) }

    func testSearchIgnoresCaseAndAccents() {
        XCTAssertTrue(ids("pasado").contains("irregular-past"))
        XCTAssertEqual(ids("PASADO"), ids("pasado"))
        XCTAssertTrue(ids("había").contains("subject-it-there"))
        XCTAssertEqual(ids("habia"), ids("había"))
        XCTAssertEqual(GrammarSearch.words("Niño, DON'T-go! 5 mayo"), ["nino", "don", "t", "go", "mayo"], "digits are no words")
        XCTAssertEqual(GrammarSearch.words("Ni\u{F1}o"), GrammarSearch.words("Nin\u{303}o"), "precomposed and decomposed read the same")
        XCTAssertEqual(GrammarSearch.words("CAFÉ"), ["cafe"])
        XCTAssertEqual(GrammarSearch.words("one\u{2014}two\u{A0}three_four"), ["one", "two", "three", "four"], "all split")
        XCTAssertEqual(GrammarSearch.words(""), [])
        XCTAssertEqual(GrammarSearch.words("123 !?"), [])
    }

    func testSearchNeedsEveryWordToStartAWord() {
        XCTAssertTrue(Set(ids("prepos")).isSuperset(of: ["place-prepositions", "time-prepositions"]))
        XCTAssertTrue(ids("past irreg").contains("irregular-past"))
        XCTAssertEqual(ids("irregular zzzz"), [])
        XCTAssertEqual(ids("zzzz"), [])
    }

    func testEveryQueryWordNeedsAWordItPrefixesInAnyOfTheTextsOfBothLanguages() {
        let rule = GrammarRules.shared.rules[0]
        let texts = [rule.title.en, rule.title.es, rule.lines.en[0], rule.lines.es[0], rule.examples[0].en, rule.examples[0].es,
                     rule.aliases[0]]
        for text in texts {
            let word = GrammarSearch.words(text)[0]
            XCTAssertTrue(GrammarSearch.matches(rule, query: String(word.prefix(3))), "\(word) starts a word of \(rule.id)")
            XCTAssertFalse(GrammarSearch.matches(rule, query: word + "qq"), "a word is matched from its start, not past its end")
        }
        XCTAssertFalse(GrammarSearch.matches(rule, query: "ts"), "a word in the middle of another is no match")
    }

    func testAnEmptyOrLongQueryIsHandled() {
        XCTAssertEqual(ids("").count, rules.count)
        XCTAssertEqual(ids("  ,, ").count, rules.count)
        XCTAssertEqual(ids(String(repeating: "a", count: 500)), [])
        // Only the first 100 code points of the query are looked at: a word after them is ignored.
        let padded = "irregular" + String(repeating: " ", count: GrammarSearch.maxQuery - 9)
        XCTAssertTrue(ids(padded + "zzzz").contains("irregular-past"), "the part past 100 is cut")
        XCTAssertEqual(ids(String(padded.dropLast()) + "zzzz"), [], "zzzz starts inside the first 100")
    }

    func testSearchFindsRulesByExampleAndAlias() {
        XCTAssertTrue(ids("lighthouse").isEmpty)
        XCTAssertTrue(ids("panadería").contains("present-s"))
        XCTAssertTrue(ids("nadie").contains("single-negative"))
    }
}
