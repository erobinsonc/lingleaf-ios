# Learning roadmap (after 0.5.0)

Approved by the maintainer on 2026-12-12. It brings together the advice of `learning-science-reviewer`,
`learning-content-reviewer` and `ux-experience-reviewer` (December 2026). Each step still goes through the
validators in CLAUDE.md and updates SPEC.md, its tests and its code. Android follows with the same SPEC
(parity rule).

Goal: make learning English for Spanish speakers free and effective. Every feature must rest on learning
evidence, never on Instagram-style claims.

## Order

| Release | Scope |
|---|---|
| 0.5.1 | What 0.5.0 held back: Review for rules (S25), "In your books" (S23), verb sentences and Save word (S24), the word card's link to a verb page. Visual signals from the UX review (below). |
| 0.6 | Grammar wave 2a (A2 and B1). False friends. First 5 shortcuts. |
| 0.7 | Grammar wave 2b (B2). Word parts (affixes). The other shortcuts. |
| 0.8 | Grammar wave 2c (C1 and C2), shipped with the S23 matcher. |

## Visual signals (UX review, 0.5.1)

Colour, icons and pictures only when they carry meaning. No decoration.

1. Rule page: the taught form in bold with the yellow marker underline inside each example; the content gets a
   bottom inset so "Try it" never covers the last example.
2. Grammar result: one `checkmark.circle.fill` / `xmark.circle.fill` per item; `checkmark.seal.fill` when all
   are right.
3. Words: "Review N words" as the primary button when words are due; the empty state becomes a
   `ContentUnavailableView` ("No words yet", "Open a story").
4. Library covers: skip a leading "A", "An" or "The" when choosing the initial. Illustrations for our own stories
   are a separate decision (style and budget).
5. CEFR codes never shown alone in Discover chips ("A1 · Beginner"); badge accessibility labels say the name.
6. Grammar list: the "Practiced" check tinted green, the word stays.
7. Daily goal ring: a check inside when the goal is met.

Not added: decoration in the reader text, pictures on the word card by default, a mascot, confetti, emoji, a
colour per CEFR level.

## Grammar wave 2: up to C2

The books reach C2, so the grammar does too. Explicit instruction works at every level (Norris & Ortega 2000;
Spada & Tomita 2010). New grammar peaks at A2–B2 and tapers at C1–C2 (English Grammar Profile), so there are
fewer rules as the level rises.

How the items change with the level:

- A1/A2 at least 4 `gap`; B1 at least 3; B2 at least 2 `gap` and 2 meaning items; C1/C2 at least 4 meaning items
  and at most 2 `gap`.
- A meaning item is a `choose` asking "What does it mean?" with 3 plain paraphrases one level below the rule.
  The pretest of a B2+ rule is a meaning item.
- Optional item field `focus`: a substring of `text` shown in bold (required on B2+ meaning items).
- Practice never repeats a sentence, or the solved word or phrase, that the rule page already shows: the right answer
  would come from memory, not from the rule.
  Exception: a chunk taught whole (`fixed-subjunctive`) is practised itself, always in a new sentence and with a
  paraphrase the page doesn't show.
- A rule about an affix, a spelling or a particle has one item where the rule doesn't apply (`increased`, `refused`,
  `make up`), so that practice doesn't reward applying it everywhere.
- At least half of a rule's listening items use a word whose spelling doesn't give the sound away (`gym`, `key`),
  unless the rule is about spelling. Better still, and not built yet: hide the word until the learner answers.
- `focus` marks the form, never the analysis: on `hidden-relatives` only the two subjects side by side, on `be used to`
  the verb be as well.
- B2+ rules carry `patterns` for "In your books" (except `hidden-relatives` and `long-sentences`, 8 items each).

Candidate rules (the content PRs pick the final list and check levels against the English Grammar Profile):

- **A2:** past-continuous, will-going-to, comparatives, possessive-s, modal-base-form / must-have-to,
  say-tell, much-many, ing-ed-adjectives, like-doing-want-to.
- **B1:** used-to, passive, past-perfect, relative-clauses, first-conditional, second-conditional, reported-speech,
  present-perfect-continuous, gerund-infinitive / preposition-ing, for-since-ago, make-let, so-neither,
  must-might-guess, phrasal-verb-object (done as `phrasal-it`, category Phrasal verbs).
- **B2:** hidden-relatives, modal-perfects, third-conditional, wish-if-only, used-to-be-used-to, causative-have,
  participle-clauses, past-perfect-continuous, passive-tenses, although-despite, as-if, future-in-past.
- **C1:** negative-inversion, conditional-inversion, mixed-conditionals, mandative-subjunctive (suggest that he
  go), cleft-sentences, reporting-passive, its-time-would-rather, the-more-the-more.
- **C2:** long-sentences, fronting-such-so, were-subjunctive, be-to, substitution-ellipsis, whatever-however,
  fixed-subjunctive chunks (were-subjunctive is practised in conditional-inversion, second-conditional and as-if, so it
  has no rule of its own).
