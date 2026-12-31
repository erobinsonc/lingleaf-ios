# Android follow-up: stories and senses (iOS PR #57, SPEC S1, S3/S4, S7, S9, S11, S13, S19)

Android is paused; this is everything it needs to match iOS later. SPEC.md is the contract (identical in both repos).

## What to copy
- The 34 texts and 34 senses files in `Lingleaf/Resources/Books` (identical bytes, LF line endings: add a `.gitattributes`
  keeping `Books/*` LF) and the CC0 `LICENSE` there. Check them against this list (sha256) after copying:

| File | sha256 |
|---|---|
| `LICENSE` | `1adf526b1ee2c9eac31f9c3331ba209a136865b810114608f43b3091664a96e4` |
| `a-day-at-the-market.senses.json` | `5acb91e7f7fe3c9dba8eae980e9219875b99a40c905019af9f1cd63464f1b88f` |
| `a-day-at-the-market.txt` | `b0f9dbbf659c7c78327233c6e0328b27df3adff3cf3f04f6dd44713b8c723565` |
| `a-number-in-osaka.senses.json` | `60d29431734dd3448277828af868e7c4006ce2e5a3f1de04d21ce2c021215816` |
| `a-number-in-osaka.txt` | `b579aa16045ca0191a93178503a0005402bcded04017a867cb178c0ba93ef4e7` |
| `a-part-for-lila.senses.json` | `644abc7a267135409753ec496f40c3e63b5584cffc41937a622b8e09e68ac83b` |
| `a-part-for-lila.txt` | `977c93b745a8d327b7af53e13cbcf51b4fa9f532c9ad2d2fc42f0ba470b26e0a` |
| `a-shoe-in-the-fridge.senses.json` | `601b1a7ad960d9ce6559d669b3262fa75d725cae197f84f902bdfb0548b6f574` |
| `a-shoe-in-the-fridge.txt` | `cfb2e8b3df895693e624743d816a984e469648d8ddb1a5a470175535e9c9141d` |
| `a-very-important-visitor.senses.json` | `f5bc6df15f749d0edc87b410079319968ccb807fbf8061addb247a4ca242e434` |
| `a-very-important-visitor.txt` | `7800d1e62729f8acaf99643cc5c5f415fdb8f3918226398926ae2c8d9ace5b13` |
| `a-very-large-package.senses.json` | `1f0a03438611821072def0a4160fbad5c592f3c762c1e67f5a7a2815e7f82888` |
| `a-very-large-package.txt` | `0e4c16d96b5d102a50a5813fa72e59192a0c741a4f40bb0c9eab055534e1d862` |
| `an-apartment-full-of-notes.senses.json` | `1fe39b502317e88887bd31e400be4eb00fa61768abb007a928ee09fad621fc02` |
| `an-apartment-full-of-notes.txt` | `f0ce84ae2561a019d2eb47acce1f8d1d8aca3741e9fd553cc8ad7ada7c7eecc7` |
| `an-empty-apartment.senses.json` | `69c345bb82eb86205762a53eb2109a8a657199190d971b1655aa94fd8039abdc` |
| `an-empty-apartment.txt` | `20df026c93491d1531ab438d45b70a7a8feef6adb1aa387769e1cde333f333a8` |
| `desk-three.senses.json` | `a780dfaeaedf10e264d2a8b3f6cf064314e2b95256a978f437d98e4dc88c3702` |
| `desk-three.txt` | `85b5e19f09ac7c50782baf84d6693455a9554bfa2b38484dbd37c4c11e196ec4` |
| `five-minutes-maximum.senses.json` | `6da26aa2452ccfa0ab041bbaab76d08c1e352ece5c038bfdf4e462d4c291aa75` |
| `five-minutes-maximum.txt` | `3896f7c4d77f0105584ca93e6eb74805e1be52731e6cdf87fe4a9d02ca7049e9` |
| `lane-four.senses.json` | `e42f591ba36de523301fa0065285c04cf912f1e43856333f159a33a676061e2d` |
| `lane-four.txt` | `f98157868e04ab922bcefa86d629e4f130096de835d28433af8999702686837a` |
| `notes-on-the-fridge.senses.json` | `fd6dfcb8d72df287059cf1e639ee24d47c1495c209981d6ed21689b68d790193` |
| `notes-on-the-fridge.txt` | `a1e1a924821fdcc5582c1d8c18f5bc80dc8639c41ebeb745964466e1e5604bf7` |
| `nours-long-race.senses.json` | `e746414b4dde2d75d4a8a731592865fde644287618bb7ad0376de04b53ff0d97` |
| `nours-long-race.txt` | `8c90cf85cab3c7a5febcfaafe0c3901e469c52ee7c9f30fb6b1c10eed43a1f72` |
| `room-twelve.senses.json` | `aa9da7849bafe74aac598ad1892ee18adb52e94718b6bdfe3a88d3cb708f5822` |
| `room-twelve.txt` | `4aebe8a9e078f1ba15e889b47bdf7dd637597e90830962689eb91adcf1974f7e` |
| `the-beat-on-the-hill.senses.json` | `c58393645832ea5c6f9cc8600d2874a8ebf42c81ebf042954ae95c3ee09e12a5` |
| `the-beat-on-the-hill.txt` | `62183212c89844000706d15c0aab202ccd252ea7ea076326e314a3ada30757e1` |
| `the-chess-table-by-the-lake.senses.json` | `f57c61339079ca308a065155960ae31761c93efbaf096a1ced031b2ef409625d` |
| `the-chess-table-by-the-lake.txt` | `0740507b82d1af3674bd695732c4111b81414fd3c5d23acdf8dfc53995ede500` |
| `the-color-of-thursdays.senses.json` | `a669fa5c6c33e61a62f7e22cf3741665cf2533a4ae3e0cfc31af81b56e7c18fa` |
| `the-color-of-thursdays.txt` | `818a9b8500a24fc96bf2daca7d0c42a4a1507da04460b2a1a872dff85ea2d52b` |
| `the-dog-at-number-nineteen.senses.json` | `3a46cbd0941570bd1fe9e41ef24d6b681a33e36bb9658208c9c1ee895d678c0c` |
| `the-dog-at-number-nineteen.txt` | `ffb574bde6a0bb2704577bac3d7fa1480b611cb8e8fa69edadb1f54057033419` |
| `the-empty-bus.senses.json` | `ce59e7d707cf0aa4de94eecffc4f4e2b1ebe45496520e527ac18dfbe23dccd14` |
| `the-empty-bus.txt` | `d9ce1b6b5e044efb6bdc1448b65d366a60568362da3973e89e444e5c0e5f898c` |
| `the-exit-interview.senses.json` | `4d535d30a68e2236ea8500abb44d505070ae846c9310b23bde52b7059c5183db` |
| `the-exit-interview.txt` | `2ecfd88799b0d62119c4e82e0d20fcf59d1e325fdb40b90581f842045f1c1cba` |
| `the-funicular-that-lost-its-voice.senses.json` | `908907bc70057a80e8d9ee45b246a6f1af93c3b94282833858126573160898e0` |
| `the-funicular-that-lost-its-voice.txt` | `416bd4f0fa850c1ae8df436076b4fb68161cbd848634be78c33ea2a140bf25ac` |
| `the-goalkeepers-notebook.senses.json` | `e185dd50c616693d6c0b11d246f2b71e7e3748cf7a2784b0d918444e01023e91` |
| `the-goalkeepers-notebook.txt` | `5fb3bfd33198983de274649f32264b83c3d3168f2d4a18f50d5c13e040867f26` |
| `the-lamps-of-dunga-road.senses.json` | `f16b845970c68786c2ff1300c390db7a75e15a5e856e00f94e25bb064cc48348` |
| `the-lamps-of-dunga-road.txt` | `9670e2a1aca7d93f5178fea3339a8ef2f74cba1d0b63d716b567782e23d3da8d` |
| `the-lighthouse-keeper.senses.json` | `733a768ec6309168981c6ce0cb94b07492c38a8ab70908848bf2e95ac8fb408f` |
| `the-lighthouse-keeper.txt` | `dfba714915a5ff7048bbfb291dec693235b016f385df1477c03ac73dfa8e21b5` |
| `the-lining.senses.json` | `8445f508ec7c5a2a1415d4af6bcd1ca08351bae569251a4ee51aa4744cb85361` |
| `the-lining.txt` | `7103a2eb535f831702dc096cbc345360d161a6cff6050694db9a55d34e7663a0` |
| `the-night-train-to-da-nang.senses.json` | `723bf17a202d44b0431a636b959a3dcc96bb93346c3cd0d6e8f4dd59876b0701` |
| `the-night-train-to-da-nang.txt` | `c90a37bf9592c7b93039598b0eb8361a07a46dfaf731b2f8c015b4be662aea65` |
| `the-ninth-of-march.senses.json` | `7d5c6a505f1fce42fa32af7988661b826745d9d5ef04a62e3fd209956bc9ae6a` |
| `the-ninth-of-march.txt` | `31c608dec4c9b5d0b1d38d21fa65e308f15b9f2d3889f4864870eb22302a5c4a` |
| `the-oven-next-door.senses.json` | `22fd8c78ea32622843fbc3fbf923fa44cb0c13cec7aad685f503b88c7c74a1d6` |
| `the-oven-next-door.txt` | `f1919b19c767ccc0d62a010855add970b26861d355f3bc29255dbeca8d661652` |
| `the-presentation-in-kisumu.senses.json` | `c7e3a5e9df3837cc3ed3708109ce7ceac5f7ea8e7c732f0fc0007ce42c9da9b5` |
| `the-presentation-in-kisumu.txt` | `6ee8cd75fbb0908275b9de101a9dcd0c114890fc1d2dcc4d48d536784c3bff7d` |
| `the-red-boat.senses.json` | `e46380be0720bb45071e6ccd19c0b7baa364731abec98ff46f7baa0c2f54b5f7` |
| `the-red-boat.txt` | `b28d3ae112ab319ea14eeae22c0c537fcae37bc385b3765b6e9de7b2ed4d059e` |
| `the-second-violin.senses.json` | `d041d5cf42eba735860c44673e27b765dbc0c9354f1d5296132bebc3ba1ef959` |
| `the-second-violin.txt` | `d5fe41d685f19510778a369dc6eb673e53b163fc005a5f829085ff969afa342a` |
| `the-toy-hospital.senses.json` | `335effe754f3bbb2668c6ae36760b0dc1cb6a51ae056d55db0207d17b10c6cff` |
| `the-toy-hospital.txt` | `ce8a1c67508d1b294985d79032a2a1b437ba713f4d05d05dec96aab4f3e3041d` |
| `the-tree-in-the-second-row.senses.json` | `5e8b4a1fdec98e3584070902581663c36b0708c96416caa2343dfd3869c33254` |
| `the-tree-in-the-second-row.txt` | `fae43c2e67a4083a9b4eebb933457ec986c34313e3130528b54f222ebdd3411b` |
| `three-in-the-morning.senses.json` | `8f2eac6f0d16ee979d103a26554121b6735f51a8a3948e5c6cba1133134136a7` |
| `three-in-the-morning.txt` | `e987ecb854bb5fb1d790a1baeca8e418c2eb122213b6b27a3562ce465b2ffef0` |

