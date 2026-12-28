import Foundation
import os

/// The Grammar tab's content (`Resources/grammar-rules.json`, identical in lingleaf-android): rules,
/// examples and practice items bundled in the app. Read once and strictly (SPEC.md, Grammar rules
/// data): anything unexpected refuses the whole file.
public struct GrammarRules: Sendable {
    /// Largest file accepted, in bytes (the file is about 360 KB with 55 rules).
    static let maxBytes = 512 * 1024
    static let maxDepth = 8
    static let schemaVersion = 1
    static let levels: Set<String> = ["A1", "A2", "B1", "B2", "C1", "C2"]
    /// Longest text of any field, in characters.
    static let maxText = 400
    static let maxAlias = 40
    static let maxRules = 200
    static let maxCategories = 20
    static let gap = "___"

    /// The shipped rules, read once. A file that is missing, unreadable or refused stops debug builds
    /// and tests; a release build gets no rules instead (the tab then says there is nothing yet).
    public static let shared: GrammarRules = {
        do {
            guard let url = Bundle.module.url(forResource: "grammar-rules", withExtension: "json") else {
                throw GrammarRulesError.invalid("grammar-rules.json is missing")
            }
            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }
            return try load(handle.read(upToCount: maxBytes + 1) ?? Data())
        } catch {
            // A static message: nothing from the file reaches the log.
            Logger(subsystem: "app.lingleaf", category: "GrammarRules").fault("grammar-rules.json refused; using no rules")
            assertionFailure("grammar-rules.json: \(error)")
            return GrammarRules(categories: [], rules: [])
        }
    }()

    public let categories: [GrammarCategory]
    public let rules: [GrammarRule]

    /// False when the bundled file was refused and there are no rules: progress must then not be saved
    /// (see `GrammarProgress.encoded(for:)`).
    public var isAvailable: Bool { !rules.isEmpty }

    /// The item ids of every rule, to read saved progress against.
    public var knownItems: [String: Set<String>] {
        Dictionary(uniqueKeysWithValues: rules.map { ($0.id, Set($0.practice.map(\.id))) })
    }

    public func rule(id: String) -> GrammarRule? { rules.first { $0.id == id } }

    public func rules(in category: String) -> [GrammarRule] { rules.filter { $0.category == category } }

    // MARK: Loading

    /// Reads the rules, refusing the file whole at the first problem.
    static func load(_ data: Data) throws -> GrammarRules {
        guard data.count <= maxBytes else { throw GrammarRulesError.tooLarge }
        guard JSONGuard.isShallow(data, maxDepth: maxDepth) else { throw GrammarRulesError.tooDeep }
        // Validated whole before decoding (as for saved progress), then read by bytes: a raw control character, a JSON
        // null anywhere, or a `schema` or `answer` that is not an integer literal (`1.0`) refuses the file.
        guard (try? JSONSerialization.jsonObject(with: data)) is [String: Any],
              let clean = GrammarJSON.scrubbed(data, integerKeys: ["schema", "answer"], policy: .strict)
        else { throw GrammarRulesError.malformed("not strict JSON") }
        let file = try JSONDecoder().decode(GrammarFile.self, from: clean)
        let result = GrammarRules(categories: file.categories, rules: file.rules)
        try result.validate()
        return result
    }

    private static func check(_ ok: Bool, _ problem: @autoclosure () -> String) throws {
        if !ok { throw GrammarRulesError.invalid(problem()) }
    }

    private func validate() throws {
        try Self.check(categories.count <= Self.maxCategories && rules.count <= Self.maxRules, "too many categories or rules")
        let categoryIDs = Set(categories.map(\.id))
        try Self.check(categoryIDs.count == categories.count, "duplicate category")
        for category in categories {
            try Self.check(Self.isSlug(category.id), "category \(category.id)")
            try Self.check(Self.isText(category.title.en) && Self.isText(category.title.es), "category \(category.id) title")
        }
        try Self.check(Set(rules.map(\.id)).count == rules.count, "duplicate rule id")
        var itemIDs = Set<String>()
        for rule in rules {
            try Self.validate(rule, categoryIDs: categoryIDs)
            for item in rule.practice {
                try Self.check(itemIDs.insert(item.id).inserted, "duplicate item id \(item.id)")
                try Self.validate(item)
            }
        }
    }

    private static func validate(_ rule: GrammarRule, categoryIDs: Set<String>) throws {
        let id = rule.id
        try check(isSlug(id), "rule id \(id)")
        try check(categoryIDs.contains(rule.category), "\(id): unknown category")
        try check(levels.contains(rule.level), "\(id): unknown level")
        try check(isText(rule.title.en) && isText(rule.title.es), "\(id): title")
        let lineCount = rule.lines.en.count
        try check((1...4).contains(lineCount) && lineCount == rule.lines.es.count, "\(id): 1–4 rule lines in both languages")
        try check((rule.lines.en + rule.lines.es).allSatisfy(isText), "\(id): rule line")
        try check((2...4).contains(rule.examples.count), "\(id): 2–4 examples")
        try check(rule.examples.allSatisfy { isText($0.en) && isText($0.es) }, "\(id): example")
        try check(rule.contrast.forms.count == 2 && rule.contrast.forms.allSatisfy(isText), "\(id): contrast needs two forms")
        try check(isPair(rule.contrast.gloss), "\(id): contrast gloss")
        try check(isPair(rule.note) && isPair(rule.spanish), "\(id): note or Spanish-speaker line")
        try validate(books: rule.books, id)
        try check((1...20).contains(rule.aliases.count), "\(id): 1–20 aliases")
        try check(rule.aliases.allSatisfy { isText($0) && $0.unicodeScalars.count <= maxAlias }, "\(id): alias")
        try check((3...12).contains(rule.practice.count), "\(id): 3–12 practice items")
    }

    /// `none` has no patterns; `patterns` has 1-12, each of 1-5 words separated by exactly one space. A word is
    /// either `*` alone (any one word) or 1+ alternatives separated by a single `|`, each 1+ of a-z.
    private static func validate(books: GrammarBooks, _ id: String) throws {
        switch books.mode {
        case .none:
            try check(books.patterns.isEmpty, "\(id): books none has no patterns")
        case .patterns:
            try check((1...12).contains(books.patterns.count), "\(id): 1-12 book patterns")
            for pattern in books.patterns {
                let words = pattern.split(separator: " ", omittingEmptySubsequences: false)
                try check((1...5).contains(words.count) && words.allSatisfy(isBookWord), "\(id): book pattern \(pattern)")
            }
        }
    }

    /// One English word of a–z, 1 to 20 letters (what Listen says on a sound item).
    private static func isListenWord(_ text: String) -> Bool {
        (1...20).contains(text.utf8.count) && text.utf8.allSatisfy { (0x61...0x7A).contains($0) }
    }

    private static func isBookWord(_ word: Substring) -> Bool {
        word == "*" || word.split(separator: "|", omittingEmptySubsequences: false).allSatisfy { alternative in
            !alternative.isEmpty && alternative.utf8.allSatisfy { (0x61...0x7A).contains($0) }
        }
    }

    private static func validate(_ item: PracticeItem) throws {
        try check(isSlug(item.id), "item id \(item.id)")
        try check(levels.contains(item.level), "\(item.id): unknown level")
        let optionCount = item.options.count
        try check((2...4).contains(optionCount) && Set(item.options).count == optionCount, "\(item.id): 2–4 distinct options")
        try check(item.options.allSatisfy(isText), "\(item.id): option")
        try check(item.options.indices.contains(item.answer), "\(item.id): answer out of range")
        try check(item.feedback.count == item.options.count, "\(item.id): one feedback line per option")
        try check(item.feedback.allSatisfy { isText($0.en) && isText($0.es) }, "\(item.id): feedback")
        try check(isPair(item.ask), "\(item.id): ask")
        let spanishOK = item.textLang == nil || (item.textLang == "es" && item.kind == .choose)
        try check(spanishOK, "\(item.id): textLang is es, on a choose item only")
        // Listen says the stimulus, so the stimulus is one English word of a–z on a choose item.
        let listenOK = !item.listen || (item.kind == .choose && item.textLang == nil && item.text.map(isListenWord) == true)
        try check(listenOK, "\(item.id): listen is on a choose item with one English word as its text")
        try check(item.focus.map { isFocus($0, of: item) } ?? true, "\(item.id): focus is once in an English choose text, as whole words")
        switch item.kind {
        case .gap:
            try check(item.ask == nil, "\(item.id): a gap item has no ask")
            try check(item.text.map { isText($0) && $0.components(separatedBy: gap).count == 2 } ?? false, "\(item.id): one gap")
        case .choose:
            try check(item.ask != nil, "\(item.id): choose needs ask")
            try check(item.text.map(isText) ?? false, "\(item.id): a choose item needs a visible stimulus")
        }
    }

    private static func isFocus(_ focus: String, of item: PracticeItem) -> Bool {
        guard item.kind == .choose, item.textLang == nil, !item.listen, isText(focus), focus.first?.isLetter == true,
              let text = item.text else { return false }
        let parts = text.components(separatedBy: focus)
        guard parts.count == 2 else { return false }
        return parts[0].last?.isLetter != true && parts[1].first?.isLetter != true && focus.last?.isLetter == true
    }

    /// An absent pair is fine; a present one needs both texts.
    private static func isPair(_ pair: GrammarText?) -> Bool {
        pair.map { isText($0.en) && isText($0.es) } ?? true
    }

    /// Lower-case a–z, digits and hyphens, 1–40 bytes: the stable ids saved progress refers to.
    static func isSlug(_ text: String) -> Bool {
        (1...40).contains(text.utf8.count)
            && text.utf8.allSatisfy { (0x61...0x7A).contains($0) || (0x30...0x39).contains($0) || $0 == 0x2D }
    }

    /// Characters no text may hold: controls, invisible formatting (bidi, zero-width), line and paragraph separators and
    /// private use. These categories are stable across Unicode versions.
    private static let forbidden: Set<Unicode.GeneralCategory> = [
        .control, .format, .lineSeparator, .paragraphSeparator, .privateUse,
    ]

    /// The only blocks a text may use (SPEC.md, Grammar rules data), whole blocks, fixed, identical on Android: Basic Latin,
    /// Latin-1 Supplement, Latin Extended-A and B (U+0000..U+024F), IPA Extensions, Spacing Modifier Letters, Combining
    /// Diacritical Marks (U+0250..U+036F), General Punctuation (U+2000..U+206F) and Arrows (U+2190..U+21FF). A fixed list,
    /// not the category "unassigned" (Cn), which follows the Unicode version of each OS: the same file is read the same
    /// everywhere. It leaves out every noncharacter (U+FFFE, U+FFFF, U+FDD0..U+FDEF), CJK, emoji and the other scripts. The
    /// blocks hold reserved scalars (e.g. U+2065) that are Cn in every Unicode version: the code never reads Cn, so they pass
    /// the same way everywhere (the bundled files hold none).
    static let allowedBlocks: [ClosedRange<UInt32>] = [0x0000...0x036F, 0x2000...0x206F, 0x2190...0x21FF]

    static func isAllowed(_ scalar: Unicode.Scalar) -> Bool {
        allowedBlocks.contains { $0.contains(scalar.value) }
    }

    /// Inside the blocks, refused one by one: U+2065 (reserved, default-ignorable), U+034F (combining grapheme joiner, an
    /// invisible mark), U+2024 and U+2044 (dot leader, fraction slash: no text uses them). Every space separator (Zs) but
    /// U+0020 is refused too: U+00A0, U+2000..U+200A, U+202F, U+205F (and U+3000, outside the blocks).
    private static let refusedScalars: Set<UInt32> = [0x2065, 0x034F, 0x2024, 0x2044]

    private static func isAcceptable(_ scalar: Unicode.Scalar) -> Bool {
        guard isAllowed(scalar), !refusedScalars.contains(scalar.value),
              !forbidden.contains(scalar.properties.generalCategory) else { return false }
        return scalar.properties.generalCategory != .spaceSeparator || scalar.value == 0x20
    }

    /// Not blank, at most `maxText` code points (as on Android: a combining mark counts), only the allowed blocks, none
    /// forbidden. The one text rule of every bundled file (rules, irregular verbs, verb sentences).
    static func isText(_ text: String) -> Bool { isText(text, max: maxText) }

    /// `isText` with another cap (the verb sentences' `en`, `es`, `spoken` and `reason`, the table's texts).
    static func isText(_ text: String, max: Int) -> Bool {
        !text.unicodeScalars.allSatisfy({ $0.value == 0x20 }) && text.unicodeScalars.count <= max
            && text.unicodeScalars.allSatisfy(isAcceptable)
            && marksAreFew(text)
    }

    /// A non-spacing mark (Mn; Android: NON_SPACING_MARK) follows a letter, a digit or another mark, never a space or a
    /// punctuation mark, and at most 2 follow in a row: a stack of marks, alone or spread over spaces, is how text is made
    /// unreadable (a + 2 marks + space + 2 marks + space + 2 marks is refused).
    private static func marksAreFew(_ text: String) -> Bool {
        var run = 0
        var previous: Unicode.GeneralCategory?
        for scalar in text.unicodeScalars {
            let category = scalar.properties.generalCategory
            if category == .nonspacingMark {
                guard let previous, previous == .nonspacingMark || isLetterOrDigit(previous), run < 2 else { return false }
                run += 1
            } else {
                run = 0
            }
            previous = category
        }
        return true
    }

    /// Lu, Ll, Lt, Lm, Lo or Nd (Android: UPPERCASE_LETTER, LOWERCASE_LETTER, TITLECASE_LETTER, MODIFIER_LETTER, OTHER_LETTER,
    /// DECIMAL_DIGIT_NUMBER). Not Nl or No: no mark after "²", "½" or a Roman numeral.
    private static func isLetterOrDigit(_ category: Unicode.GeneralCategory) -> Bool {
        [.uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter, .decimalNumber].contains(category)
    }
}

