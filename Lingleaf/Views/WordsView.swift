import SwiftUI
import LingleafCore

struct WordsView: View {
    @Environment(AppModel.self) private var model
    @Environment(GrammarModel.self) private var grammar
    @State private var showLearned = false
    @State private var isReviewing = false
    /// "“beach” deleted" with Undo, after deleting a word.
    @State private var undo: UndoMessage?

    var body: some View {
        let due = model.library.dueWords().count
        let words = model.state.words.filter { $0.learned == showLearned }
        // The words the open corrections card changed, read once for the whole list.
        let fixedIDs = model.library.correctedWordIDs()
        NavigationStack {
            List {
                if model.state.wordsAreLocked { LockedDataSection() }
                Section {
                    // A disabled link would be dimmed below readable contrast, so with
                    // nothing due the row is plain text instead.
                    if due > 0 {
                        // The one thing to do on this tab when words are due: the app's prominent button, full width.
                        // A button, not a link: in a list a NavigationLink keeps the style's text colour and loses its fill,
                        // which left white text on the page.
                        Button { isReviewing = true } label: {
                            Text("Review \(due) words").frame(maxWidth: .infinity)
                        }
                        .brandProminent()
                        .controlSize(.large)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                        .accessibilityIdentifier("words-review")
                    } else if !model.state.wordsAreLocked {
                        reviewSummary(due: due)
                    }
                    // Rule exercises have their own session (S25): one secondary row, only when one is due.
                    let rulesDue = GrammarRelease.showsReviewState ? dueRuleExercises(grammar, spanish: model.spanishEligible) : 0
                    if rulesDue > 0 {
                        NavigationLink {
                            GrammarReviewSessionView(origin: .words)
                        } label: {
                            Label {
                                Text("Review rules · \(GrammarReviewLabels.short(rulesDue))")
                            } icon: {
                                Image(systemName: "lightbulb").foregroundStyle(Brand.ink)
                            }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text("Review rules"))
                        .accessibilityValue(GrammarReviewLabels.due(rulesDue))
                        .accessibilityAddTraits(.isButton)
                        .accessibilityIdentifier("words-review-rules")
                    }
                }

                if !model.state.corrections.isEmpty, !model.state.wordsAreLocked {
                    Section {
                        CorrectionsCard(corrections: model.state.corrections) {
                            let kept = model.library.undoCorrections()
                            let text = kept == 0 ? String(localized: "Words put back as before")
                                : String(localized: "Put back, except \(kept) you've changed since")
                            undo = UndoMessage(text: text, seconds: 5, undo: nil)
                        } onClose: {
                            model.library.closeCorrections()
                        }
                    }
                }

                Picker("Filter", selection: $showLearned) {
                    Text("Learning").tag(false)
                    Text("Known").tag(true)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)

                if words.isEmpty, !model.state.wordsAreLocked {
                    Group {
                        if showLearned {
                            ContentUnavailableView {
                                Label("No known words yet", systemImage: "checkmark.circle")
                            } description: {
                                // The system's grey description measured 3.3:1 here; the brand's secondary text is 7:1.
                                Text("Tap “I know it” on a word to see it here.").foregroundStyle(Brand.secondaryText)
                            }
                        } else {
                            ContentUnavailableView {
                                // With every word known, Learning is empty but the learner has words.
                                if model.state.words.isEmpty {
                                    Label("No words yet", systemImage: "text.book.closed")
                                } else {
                                    Label("No words to learn", systemImage: "text.book.closed")
                                }
                            } description: {
                                Text("While reading, tap a word and choose “Save word”.").foregroundStyle(Brand.secondaryText)
                            } actions: {
                                Button("Open a story") { model.selectedTab = .library }
                                    .accessibilityIdentifier("words-open-a-story")
                            }
                        }
                    }
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }
                ForEach(words) { word in
                    WordRow(word: word, isFixed: fixedIDs.contains(word.id)) { delete(word) }
                }
            }
            .navigationTitle("Words")
            .navigationDestination(isPresented: $isReviewing) { ReviewView() }
            .undoMessage($undo)
        }
        // Words saved offline, or in another language, get their translation on the device.
        .onAppear { model.translateMissing() }
    }

    /// Deletes at once (no confirmation) and offers Undo for 5 s, which puts the word back as it was.
    private func delete(_ word: VocabWord) {
        let library = model.library
        // Named as Words shows it ("the wind"), before it goes.
        let name = model.state.displayName(word)
        library.deleteWord(word.word, sense: word.sense)
        undo = UndoMessage(text: String(localized: "“\(name)” deleted"), seconds: 5) {
            library.restoreWord(word.word, previous: word, sense: word.sense)
        }
    }

