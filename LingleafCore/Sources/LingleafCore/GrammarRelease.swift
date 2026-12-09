/// What release 0.5.0 holds back for 0.5.1 (SPEC, Grammar tab): the code stays, the screens do not show it, and nothing stands
/// in its place. Review for rules, the word card's link to a verb page and "In your books" are not built in this change.
/// It lives in the core so that the core's tests read the same switches as the app's screens: the irregular-verb
/// sentences must be complete as soon as `showsVerbSentences` is on (VerbSentencesFileTests).
///
/// SECURITY NOTE: `showsReviewState` and `showsVerbSentences` are switched on together in 0.5.1, with a new security review
/// (what Review stores and what the verb sentences read); neither is to be turned on alone or without that review.
public enum GrammarRelease {
    /// The verb page's "In sentences" and its Save word (S24).
    public static let showsVerbSentences = false
    /// "In Review" (a rule's state, its row label and its line on the rule page): Review for rules and "Add to Review" are
    /// 0.5.1, so until then a rule that the data says is In Review is shown as Practiced (SPEC S20, S22).
    public static let showsReviewState = false

    /// The state a screen shows for a rule.
    public static func visible(_ state: RuleState) -> RuleState {
        state.shown(reviewReleased: showsReviewState)
    }
}