enum GrammarRulesError: Error, Equatable {
    case tooLarge
    case tooDeep
    case malformed(String)
    case invalid(String)
}

/// A pair of texts, one per interface language.
public struct GrammarText: Equatable, Sendable {
    public let en: String
    public let es: String

    /// The text in `language` ("es" → Spanish; any other language reads the English text).
    public func text(for language: String) -> String { language == "es" ? es : en }
}

public struct GrammarCategory: Equatable, Sendable {
    public let id: String
    public let title: GrammarText
}

public struct GrammarLines: Equatable, Sendable {
    public let en: [String]
    public let es: [String]

    public func lines(for language: String) -> [String] { language == "es" ? es : en }
}

public struct GrammarExample: Equatable, Sendable {
    public let en: String
    public let es: String
}

/// The "Don't mix up" line: two correct forms and an optional gloss of what each means.
public struct GrammarContrast: Equatable, Sendable {
    public let forms: [String]
    public let gloss: GrammarText?
}

/// How "In your books" finds sentences for a rule (SPEC.md S23): none, or word patterns ("on monday|tuesday",
/// "there is|are"; `|` lists alternatives, `*` is any word).
public struct GrammarBooks: Equatable, Sendable {
    public enum Mode: String, Sendable { case none, patterns }

    public let mode: Mode
    public let patterns: [String]
}

