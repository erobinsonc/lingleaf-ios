import SwiftUI
import LingleafCore

/// What the learner sees while some saved files are there and can't be read (SPEC, "Saved files that can't be read"): an
/// alert when the app opens, and a row on each tab whose data is missing.
extension View {
    func lockedDataAlert(_ model: AppModel, _ grammar: GrammarModel) -> some View {
        alert("Some of your data can't be opened", isPresented: Bindable(model).showsLockedAlert) {
            // No `.defaultAction`: iOS 26 fills that button with the tint and writes on it in white, 1.7:1 on the dark mode's mint.
            Button("Try again") { model.readLockedFiles(grammar, asked: true) }
            Button("Continue", role: .cancel) {}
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

/// The reader without a text: the book has none, or it can't be read now, or it is lost, and then what to do about it.
struct NoTextView: View {
    @Environment(AppModel.self) private var model
    let reason: Library.NoText
    let book: Book?

    var body: some View {
        switch reason {
        case .empty: ContentUnavailableView("This book is empty.", systemImage: "doc.text")
        case .locked: unavailable("This book can't be opened right now.", Text("Try again later."))
        case .lost: unavailable("The text is missing or damaged.", wayOut)
        }
    }

    private var wayOut: Text? {
        guard let book else { return nil }
        if model.state.isOwnStory(book) { return Text("Remove this story and put it back from “Removed stories”.") }
        // One downloaded by an earlier version can't be had again.
        return book.gutenbergID == nil ? Text("Delete the book and import it again.")
            : Text("You can't download this book again in Lingleaf. You can delete it from your library.")
    }

    private func unavailable(_ title: LocalizedStringKey, _ text: Text?) -> some View {
        ContentUnavailableView {
            Label(title, systemImage: "doc.text")
        } description: {
            // The system's grey description measured 3.3:1 in Words.
            text?.foregroundStyle(Brand.secondaryText)
        }
    }
}
