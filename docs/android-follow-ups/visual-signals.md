# Android mirror: visual signals (iOS PR #110, 0.5.1)

Android is paused by the maintainer's decision (December 2026); this is the twin PR's checklist for when it resumes.
SPEC.md changed in S3, S7, S9, S15, S17 and S22 (the iOS diff is the text to copy).

Shared logic (same vectors, `CoverInitialTests`): `CoverInitial.of(title)` — the first letter or digit, upper case
(kept as is when upper case is more than one character, "ß"), after a leading "A", "An" or "The" (a whole word, and not
when it is the only word), skipping quotes and marks; "" when there is no letter or digit.

UI behaviour to mirror (Compose, Material 3):
- Grammar result: one check or cross icon per item in order (hidden from TalkBack), a seal beside the heading when all
  are right.
- Words: with words due, a full-width filled button "Review N words" / "Repasar N palabras" (plural forms) as the first
  row. Empty Learning: "No words yet" (or "No words to learn" when every saved word is known), the "Save word" line and
  "Open a story" opening the Library tab. Empty Known: "No known words yet" and the "I know it" line.
- Level badges are described as "Level A1, Beginner" (Discover and its chips are gone: `own-stories-only.md`).
- Grammar list: the Practiced check tinted with the right-answer colour, the word in the secondary colour.
- Daily goal: a check inside the ring when the goal is met (hidden from TalkBack).

## The word card is more compact (0.5.1, SPEC S3 and S15)
- The translation and the language button share one line; the button goes under the translation when both do not fit. While
  the translation is on its way the progress indicator is in its place, so nothing moves when it arrives.
- Less space above the headword, around the divider and above "Read from here", so that with a sentence of two lines and its
  translation the whole of "Read from here" is in view when the card opens.
- Android: every control of the card keeps its 48 dp target.
- The card opens at the height that shows everything down to "Read from here", up to 70% of the reader (`CardHeight` in the
  core, with its tests): the edge never cuts the button. When that does not fit in the 70% (large text), one drag up
  shows the button whole and takes the card to full height (UI test at XXXL). It first shows at half height and takes its own when the sentence's translation shows or
  fails and the dictionary answered (after 1.5 s, without it), and follows its content after that (a late IPA, another
  language), but never moves a card that the learner has dragged.
- A tapped word stays where it is only above `CardHeight.lowestWord` (less than a quarter of the reader for large text).
- A word with two readings (unsure): its card shows all its content, without the 70% limit, and grows when a reading is
  chosen; its word stays only in the top tenth of the reader, else it goes to
  `CardHeight.wordPlace`, 5% of the reader from the top (15% for the other words, S17).
