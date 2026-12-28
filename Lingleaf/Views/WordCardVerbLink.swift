import SwiftUI
import LingleafCore

/// The word card's line of an irregular verb's forms (SPEC S24), which opens the verb's page over the card.
extension WordCardView {
    /// An irregular form used as a verb ("took"), by its sentence or by the reading the learner chose (S24).
    var verbLink: (verb: IrregularVerb, isTwin: Bool)? {
        guard GrammarRelease.showsVerbSentences, story == nil, selection.function == nil else { return nil }
        if let chosen { return IrregularVerbs.shared.irregularForm(selection.word, base: chosen.base, kind: chosen.kind) }
        return meaningReading.flatMap { IrregularVerbs.shared.irregularForm(selection.word, base: $0.base, kind: $0.kind) }
    }

    /// "In the text: took", the word marked as English.
    private var inTheText: AttributedString {
        var line = AttributedString(String(localized: "In the text: \(selection.word)"))
        if let range = line.range(of: selection.word, options: .backwards) { line[range].languageIdentifier = "en" }
        return line
    }

    /// The learner's own sentence, which Save word on the verb page keeps for the sense read in it.
    var verbOrigin: VerbOrigin? {
        guard let link = verbLink, let range = selection.rangeInSentence else { return nil }
        return VerbOrigin(
            sentence: selection.sentence, translation: translatedInto == model.targetLanguage ? sentenceTranslation : nil,
            form: selection.word, range: range, source: source, senseIndex: link.isTwin ? 1 : 0
        )
    }

    /// "take · **took** · taken ›": opens the verb's page over the card.
    func verbLinkButton(_ link: (verb: IrregularVerb, isTwin: Bool)) -> some View {
        let pieces = IrregularVerbLine.pieces(link.verb, isTwin: link.isTwin, tapped: selection.word)
        var line = AttributedString()
        for piece in pieces {
            var part = LangText.attributed(piece.text, language: "en")
            part.foregroundColor = piece.isTapped ? Color.primary : Brand.secondaryText
            if piece.isTapped { part.inlinePresentationIntent = .stronglyEmphasized }
            line += part
        }
        let spoken = pieces.map(\.text).joined()
            .replacingOccurrences(of: " · ", with: ", ").replacingOccurrences(of: " / ", with: ", ")
        return Button { verbPage = link.verb } label: {
            HStack(spacing: 6) {
                Text(line).multilineTextAlignment(.center)
                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold))
            }
            .font(.callout)
            .frame(minHeight: Self.minTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(LangText.attributed(spoken, language: "en")))
        // The bold form, for a learner who doesn't see it.
        .accessibilityValue(Text(inTheText))
        .accessibilityHint(Text("Opens the verb’s page"))
        .accessibilityIdentifier("card-verb-link")
    }
}
