# Android mirror: visual signals (iOS PR #110, 0.5.1)

Android is paused by the maintainer's decision (December 2026); this is the twin PR's checklist for when it resumes.
SPEC.md changed in S7, S9 and S22 (the iOS diff is the text to copy).

Shared logic (same vectors, `CoverInitialTests`): `CoverInitial.of(title)` — the first letter or digit, upper case
(kept as is when upper case is more than one character, "ß"), after a leading "A", "An" or "The" (a whole word, and not
when it is the only word), skipping quotes and marks; "" when there is no letter or digit.

UI behaviour to mirror (Compose, Material 3):
- Grammar result: one check or cross icon per item in order (hidden from TalkBack), a seal beside the heading when all
  are right.
- Words: with words due, a full-width filled button "Review N words" / "Repasar N palabras" (plural forms) as the first
  row. Empty Learning: "No words yet" (or "No words to learn" when every saved word is known), the "Save word" line and
  "Open a story" opening the Library tab. Empty Known: "No known words yet" and the "I know it" line.
- Discover chips "A1 · Beginner"; chip and badge descriptions "Level A1, Beginner".
- Grammar list: the Practiced check tinted with the right-answer colour, the word in the secondary colour.
- Daily goal: a check inside the ring when the goal is met (hidden from TalkBack).
