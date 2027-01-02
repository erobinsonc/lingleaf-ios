import SwiftUI
import LingleafCore

/// The Grammar tab (SPEC S20): "Recent", the categories with their rules (layout A) or with their counts (layout B),
/// and a search over the rules. Rules, examples and practice are bundled: nothing here uses the network.
struct GrammarView: View {
    @Environment(AppModel.self) private var model
    @Environment(GrammarModel.self) private var grammar
    @State private var query = ""
    @State private var isReviewing = false
    @State private var translator = GrammarTranslations()

    var body: some View {
        let rules = grammar.grammar
        NavigationStack {
            List {
                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    browse(rules)
                } else {
                    results(rules)
                }
            }
            .grammarBottomClearance()
            .grammarTranslations(translator, texts: IrregularVerbs.shared.verbs.map { "to " + $0.base }, model: model)
            .navigationTitle("Grammar")
            .searchable(text: $query, prompt: Text("Search rules and verbs"))
            .navigationDestination(for: GrammarRoute.self) { route in
                switch route {
                case .rule(let id):
                    if let rule = rules.rule(id: id) { GrammarRuleView(rule: rule) }
                case .category(let id):
                    GrammarCategoryView(categoryID: id)
                case .verbs:
                    IrregularVerbsView()
                case .verb(let base):
                    if let verb = IrregularVerbs.shared.verb(base: base) { VerbPageView(verb: verb) }
                }
            }
            .navigationDestination(isPresented: $isReviewing) { GrammarReviewSessionView(origin: .grammar) }
        }
    }

    // MARK: Browsing

    @ViewBuilder
    private func browse(_ rules: GrammarRules) -> some View {
        if grammar.isLocked { LockedDataSection() }
        // Only when a rule exercise is due (S25): no card otherwise, nothing at all with no rule in Review.
        let due = GrammarRelease.showsReviewState ? dueRuleExercises(grammar, spanish: model.spanishEligible) : 0
        if due > 0 {
            Section { ReviewRulesCard(count: due) { isReviewing = true } }
        }
        // The first row: every irregular verb.
        Section {
            NavigationLink(value: GrammarRoute.verbs) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Irregular verbs").font(.headline)
                    Text(verbatim: "take · took · taken").font(.subheadline).foregroundStyle(Brand.secondaryText)
                }
            }
            .accessibilityIdentifier("grammar-irregular-verbs")
        }
        let recent = GrammarRecent.shown(progress: grammar.progress, in: rules, spanishFirst: model.spanishEligible)
        if !recent.isEmpty {
            Section {
                ForEach(recent, id: \.id) { GrammarRuleRow(rule: $0) }
            } header: {
                SectionHeader("Recent").accessibilityAddTraits(.isHeader)
            }
        }
        switch GrammarListLayout.layout(ruleCount: rules.rules.count) {
        case .a:
            ForEach(GrammarListLayout.sections(in: rules, spanishFirst: model.spanishEligible), id: \.category.id) { section in
                Section {
                    ForEach(section.rules, id: \.id) { GrammarRuleRow(rule: $0) }
                } header: {
                    Text(verbatim: section.category.title.text(for: model.chromeLanguage))
                        .foregroundStyle(Brand.secondaryText)
                        .accessibilityAddTraits(.isHeader)
                }
            }
        case .b:
            Section {
                ForEach(GrammarListLayout.sections(in: rules, spanishFirst: model.spanishEligible), id: \.category.id) { section in
                    GrammarCategoryRow(section: section)
                }
            }
        }
    }

    // MARK: Search

    /// The matching rules under a header that is always there; no match says what to try.
    @ViewBuilder
    private func results(_ rules: GrammarRules) -> some View {
        let found = GrammarSearch.search(query, in: rules.rules)
        let verbs = IrregularVerbSearch.search(query, in: IrregularVerbs.shared)
        Section {
            // Nothing in either: one message that names both kinds of example.
            if found.isEmpty && verbs.isEmpty {
                Text("Nothing matches. Try a shorter word, like in, on or at, or a verb, like go or ir.")
                    .foregroundStyle(Brand.secondaryText)
            } else if found.isEmpty {
                Text("No rules match. Try a shorter word, like in, on or at.").foregroundStyle(Brand.secondaryText)
            }
            ForEach(found, id: \.id) { GrammarRuleRow(rule: $0) }
        } header: {
            SectionHeader("Rules").accessibilityAddTraits(.isHeader)
        }
        if !verbs.isEmpty { IrregularVerbResults(verbs: verbs, translator: translator) }
    }
}