public struct PracticeItem: Equatable, Sendable {
    public enum Kind: String, Sendable { case gap, choose }

    public let id: String
    public let level: String
    public let kind: Kind
    /// A sentence with one "___" (`gap`); the visible stimulus of a `choose` item (a situation, a question or a Spanish sentence).
    public let text: String?
    /// The instruction of a `choose` item ("Choose the question.").
    public let ask: GrammarText?
    public let options: [String]
    public let answer: Int
    /// One line per option, in the options' order: why it is right or not.
    public let feedback: [GrammarText]
    /// True: shown in the file's order (a, an, the; in, on, at). Otherwise shuffled (SPEC.md, "Option order").
    public let fixedOrder: Bool
    /// "es" when `text` is a Spanish sentence (a `choose` item): drawn only for a learner whose translation or
    /// interface language is Spanish. nil for English text.
    public let textLang: String?
    /// True: the item shows a Listen button that says its `text`, one English word (the sound items of -ed and -s).
    public let listen: Bool
    /// The part of `text` a meaning item asks about, shown in bold ("must have gone"). It is in `text` exactly once, as whole words.
    public let focus: String?

    public var correct: String { options[answer] }

    public func isRight(_ option: Int) -> Bool { option == answer }

    /// The sentence with the option in the gap (`gap`), else the option.
    public func filled(with option: Int) -> String {
        guard options.indices.contains(option) else { return "" }
        guard kind == .gap, let text else { return options[option] }
        return text.replacingOccurrences(of: GrammarRules.gap, with: options[option])
    }
}

