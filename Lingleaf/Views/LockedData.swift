import SwiftUI
import LingleafCore

/// What the learner sees while some saved files are there and can't be read (SPEC, "Saved files that can't be read"): an
/// alert when the app opens, and a row on each tab whose data is missing.
extension View {
    func lockedDataAlert(_ model: AppModel, _ grammar: GrammarModel) -> some View {
        alert("Some of your data can't be opened", isPresented: Bindable(model).showsLockedAlert) {
            Button("Try again") { model.readLockedFiles(grammar, asked: true) }.keyboardShortcut(.defaultAction)
            Button("Continue") {}
        } message: {
            // swiftlint:disable:next line_length
            Text("Nothing was deleted. Try again, or restart your device. If you continue, some of what you do now won't be saved.")
        }
    }
}

/// The first section of a tab whose data can't be read: without it an empty list says that the learner has nothing.
struct LockedDataSection: View {
    @Environment(AppModel.self) private var model
    @Environment(GrammarModel.self) private var grammar

    var body: some View {
        Section {
            Text("Some of your data can't be opened. What you do now may not be saved.")
            Button("Try again") { model.readLockedFiles(grammar, asked: true) }
                .accessibilityIdentifier("locked-data-try-again")
        }
    }
}