/// A category in layout B (SPEC S20): its title, and under it how many rules it has and, once one is Practiced, how many. Always
/// stacked, like the "Irregular verbs" row: a Spanish title ("Palabras y partes de palabras") and its count do not fit one line.
/// A screen reader says one element: "Words and word parts, 7 rules, 2 practiced".
struct GrammarCategoryRow: View {
    @Environment(AppModel.self) private var model
    @Environment(GrammarModel.self) private var grammar
    let section: GrammarListLayout.Section

    var body: some View {
        let title = section.category.title.text(for: model.chromeLanguage)
        let practiced = GrammarListLayout.practicedCount(in: section.rules, progress: grammar.progress)
        let spoken = GrammarLabels.categoryCount(rules: section.rules.count, practiced: practiced, separator: ", ")
        NavigationLink(value: GrammarRoute.category(section.category.id)) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: title).font(.headline)
                Text(verbatim: GrammarLabels.categoryCount(rules: section.rules.count, practiced: practiced))
                    .font(.subheadline).foregroundStyle(Brand.secondaryText)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: title))
            .accessibilityValue(Text(verbatim: spoken))
        }
    }
}

/// A category opened from layout B: its rules as in layout A.
struct GrammarCategoryView: View {
    @Environment(AppModel.self) private var model
    @Environment(GrammarModel.self) private var grammar
    let categoryID: String

    var body: some View {
        let rules = GrammarListLayout.sorted(grammar.grammar.rules(in: categoryID))
        let title = grammar.grammar.categories.first { $0.id == categoryID }?.title.text(for: model.chromeLanguage) ?? ""
        List {
            ForEach(rules, id: \.id) { GrammarRuleRow(rule: $0) }
        }
        .grammarBottomClearance()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// One rule in a list: its short title, its level and, at the end of the row, "Practiced" or "In Review"; a rule that is
/// neither (New) shows nothing there and a screen reader says "New" as the row's value (SPEC S20).
struct GrammarRuleRow: View {
    @Environment(AppModel.self) private var model
    @Environment(GrammarModel.self) private var grammar
    @Environment(\.dynamicTypeSize) private var typeSize
    let rule: GrammarRule

    var body: some View {
        let title = rule.title.text(for: model.chromeLanguage)
        let state = GrammarRelease.visible(grammar.progress.state(of: rule.id))
        let layout = typeSize >= .xxLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        NavigationLink(value: GrammarRoute.rule(rule.id)) {
            layout {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: title).font(.headline)
                    Text(verbatim: GrammarLabels.level(rule.level)).font(.subheadline).foregroundStyle(Brand.secondaryText)
                }
                if state != .new {
                    if typeSize < .xxLarge { Spacer(minLength: 8) }
                    stateLabel(state)
                }
            }
            // The separator starts at the title, not at the text of the state's label.
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: "\(title), \(GrammarLabels.levelSpoken(rule.level))"))
            .accessibilityValue(Text(verbatim: GrammarLabels.state(state)))
        }
    }

    /// The state says so in words at the row's end (a check beside "Practiced": never the symbol alone).
    @ViewBuilder
    private func stateLabel(_ state: RuleState) -> some View {
        switch state {
        case .practised:
            // The check in green, the word in the secondary colour: the word carries the meaning, not the colour.
            Label { Text("Practiced").foregroundStyle(Brand.secondaryText) } icon: {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Color("GrammarRight"))
            }
            .font(.subheadline)
        case .inReview:
            Label { Text("In Review") } icon: { Image(systemName: "arrow.triangle.2.circlepath") }
                .font(.subheadline).foregroundStyle(Brand.secondaryText)
        case .new:
            EmptyView()
        }
    }
}