public struct GrammarRule: Equatable, Sendable {
    public let id: String
    public let category: String
    public let level: String
    public let title: GrammarText
    public let lines: GrammarLines
    public let examples: [GrammarExample]
    public let contrast: GrammarContrast
    public let note: GrammarText?
    /// A line for Spanish speakers where Spanish interferes (S21).
    public let spanish: GrammarText?
    public let aliases: [String]
    public let books: GrammarBooks
    /// The first item is the pretest of a first visit.
    public let practice: [PracticeItem]
}

// MARK: Strict decoding

struct GrammarKey: CodingKey {
    let stringValue: String
    var intValue: Int? { nil }
    init(_ string: String) { stringValue = string }
    init(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { nil }
}

extension Decoder {
    /// The object's container, refusing a key outside `required` + `optional` or a missing required one.
    func strictObject(_ required: Set<String>, optional: Set<String> = []) throws -> KeyedDecodingContainer<GrammarKey> {
        let keyed = try self.container(keyedBy: GrammarKey.self)
        let keys = Set(keyed.allKeys.map(\.stringValue))
        if let unknown = keys.subtracting(required).subtracting(optional).min() {
            throw GrammarRulesError.malformed("unknown key \(unknown)")
        }
        if let missing = required.subtracting(keys).min() { throw GrammarRulesError.malformed("missing key \(missing)") }
        return keyed
    }
}

extension KeyedDecodingContainer where K == GrammarKey {
    func value<T: Decodable>(_ key: String) throws -> T { try decode(T.self, forKey: GrammarKey(key)) }
    /// Absent is fine; a key that is present must hold a value of the right type (a JSON null is refused).
    func optional<T: Decodable>(_ key: String) throws -> T? {
        contains(GrammarKey(key)) ? try decode(T.self, forKey: GrammarKey(key)) : nil
    }
}

private struct GrammarFile: Decodable {
    let categories: [GrammarCategory]
    let rules: [GrammarRule]

