import XCTest
@testable import LingleafCore

/// "Save word" on a verb page and the word card's link to it (SPEC S24).
final class VerbSavingTests: XCTestCase {
    private let table = IrregularVerbs.shared
    private func verb(_ base: String) throws -> IrregularVerb { try XCTUnwrap(table.verb(base: base)) }
    private func library() -> Library { Library(storage: MemoryStorage()) }

    func testEveryVerbAndTwinSavesItsContextSentenceWithTheBaseMarked() {
        for verb in table.verbs {
            for senseIndex in verb.homonym == nil ? [0] : [0, 1] {
                let library = library()
                XCTAssertTrue(library.saveVerb(verb, senseIndex: senseIndex, targetLanguage: "es"), verb.base)
                guard let word = library.state.savedVerb(verb.base, senseIndex: senseIndex) else { return XCTFail(verb.base) }
                XCTAssertEqual(word.sense, senseIndex == 1 ? Sense.homonym : Sense.verb)
                XCTAssertFalse(word.translation.isEmpty, verb.base)
                XCTAssertFalse(word.contextTranslation(in: "es")?.isEmpty ?? true, verb.base)
                let marked = word.formRange.map { (word.context as NSString).substring(with: $0.nsRange).lowercased() }
                XCTAssertEqual(marked, verb.base, word.context)
                XCTAssertFalse(word.learned)
                XCTAssertGreaterThan(word.nextReview, Date(), "first reviewed tomorrow")
            }
        }
    }

    func testAnotherTranslationLanguageKeepsNoSpanish() throws {
        let library = library()
        library.saveVerb(try verb("take"), senseIndex: 0, targetLanguage: "pt")
        let word = try XCTUnwrap(library.state.savedVerb("take", senseIndex: 0))
        XCTAssertEqual(word.translation, "")
        XCTAssertNil(word.contextTranslation)
        XCTAssertEqual(library.wordsNeedingTranslation("pt").map(\.word), ["take"])
    }

    func testAVerbWithNoContextSentenceIsNotSaved() throws {
        let library = library()
        XCTAssertFalse(library.saveVerb(try verb("take"), senseIndex: 0, targetLanguage: "es", sentences: VerbSentences(verbs: [])))
        XCTAssertFalse(library.saveVerb(try verb("take"), senseIndex: 1, targetLanguage: "es"), "take has no twin")
        XCTAssertTrue(library.state.words.isEmpty)
    }

    func testTheTwoSensesOfLieAreSavedAndUndoneApart() throws {
        let library = library()
        let lie = try verb("lie")
        let start = library.state.words
        library.saveVerb(lie, senseIndex: 0, targetLanguage: "es")
        let one = library.state.words
        library.saveVerb(lie, senseIndex: 1, targetLanguage: "es")
        XCTAssertEqual(Set(library.state.words.map(\.id)), ["lie#verb", "lie#homonym"])
        library.undoChange(before: start, after: one)
        XCTAssertNil(library.state.savedVerb("lie", senseIndex: 0))
        XCTAssertNotNil(library.state.savedVerb("lie", senseIndex: 1))
    }

    /// "I take the bus" proves no sense: the card finds the verb saved from its page, and saving it again keeps one word.
    func testABaseReadWithoutASenseIsTheSavedVerb() throws {
        let library = library()
        library.saveVerb(try verb("take"), senseIndex: 0, targetLanguage: "es")
        XCTAssertEqual(library.state.saved("take", sense: nil)?.id, "take#verb")
        library.saveWord("take", learned: true, context: "I take the bus.")
        XCTAssertEqual(library.state.words.map(\.id), ["take#verb"])
        XCTAssertEqual(library.state.words.first?.learned, true)
    }

    func testABaseThatIsAlsoAnotherWordIsNotTakenForTheVerb() throws {
        let library = library()
        for base in ["lie", "wind"] {
            library.saveVerb(try verb(base), senseIndex: 0, targetLanguage: "es")
            XCTAssertNil(library.state.saved(base, sense: nil), base)
        }
        // A form saved with both readings is only itself.
        let meanings = [SavedMeaning(label: "", sense: Sense.verb, base: "take", text: "", language: nil)]
        library.saveVerb(try verb("take"), senseIndex: 0, targetLanguage: "es")
        library.saveWord("take", learned: false, meanings: meanings)
        XCTAssertNotNil(library.state.word("take", sense: nil))
        XCTAssertNotNil(library.state.word("take", sense: Sense.verb))
    }

    func testTheLabelSaysWhichSenseWillBeSaved() throws {
        let lie = try verb("lie")
        XCTAssertNil(table.saveLabel(try verb("take"), senseIndex: 0, spanish: true))
        XCTAssertEqual(table.saveLabel(lie, senseIndex: 0, spanish: true), "to lie (estar acostado, tumbarse)")
        XCTAssertEqual(table.saveLabel(lie, senseIndex: 1, spanish: true), "to lie (mentir)")
        XCTAssertEqual(table.saveLabel(lie, senseIndex: 0, spanish: false), "to lie (recline)")
        XCTAssertEqual(table.saveLabel(lie, senseIndex: 1, spanish: false), "to lie (say what isn't true)")
        XCTAssertTrue(table.saveLabel(try verb("wind"), senseIndex: 0, spanish: false)?.hasPrefix("to wind") ?? false)
    }

    func testTheCardLinksOnlyFromAnIrregularFormUsedAsAVerb() {
        XCTAssertEqual(table.irregularForm("Took", base: "take", kind: .verb)?.verb.base, "take")
        XCTAssertEqual(table.irregularForm("lied", base: "lie", kind: .homonym)?.isTwin, true)
        XCTAssertNil(table.irregularForm("takes", base: "take", kind: .verb))
        XCTAssertNil(table.irregularForm("taking", base: "take", kind: .verb))
        XCTAssertNil(table.irregularForm("take", base: "take", kind: .verb))
        XCTAssertNil(table.irregularForm("left", base: "left", kind: .noun))
        XCTAssertNil(table.irregularForm("walked", base: "walk", kind: .verb))
    }

    func testTheCardLineMarksTheTappedForm() throws {
        func line(_ base: String, twin: Bool = false, _ tapped: String) throws -> String {
            IrregularVerbLine.pieces(try verb(base), isTwin: twin, tapped: tapped).map { $0.isTapped ? "[\($0.text)]" : $0.text }.joined()
        }
        XCTAssertEqual(try line("take", "Took"), "take · [took] · taken")
        XCTAssertEqual(try line("buy", "bought"), "buy · [bought] · [bought]")
        XCTAssertEqual(try line("learn", "learnt"), "learn · learned / [learnt] · learned / [learnt]")
        XCTAssertEqual(try line("lie", twin: true, "lied"), "lie · [lied] · [lied]")
    }
}