## Shelf and Library
- Android has no shelf today (only `BundledStory(title, level, text)` and 3 assets). Add `ShelfStory(resource, title, level, hasSenses)`,
  `BundledStory.shelf` (34, in the order of SPEC "Bundled stories"), `shelf(level:)`, `libraryCopy(of:in:)` and `shelfStory(for:)` (title + author
  "Lingleaf" + no Gutenberg id; the author is internal data, isolated in one constant because the app will be renamed).
- Where the stories show, how they are given once, removed and put back: `own-stories-only.md`. There is no Discover, no Read/Get and no
  "Our story" label, and `seedIfNeeded`/`addNewStoriesIfNeeded` are gone from iOS: don't port them.

## Strict reader and word card
- Port `StorySenses` (SPEC "Story senses": 262,144-byte cap read as cap+1, depth 8 and a closing bracket before an opening one, strict keys, null
  optionals (`ipa` is required but may be null), a repeated key is not detected (the last value wins; a corpus test checks the bundled files have none), code-point counts, NFC, `Character.getType` for Cc Cf Zl Zp Co Cn Cs, text equals its cleaned text, IPA set,
  whole-word entries, groups). Senses load only when the book's paragraphs equal the bundled text's.
- Word card (S19): skip S16 and the verb-or-noun rule for a word with an entry; headword = base form; sense IPA (hidden from TalkBack; no IPA input on
  Android TTS: say the base form as text); label (Proper name, Word from another language, US English, UK English, Local English); Spanish meaning from the file;
  other languages, the translation source is exactly: name/foreign: none; kind chunk: the group's text, else the base form (`en` ignored); kind word: `en`, else the group's text,
  else none if the lemma has a sibling sense in the story or `es` contains `no «` (or `no "`), else the base form; name and foreign words are not translated and not offered to save; name remark and note only in Spanish; group underlined in the sentence
  (map its range into the sentence) and shown on one line; definition only of the same part of speech, one-word base forms, kind word or chunk,
  `modal` looks up verb.
