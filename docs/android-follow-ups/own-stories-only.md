# Android follow-up: own stories only (SPEC S1, S9–S11, S13, Shared logic)

The iOS app no longer has Discover, the 13 Project Gutenberg classics, the catalog search, covers or downloads.
Not started on Android (paused); SPEC.md differs between the repos until this is done.

- [ ] Remove Discover, the Gutenberg client, covers, downloads and the hosts `gutendex.com` and `www.gutenberg.org`
      (network security config too): the only allowed host is `api.dictionaryapi.dev`. Keep the license-header removal for
      imported files, and `gutenbergID` in saved books: downloaded classics stay with their place.
- [ ] Library: "Our stories" with the level menu (`storyLevel` in the settings, only A1–C2 accepted), "Your books" (three,
      then "See all"), the import row, "Removed stories", the AI notice. A story's row says its level's name.
- [ ] Stories given once: `offered-stories.json`; an install from before it had the first three and, with
      `seeded-stories-v2`, the 18 of 0.4. Port `OwnStoriesTests` case by case.
- [ ] Remove and put back a story (`removed-stories.json`), at the same place.
- [ ] The daily goal card at the largest text sizes: text across the card and a bar.
- [ ] The 13 new stories and the senses files of the 34 (the first three have one now), byte for byte, `LICENSE`, and the
      shelf in the order of SPEC. Where the verb rule is unsure in a story, the story has a sense: port the test.
- [ ] A group answers on every word of its expression, never only on an empty one ("hung" and "up"): port `StoryGroupsTests`.
- [ ] Texts EN/ES as in SPEC; PRIVACY.md (lingleaf-ios) then says which Android versions still used Project Gutenberg.
