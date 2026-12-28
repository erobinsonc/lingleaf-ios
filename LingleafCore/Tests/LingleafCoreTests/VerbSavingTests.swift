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

    private func save(_ word: String, in sentence: String, translation: String, learned: Bool = false, to library: Library) {
        library.saveWord(
            word, learned: learned, translation: translation, translationLanguage: "es", context: sentence, source: "A book",
            form: word, formRange: range(of: word, in: sentence)
        )
    }

    private func range(of word: String, in sentence: String) -> WordRange? {
        TextTools.wordRanges(sentence).first { TextTools.normalize((sentence as NSString).substring(with: $0.nsRange)) == word }
    }

    func testASentenceLetsABaseBeTheVerbOrNot() throws {
        let verbs = [("take", "I take the bus."), ("take", "Take the bus."), ("run", "They want to run."), ("take", "I don’t take it."),
                     ("drink", "Please drink it."),
                     ("break", "Glasses break easily."), ("take", "The seat that I take is here.")]
        let others = [("break", "She needs a break from work."), ("drink", "He took a long drink."), 
                      ("run", "After his run he slept."),
                      ("cut", "The cut was deep."), ("drive", "It was a short drive."), ("fall", "They met in fall."),
                      ("break", "On break now.")]
        for (cases, expected) in [(verbs, true), (others, false)] {
            for (word, sentence) in cases {
                let range = try XCTUnwrap(range(of: word, in: sentence))
                XCTAssertEqual(table.mayBeVerb(in: sentence, at: range), expected, sentence)
            }
        }
        XCTAssertFalse(table.mayBeVerb(in: "Take it.", at: WordRange(1, 3)), "not a word of the text")
    }

    /// "I take the bus" proves no sense: it is the verb saved from its page, and saving it again keeps its meaning.
    func testABaseReadWithoutASenseIsTheSavedVerb() throws {
        let library = library()
        library.saveVerb(try verb("take"), senseIndex: 0, targetLanguage: "es")
        let before = try XCTUnwrap(library.state.savedVerb("take", senseIndex: 0))
        XCTAssertEqual(library.state.saved("take", sense: nil, mayBeVerb: true)?.id, "take#verb")
        save("take", in: "I take the bus.", translation: "otra cosa", learned: true, to: library)
        XCTAssertEqual(library.state.words.map(\.id), ["take#verb"])
        let known = try XCTUnwrap(library.state.words.first)
        XCTAssertTrue(known.learned)
        XCTAssertEqual([known.translation, known.context, known.source], [before.translation, before.context, before.source])
        save("take", in: "I take the bus.", translation: "otra cosa", to: library)
        XCTAssertEqual(library.state.words.first?.learned, false)
        XCTAssertEqual(library.state.words.first?.box, 0)
    }

    /// "a break" is not the saved verb "break": its own entry, its own meaning, and the verb doesn't mark it.
    func testANounSpelledLikeTheVerbIsItsOwnWord() throws {
        for verbFirst in [true, false] {
            let library = library()
            let sentence = "She needs a break from work."
            if verbFirst { library.saveVerb(try verb("break"), senseIndex: 0, targetLanguage: "es") }
            XCTAssertNil(library.state.saved("break", sense: nil))
            save("break", in: sentence, translation: "descanso", to: library)
            if !verbFirst {
                XCTAssertNil(library.state.savedVerb("break", senseIndex: 0), "the page doesn't say the verb is saved")
                library.saveVerb(try verb("break"), senseIndex: 0, targetLanguage: "es")
            }
            XCTAssertEqual(Set(library.state.words.map(\.id)), ["break", "break#verb"])
            XCTAssertEqual(library.state.word("break", sense: nil)?.translation, "descanso")
            let saved = try XCTUnwrap(library.state.savedVerb("break", senseIndex: 0))
            XCTAssertNotEqual(saved.translation, "descanso")
            XCTAssertEqual(library.state.displayName(saved), "to break")
            XCTAssertEqual(TextTools.occurrences(of: saved, in: sentence), [])
            XCTAssertEqual(TextTools.occurrences(of: saved, in: "Glasses break easily.").count, 1)
        }
    }

    func testABaseThatIsAlsoAnotherWordIsNotTakenForTheVerb() throws {
        let library = library()
        for base in ["lie", "wind"] {
            library.saveVerb(try verb(base), senseIndex: 0, targetLanguage: "es")
            XCTAssertNil(library.state.saved(base, sense: nil, mayBeVerb: true), base)
        }
        // A form saved with both readings is only itself.
        let meanings = [SavedMeaning(label: "", sense: Sense.verb, base: "take", text: "", language: nil)]
        library.saveVerb(try verb("take"), senseIndex: 0, targetLanguage: "es")
        library.saveWord("take", learned: false, meanings: meanings)
        XCTAssertNotNil(library.state.word("take", sense: nil))
        XCTAssertNotNil(library.state.word("take", sense: Sense.verb))
    }

    /// Opened from the card of "took", the page saves the learner's own sentence, for that sense only.
    func testTheSentenceOfTheBookIsKeptForItsSense() throws {
        let library = library()
        let sentence = "The boy lied to his friend."
        let origin = VerbOrigin(sentence: sentence, translation: "El niño le mintió a su amigo.", form: "lied",
                                range: try XCTUnwrap(range(of: "lied", in: sentence)), source: "A book", senseIndex: 1)
        let lie = try verb("lie")
        library.saveVerb(lie, senseIndex: 0, targetLanguage: "es", origin: origin)
        library.saveVerb(lie, senseIndex: 1, targetLanguage: "es", origin: origin)
        let twin = try XCTUnwrap(library.state.savedVerb("lie", senseIndex: 1))
        XCTAssertEqual([twin.context, twin.form, twin.source], [sentence, "lied", "A book"])
        XCTAssertEqual(twin.contextTranslation(in: "es"), "El niño le mintió a su amigo.")
        let own = try XCTUnwrap(library.state.savedVerb("lie", senseIndex: 0))
        XCTAssertNotEqual(own.context, sentence)
        XCTAssertEqual(own.source, "")
    }

    /// A form saved unsure from a book, then saved from the page: our sentence is not that book's.
    func testAnotherSentenceDropsTheOldBook() throws {
        let library = library()
        library.saveWord("take", learned: false, translation: "x", context: "Take it.", source: "A book")
        library.saveVerb(try verb("take"), senseIndex: 0, targetLanguage: "es")
        XCTAssertEqual(library.state.savedVerb("take", senseIndex: 0)?.source, "")
    }

    /// Undo stays only while nothing happened to the word: a review, "I know it" or another save ends it.
    func testUndoEndsWhenTheWordHasProgress() throws {
        let library = library()
        library.saveVerb(try verb("take"), senseIndex: 0, targetLanguage: nil)
        let saved = try XCTUnwrap(library.state.savedVerb("take", senseIndex: 0))
        library.setTranslation("take", "tomar", language: "es", sense: Sense.verb)
        let translated = try XCTUnwrap(library.state.savedVerb("take", senseIndex: 0))
        XCTAssertTrue(translated.hasSameProgress(as: saved), "a translation is no progress")
        library.answerReview("take", sense: Sense.verb, correct: true)
        XCTAssertFalse(try XCTUnwrap(library.state.savedVerb("take", senseIndex: 0)).hasSameProgress(as: saved))
    }

    /// "I know it", then Save word on the page: the learner's sentence stays, its reviews start over.
    func testAKnownVerbIsSavedForReviewWithItsSentence() throws {
        let library = library()
        let sentence = "The boy took his bag."
        library.saveWord("take", learned: true, translation: "tomar", translationLanguage: "es", context: sentence, source: "A book",
                         sense: Sense.verb, form: "took", formRange: range(of: "took", in: sentence))
        library.saveVerb(try verb("take"), senseIndex: 0, targetLanguage: "es")
        let saved = try XCTUnwrap(library.state.savedVerb("take", senseIndex: 0))
        XCTAssertFalse(saved.learned)
        XCTAssertEqual([saved.context, saved.source], [sentence, "A book"])
    }

    /// A huge language in an edited settings or words file is dropped, not copied to every word.
    func testALanguageCodeIsBounded() {
        for code in ["es", "zh-Hans", "pt_BR"] { XCTAssertEqual(TranslationLanguages.bounded(code), code) }
        for code in ["", "e", "es es", "é1", "es-" + String(repeating: "a", count: 60)] {
            XCTAssertNil(TranslationLanguages.bounded(code), code)
        }
        var settings = Settings()
        settings.targetLanguage = "es-" + String(repeating: "a", count: 5_000_000)
        XCTAssertNil(settings.bounded().targetLanguage)
    }

    func testTheSavedSentenceIsSaidWithTheVerbsSound() throws {
        let library = library()
        for base in ["tear", "take"] { library.saveVerb(try verb(base), senseIndex: 0, targetLanguage: "es") }
        let tear = try XCTUnwrap(library.state.savedVerb("tear", senseIndex: 0))
        XCTAssertTrue(table.spokenContext(tear).contains("tare"), table.spokenContext(tear))
        let take = try XCTUnwrap(library.state.savedVerb("take", senseIndex: 0))
        XCTAssertEqual(table.spokenContext(take), take.context)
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