    init(from decoder: Decoder) throws {
        let c = try decoder.strictObject(["schema", "categories", "rules"])
        // First: a future schema is refused as such, whatever else it holds.
        let version: Int = try c.value("schema")
        guard version == GrammarRules.schemaVersion else { throw GrammarRulesError.invalid("schema \(version)") }
        categories = try c.value("categories")
        rules = try c.value("rules")
    }
}

extension GrammarText: Decodable {
    public init(from decoder: Decoder) throws {
        let c = try decoder.strictObject(["en", "es"])
        en = try c.value("en")
        es = try c.value("es")
    }
}

extension GrammarCategory: Decodable {
    public init(from decoder: Decoder) throws {
        let c = try decoder.strictObject(["id", "title"])
        id = try c.value("id")
        title = try c.value("title")
    }
}

extension GrammarLines: Decodable {
    public init(from decoder: Decoder) throws {
        let c = try decoder.strictObject(["en", "es"])
        en = try c.value("en")
        es = try c.value("es")
    }
}

extension GrammarExample: Decodable {
    public init(from decoder: Decoder) throws {
        let c = try decoder.strictObject(["en", "es"])
        en = try c.value("en")
        es = try c.value("es")
    }
}

extension GrammarContrast: Decodable {
    public init(from decoder: Decoder) throws {
        let c = try decoder.strictObject(["forms"], optional: ["gloss"])
        forms = try c.value("forms")
        gloss = try c.optional("gloss")
    }
}

extension GrammarBooks.Mode: Decodable {}

extension GrammarBooks: Decodable {
    public init(from decoder: Decoder) throws {
        let c = try decoder.strictObject(["mode"], optional: ["patterns"])
        mode = try c.value("mode")
        patterns = try c.optional("patterns") ?? []
        // `patterns: []` for mode none is the same as no key; mode patterns is checked in validation.
    }
}

extension PracticeItem.Kind: Decodable {}

extension PracticeItem: Decodable {
    public init(from decoder: Decoder) throws {
        let c = try decoder.strictObject(
            ["id", "level", "kind", "options", "answer", "feedback"], optional: ["text", "ask", "fixedOrder", "textLang", "listen", "focus"]
        )
        id = try c.value("id")
        level = try c.value("level")
        kind = try c.value("kind")
        text = try c.optional("text")
        ask = try c.optional("ask")
        options = try c.value("options")
        answer = try c.value("answer")
        feedback = try c.value("feedback")
        fixedOrder = try c.optional("fixedOrder") ?? false
        textLang = try c.optional("textLang")
        listen = try c.optional("listen") ?? false
        focus = try c.optional("focus")
    }
}

extension GrammarRule: Decodable {
    public init(from decoder: Decoder) throws {
        let c = try decoder.strictObject(
            ["id", "category", "level", "title", "rule", "examples", "contrast", "aliases", "books", "practice"],
            optional: ["note", "spanish"]
        )
        id = try c.value("id")
        category = try c.value("category")
        level = try c.value("level")
        title = try c.value("title")
        lines = try c.value("rule")
        examples = try c.value("examples")
        contrast = try c.value("contrast")
        note = try c.optional("note")
        spanish = try c.optional("spanish")
        aliases = try c.value("aliases")
        books = try c.value("books")
        practice = try c.value("practice")
    }
}