    private func reviewSummary(due: Int) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "rectangle.stack").foregroundStyle(Brand.ink).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Review now").font(.body)
                Group {
                    if due > 0 {
                        Text("\(due) words to review")
                    } else if model.state.words.isEmpty {
                        Text("Save words while you read.")
                    } else {
                        Text("Nothing to review. Come back tomorrow!")
                    }
                }
                .font(.subheadline)
                .foregroundStyle(Brand.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct WordRow: View {
    let word: VocabWord
    /// The open corrections card changed this word (SPEC S18).
    let isFixed: Bool
    let onDelete: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // At accessibility sizes the name, the tag and the IPA each get a line.
        let heading = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        return HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                heading {
                    Text(verbatim: model.state.displayName(word)).font(.headline)
                    // While the corrections card is open, the words it fixed say so (SPEC S18).
                    if isFixed {
                        Text("Fixed")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.black)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Brand.marker, in: Capsule())
                    }
                    if !word.phonetic.isEmpty, word.kind == nil {
                        Text(word.phonetic).font(.caption).foregroundStyle(Brand.secondaryText)
                    }
                }
                // "do · Helper verb"; a contraction has no label: its base ("it is") says what it is.
                let detail = [word.base, word.kind.flatMap(\.label)].compactMap { $0 }.filter { !$0.isEmpty }
                if word.kind != nil, !detail.isEmpty {
                    Text(verbatim: detail.joined(separator: " · "))
                        .font(.caption).foregroundStyle(Brand.secondaryText)
                }
                if !word.translation.isEmpty {
                    // A word saved unsure: its readings' meanings, isolated like the card's rows.
                    Text(ReadingChoicesView.meaningText(
                        word.translation, language: word.translationLanguage, isolated: word.isUnsure || word.sense != nil
                    ))
                }
                // A verb group saved without one is the sentence itself: not twice.
                if !word.context.isEmpty, TextTools.normalize(word.context) != word.word {
                    // A group saved from a story's sense is marked whole in its sentence.
                    Group {
                        if word.groupRange == nil {
                            Text(word.context)
                        } else {
                            Text(ReviewView.marked(word.context, word: word))
                        }
                    }
                    .font(.caption).italic().foregroundStyle(Brand.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            // One VoiceOver element per word ("beach, /biːtʃ/, playa, …") instead of
            // several small text fragments; Listen stays a separate button.
            .accessibilityElement(children: .combine)
            Spacer()
            Button {
                let spoken = word.kind == nil ? IrregularVerbs.shared.spokenSaved(word) : word.word
                model.speaker.speak(spoken, rate: model.state.settings.speechRate)
            } label: {
                Label { Text("Listen to \(model.state.displayName(word))") } icon: { Image(systemName: "speaker.wave.2") }
                    .labelStyle(.iconOnly)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
        }
        .swipeActions(edge: .leading) {
            Button {
                model.library.setLearned(word.word, !word.learned, sense: word.sense)
            } label: {
                stateActionTitle
            }
            .tint(word.learned ? .orange : Brand.learned)
        }
        .swipeActions(edge: .trailing) {
            Button("Delete word", role: .destructive, action: onDelete)
        }
        .accessibilityAction(named: stateActionTitle) {
            model.library.setLearned(word.word, !word.learned, sense: word.sense)
        }
        .accessibilityAction(named: Text("Delete word"), onDelete)
    }

    /// Known words go back to review; the others are marked as known.
    private var stateActionTitle: Text {
        if word.learned {
            return Text("Review again")
        }
        return Text("Mark as known")
    }
}

/// Words corrected to match their sentences after updating (SPEC S18), until closed:
/// "Fixed to match its sentence: “leave” → “left”." with Undo (puts all back) and Close.
private struct CorrectionsCard: View {
    let corrections: [Correction]
    let onUndo: () -> Void
    let onClose: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 6) {
                if corrections.count == 1, let only = corrections.first {
                    Text("Fixed to match its sentence: “\(only.from)” → “\(only.to)”.")
                        .accessibilityLabel(Text("Fixed to match its sentence: “\(only.from)” is now “\(only.to)”."))
                } else {
                    Text("Fixed to match their sentences:")
                    ForEach(Array(corrections.prefix(3).enumerated()), id: \.offset) { _, correction in
                        Text(verbatim: "“\(correction.from)” → “\(correction.to)”")
                            .accessibilityLabel(Text("“\(correction.from)” is now “\(correction.to)”"))
                    }
                    if corrections.count > 3 {
                        Text("and \(corrections.count - 3) more")
                    }
                }
                Button("Undo", action: onUndo)
                    .font(.body.weight(.semibold))
                    .frame(minHeight: 44)
                    .buttonStyle(.borderless)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button(action: onClose) {
                Label("Close", systemImage: "xmark")
                    .labelStyle(.iconOnly)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .tint(Brand.secondaryText)
        }
    }
}
