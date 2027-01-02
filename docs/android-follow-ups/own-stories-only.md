# Android follow-up: own stories only (SPEC S1, S9–S11, S13, Shared logic)

The iOS app no longer has Discover, the 13 Project Gutenberg classics, the catalog search, covers or downloads.
Not started on Android (paused); SPEC.md differs between the repos until this is done.

- [ ] Remove Discover, the Gutenberg client, downloaded covers (the drawn cover with `CoverInitial` stays), downloads and the hosts `gutendex.com` and `www.gutenberg.org`
      (network security config too): the only allowed host is `api.dictionaryapi.dev`. Keep the license-header removal for
      imported files, and `gutenbergID` in saved books: downloaded classics stay with their place.
- [ ] Library: "Our stories" with the level menu (`storyLevel` in the settings, only A1–C2 accepted), "Your books" (three,
      then "See all"), the import row, "Removed stories", the AI notice. A story's row says its level's name.
- [ ] Stories given once: `offered-stories.json`; an install from before it had the first three and, with
      `seeded-stories-v2`, the 18 of 0.4. Port `OwnStoriesTests` case by case.
- [ ] Remove and put back a story (`removed-stories.json`), at the same place. With two books of a story's
      title and author, removing one is for good: it asks "Delete book?" (`isOwnStory`).
- [ ] The rest of S9, S10 and S13 as SPEC says: the book being read is not repeated in "Your books", an import offers "Read", the
      question before deleting says the place goes too, and at the largest text sizes a row has no cover and shows its whole title.
- [ ] The daily goal card at the largest text sizes: text across the card and a bar.
- [ ] The 13 new stories and the senses files of the 34 (the first three have one now), byte for byte, `LICENSE`, and the
      shelf in the order of SPEC. Where the verb rule is unsure in a story, the story has a sense: port the test.
- [ ] A group stays inside its sentence and answers on every word of it that is a form of a word of its expression ("fell" and
      "asleep" in "fell asleep"; "hung" in "hung up", not only "up"), and a one-word sense is
      on a form of its word: port `StoryGroupsTests`.
- [ ] The place reached in a book is saved when the app leaves the screen, not only on leaving the reader (S2).
- [ ] The progress bar counts a paragraph only when its first line is in view, not when the list prepares it (S2): check that
      "The Red Boat" doesn't open at 100%.
- [ ] Numbers of a restored backup that would close the app are brought into range on load (SPEC, Principles): a negative number of
      paragraphs, the seconds read in a day, a word's review step. Port `testReadingGoesOnWithAbsurdRestoredNumbers`.
- [ ] A saved file that can't be read is never written over, Grammar progress too, and the app says so (SPEC, "Saved files that
      can't be read"): port `StorageFailureTests`. One read tells a missing, a damaged and a locked file apart.
      Importing says it before a file is chosen, and a downloaded classic that lost its text says that it can't be downloaded again.
- [ ] Texts EN as in SPEC, ES as in `Lingleaf/Resources/Localizable.xcstrings` (lingleaf-ios); PRIVACY.md (lingleaf-ios) then says which Android versions still used Project Gutenberg.