- Notes, not rules: shall/shan't, "I should like", "dare say", archaic forms.

Wave-1 level fixes: `irregular-past` items are A1 (lower the rule to A1 or keep A2 by the Cambridge list);
`do-does-did` did-items are A2.

SPEC changes before the wave-2 content PRs:

- Done in 0.6: rule levels A1–C2 (labels from S24), sorting A1 to C2; `grammar-rules.json` up to 512 KB.
- More categories (7 at most), e.g. Nouns and quantity, Modal verbs, Linking ideas, Literary English.
- Sentence length per level for grammar items and examples (A1 3–10 … C2 8–25 words).
- S23 patterns: a sentence-start token and a bounded gap, so inversion rules can pass the 95% precision test.
- "Only correct English" reads as "standard English"; register variants (if I was / were) get a note.

## Shortcuts for Spanish speakers ("Atajos")

The maintainer saves Instagram tips and rarely looks at them again. Lingleaf keeps them in one place, finds them
when they matter, and makes them last.

Where they live:

1. A Grammar category "Shortcuts for Spanish speakers" / "Atajos para hispanohablantes": a list of every
   shortcut, each opening a page like a rule page (S21): the tip in one line, examples with Listen, its
   exceptions ("Don't mix up"), Try it, and Add to Review.
2. Grammar search finds them ("less", "ción", "falsos amigos").
3. The word card shows one line when the tapped word matches a curated entry, and it opens the shortcut. After a
   pattern has been seen 3 times the line shrinks to a chip; once in Review it is gone.
4. In Review the hint shows only after "Show meaning", never before recall.

First shortcuts, in order:

1. False friends, curated by sense (actually = en realidad; realize = darse cuenta; library = biblioteca).
2. -ed is /t/, /d/ or /ɪd/ (walked, played, wanted). Exceptions: naked, wicked, beloved.
3. Final -s is /s/, /z/ or /ɪz/ (cats, dogs, buses).
4. "Tener" becomes "be": I'm hungry, she's 20, you're right.
5. Stress just before -tion, -ic, -ity (phoTOgraph, phoTOgraphy, photoGRAPHic). Exceptions: Arabic, politics.
6. Cognate suffixes from an allowlist: -tion/-ción, -ty/-dad, -ist/-ista, -ize/-izar (realize is not realizar).
7. es- before s + consonant: school = escuela, state = estado; say "student" with no e-.
8. Short and long i: ship / sheep, live / leave.
9. Collocations with another verb: make a decision = tomar una decisión, take a photo = sacar una foto.
10. Spelling equivalences: ph = f, th = t, y = i.
11. Weak forms: to /tə/, for /fə/, can /kən/.
12. Phrasal particles: up = completion, out = exit or used up, off = separation or stop (opaque ones get no hint).
13. Silent letters: kn-, wr-, final -mb, -igh.
14. Magic e (hat / hate), with its frequent exceptions (have, give, love, come).
15. Reading near 98% known words: after many taps in one paragraph, the reader suggests an easier book.

Word parts (0.7), ranked by Bauer & Nation levels: un-, -ly, -er/-or, -less, -ful, -y, -ness, re-, -tion/-sion,
-ity, dis-, in-/im-/il-/ir-, -able/-ible, -ous, -ment, then -ize, mis-, over-/under-, -en, -ive, -hood, -ship.

Data: one bundled `shortcuts.json` with its SHA-256 in SPEC.md, read bounded and strictly like the other files.
Every match is an explicit word or chunk list with a sense condition, never a regular expression ("-ty" would
catch pretty and party; "-ly" would call friendly an adverb). Precision of at least 98% on the bundled stories and
the recommended books, false friends checked by hand. What the learner has seen is stored on the device only.

Never shipped: "everything that ends in X means Y" wording; a shortcut hint on a word that is not on the list or
is an exception; a cognate hint on a false friend; hints before recall in Review; anything drawn over the reader
text; a tip feed, tip of the day, streaks or notifications for tips; statistics without a source ("300 words =
65%"); "fluent in 30 days", learning styles, NLP or sleep learning; "never use a dictionary"; an "-ough rule";
vulgar minimal pairs.

## Measurement

On the device only, no tracking: pretest against first Review answer per rule level; meaning-item against gap
accuracy for B2+; per shortcut, recall of words saved with a hint against words of the same level without one;
"Again" rate on false friends. Any claim of effectiveness in the app waits for a consented TestFlight study.

The new data stored on the device (pattern-seen counts, shortcuts seen, the measures above) lives in the app
sandbox, is written atomically, never logs the learner's content and goes through `ios-security-reviewer` and
`ethical-hacker` before it is built. The study's data collection, any upload path or new host, and the privacy
manifest and App Store privacy answers go through `security-reviewer`, `ethical-hacker` and
`ios-security-reviewer` first; no analytics SDK.
