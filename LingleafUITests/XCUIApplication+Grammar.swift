import XCTest

/// Layout B (SPEC S20): with 13 rules or more the Grammar list shows one row per category, so a rule is reached through its
/// category page. A rule the list shows itself (in "Recent" or in the search results) is opened directly.
extension XCUIApplication {
    /// The category (English and Spanish title) of each rule the UI tests open.
    private static let categoryOfRule: [String: [String]] = [
        "His, her, its": ["Sentence building", "Armar oraciones"],
        "Irregular past": ["Verbs and tenses", "Verbos y tiempos"],
        "Questions and negatives": ["Verbs and tenses", "Verbos y tiempos"],
        "The -s in the present": ["Verbs and tenses", "Verbos y tiempos"],
        "In, on, at: time": ["Prepositions", "Preposiciones"],
        "In, on, at": ["Prepositions", "Preposiciones"]
    ]

    /// The row of the rule whose title starts with `title`, scrolled into reach: found where it is on screen, or else
    /// through its category page (from the list, or from the page of another category).
    func grammarRuleRow(_ title: String) -> XCUIElement {
        let row = buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        if !row.waitForExistence(timeout: 3) {
            if let names = Self.categoryOfRule[title] {
                openGrammarCategory(names)
            } else {
                XCTFail("\"\(title)\" is not on screen and has no category in `categoryOfRule`: add it there")
            }
        }
        _ = row.waitForExistence(timeout: 5)
        for _ in 0..<8 where !row.exists || !row.isHittable { swipeUp() }
        return row
    }

    /// A category's row on the Grammar list, by its title in English or Spanish.
    func grammarCategoryRow(_ names: [String]) -> XCUIElement {
        buttons.matching(NSPredicate(format: "label == %@ OR label == %@", names[0], names[1])).firstMatch
    }

    /// Opens a category page from the list or from another category's page (nothing to do when it is the one on screen).
    func openGrammarCategory(_ names: [String]) {
        if navigationBars.matching(NSPredicate(format: "identifier IN %@", names)).firstMatch.exists { return }
        let list = navigationBars.matching(NSPredicate(format: "identifier IN %@", ["Grammar", "Gramática"])).firstMatch
        if !list.exists { navigationBars.buttons.element(boundBy: 0).tap() }
        let category = grammarCategoryRow(names)
        _ = category.waitForExistence(timeout: 5)
        for _ in 0..<8 where !category.exists || !category.isHittable { swipeUp() }
        category.tap()
    }
}
