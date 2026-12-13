/// What release 0.5.0 held back for 0.5.1 (SPEC, Grammar tab): the code stays, the screens do not show it, and nothing stands
/// in its place. Review for rules ships first in 0.5.1; the verb sentences, the word card's link to a verb page and
/// "In your books" follow.
/// It lives in the core so that the core's tests read the same switches as the app's screens: the irregular-verb
/// sentences must be complete as soon as `showsVerbSentences` is on (VerbSentencesFileTests).
///
/// SECURITY NOTE: each switch is turned on only with its own security review: `showsReviewState` with the review of what
/// Review stores (PR "Add rule Review (S25)"), `showsVerbSentences` with the review of what the verb sentences read. The
/// sentences are never shown before Review (their Save word and Review items depend on it).
public enum GrammarRelease {
    /// The verb page's "In sentences" and its Save word (S24).
    public static let showsVerbSentences = false
    /// "In Review" (a rule's state, its row label and its line on the rule page), "Add to Review" and the "Review rules"
    /// session (SPEC S20, S22, S25). While off, a rule that the data says is In Review is shown as Practiced.
    public static let showsReviewState = true

    /// The state a screen shows for a rule.
    public static func visible(_ state: RuleState) -> RuleState {
        state.shown(reviewReleased: showsReviewState)
    }
}