- Saved word fields: `sense` = `s:<senseKey>`, `story`, `groupStart/groupEnd`, `translationSource` (bounded on read as in `VocabWord.bounded`).
  One entry per sense; labels "get (ponerse)" when another sense of the spelling is saved; Review marks the whole group; the translation worker
  translates only `translationSource` and nothing when it is nil (clear the old meaning when the language changes; Review keeps the translated
  sentence and says "No single meaning out of context. See the sentence." / "Sin significado suelto fuera de contexto. Mira la frase." instead of "No translation yet"); a plain word saved as a story sense loses its old meaning/IPA; reader underline only at the same-sense places of the story
  (`StorySenses.underlines`), generic S4 underline elsewhere.

## Strings (en / es)
Proper name / Nombre propio; Word from another language / Palabra de otro idioma; US English / Inglés estadounidense;
UK English / Inglés británico; Local English / Inglés local; Group: %@ / Grupo: %@; "Our stories were written with AI help. Anyone can use them freely." /
"Nuestros cuentos se escribieron con ayuda de IA. Cualquiera puede usarlos libremente." (Settings About and under the stories in the Library).

## SPEC sync
Android's main SPEC.md already differs from iOS's: the first Android PR of this work must bring SPEC.md back in sync with iOS `develop` before any code.

## Tests to port
`StorySensesTests` (every refusal case), `BundledStoriesTests` (corpus over all 34 texts, no repeated JSON key, no two senses of a base form with the same first meaning, `en` required for bare words with siblings, no Peninsular
Spanish), `LibraryTests` (read-back cases: `testAWordWithAHashDoesNotBecomeAnotherWordsSense`, `testWordsSavedBeforeStorySensesStillLoad`, `testStoryFieldsAreBounded` (story, source, group), first-run order, migration cases, two senses = two entries, group range, bounds, translation source, name/foreign not saved).

A Zalgo test vector for the text rules: `a` plus 2 U+0301, U+200B, 2 U+0301, U+200B, 2 U+0301 cleans to `a` plus 4 U+0301.
