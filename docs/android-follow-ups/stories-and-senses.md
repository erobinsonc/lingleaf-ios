# Android follow-up: stories and senses (iOS PR #57, SPEC S1, S3/S4, S7, S9, S11, S13, S19)

Android is paused; this is everything it needs to match iOS later. SPEC.md is the contract (identical in both repos).

## What to copy
- The 34 texts and 34 senses files in `Lingleaf/Resources/Books` (identical bytes, LF line endings: add a `.gitattributes`
  keeping `Books/*` LF) and the CC0 `LICENSE` there. Check them against this list (sha256) after copying:

| File | sha256 |
|---|---|
| `LICENSE` | `1adf526b1ee2c9eac31f9c3331ba209a136865b810114608f43b3091664a96e4` |
| `a-day-at-the-market.senses.json` | `0eac321cc6c3aea125782f3c8193a9b7438054459eb9b2911444ec4255333b24` |
| `a-day-at-the-market.txt` | `b0f9dbbf659c7c78327233c6e0328b27df3adff3cf3f04f6dd44713b8c723565` |
| `a-number-in-osaka.senses.json` | `44b2f34bf1d4f52fd248877d1941a10588bf35dc58875a36d108df702ae30708` |
| `a-number-in-osaka.txt` | `b579aa16045ca0191a93178503a0005402bcded04017a867cb178c0ba93ef4e7` |
| `a-part-for-lila.senses.json` | `90aa922f710d7b5ca3d4adda9aa718f7fca40953476d6ded5afeab2db033ba7f` |
| `a-part-for-lila.txt` | `977c93b745a8d327b7af53e13cbcf51b4fa9f532c9ad2d2fc42f0ba470b26e0a` |
| `a-shoe-in-the-fridge.senses.json` | `f2c9d9fcde9d4173f3808d1d5521abfb9ff807c9ea3a37ed535e722828a705a9` |
| `a-shoe-in-the-fridge.txt` | `cfb2e8b3df895693e624743d816a984e469648d8ddb1a5a470175535e9c9141d` |
| `a-very-important-visitor.senses.json` | `e4e6936c4d70cad3c0865b645a1be81507dfffbfb533a10b7db07364f4fbd8bc` |
| `a-very-important-visitor.txt` | `7800d1e62729f8acaf99643cc5c5f415fdb8f3918226398926ae2c8d9ace5b13` |
| `a-very-large-package.senses.json` | `6c8ad014f4f8d536843ca73eb4fbc9ece5f2e994d7a867ba2016d429e17c8301` |
| `a-very-large-package.txt` | `0e4c16d96b5d102a50a5813fa72e59192a0c741a4f40bb0c9eab055534e1d862` |
| `an-apartment-full-of-notes.senses.json` | `44412d89cf4a2ca9984c7c66f39262f9b484484611f117fd9eb1223f4723d4fe` |
| `an-apartment-full-of-notes.txt` | `f0ce84ae2561a019d2eb47acce1f8d1d8aca3741e9fd553cc8ad7ada7c7eecc7` |
| `an-empty-apartment.senses.json` | `597ee2852470f0d8c1aa3216ae3684b0cf393c6e7bdf955584e4d8071a2d9c40` |
| `an-empty-apartment.txt` | `20df026c93491d1531ab438d45b70a7a8feef6adb1aa387769e1cde333f333a8` |
| `desk-three.senses.json` | `ca00d59f20616073849eab61fa6815082065061e1599608de153a4e37b346ee6` |
| `desk-three.txt` | `85b5e19f09ac7c50782baf84d6693455a9554bfa2b38484dbd37c4c11e196ec4` |
| `five-minutes-maximum.senses.json` | `2677d6966e67c393fdc215a274d1e0c83c74c536306d810e77e7f8ee1db512d2` |
| `five-minutes-maximum.txt` | `3896f7c4d77f0105584ca93e6eb74805e1be52731e6cdf87fe4a9d02ca7049e9` |
| `lane-four.senses.json` | `31fd24943fd5532c6998e9735d1ee912fcce7e042b81a1a1066209d817036916` |
| `lane-four.txt` | `f98157868e04ab922bcefa86d629e4f130096de835d28433af8999702686837a` |
| `notes-on-the-fridge.senses.json` | `ca841d7c9dd25e30fe94e4c0977d36db96074606d4ae19920a4d4cbb9eaa1e21` |
| `notes-on-the-fridge.txt` | `a1e1a924821fdcc5582c1d8c18f5bc80dc8639c41ebeb745964466e1e5604bf7` |
| `nours-long-race.senses.json` | `4fecb5d4ea7d7b34a2757491fd6bcd722ed1f5f40ca345dda42ad9dabbb9fed3` |
| `nours-long-race.txt` | `8c90cf85cab3c7a5febcfaafe0c3901e469c52ee7c9f30fb6b1c10eed43a1f72` |
| `room-twelve.senses.json` | `9b20c5750b949c186f5068c43bc3b53fc4427b45f8ceaefcef4daf2214dddcc5` |
| `room-twelve.txt` | `4aebe8a9e078f1ba15e889b47bdf7dd637597e90830962689eb91adcf1974f7e` |
| `the-beat-on-the-hill.senses.json` | `6eb0be1596286f1e0b7b57431d0c2cc79e32afc824c6f107f9182b0b562150a2` |
| `the-beat-on-the-hill.txt` | `62183212c89844000706d15c0aab202ccd252ea7ea076326e314a3ada30757e1` |
| `the-chess-table-by-the-lake.senses.json` | `fcabba38ce9911b6c6ecac31b9826859ef5c9be9fdb13a011f0d95f12586ecd5` |
| `the-chess-table-by-the-lake.txt` | `0740507b82d1af3674bd695732c4111b81414fd3c5d23acdf8dfc53995ede500` |
| `the-color-of-thursdays.senses.json` | `84c6c2bc18a1bfb7ecc9491944c89fb05f8fb9865040ae21d54f7bd3ba277a44` |
| `the-color-of-thursdays.txt` | `818a9b8500a24fc96bf2daca7d0c42a4a1507da04460b2a1a872dff85ea2d52b` |
| `the-dog-at-number-nineteen.senses.json` | `fad21b4b867cd9263f9b2e3a8ac67675edc34ffa90911c2c8ca6d26b82e11880` |
| `the-dog-at-number-nineteen.txt` | `ffb574bde6a0bb2704577bac3d7fa1480b611cb8e8fa69edadb1f54057033419` |
| `the-empty-bus.senses.json` | `0854d91156d79f5dab56065889ea098a41223ede3829f239502c460282fc2d41` |
| `the-empty-bus.txt` | `d9ce1b6b5e044efb6bdc1448b65d366a60568362da3973e89e444e5c0e5f898c` |
| `the-exit-interview.senses.json` | `44520c27c872e8c96c1a9baafb7bffa3ef829932d53244505ef335c4e78bce07` |
| `the-exit-interview.txt` | `2ecfd88799b0d62119c4e82e0d20fcf59d1e325fdb40b90581f842045f1c1cba` |
| `the-funicular-that-lost-its-voice.senses.json` | `75af58b1419842c54e2abeac1dca40c76c5f88ba9f630be748b049e299a6bee8` |
| `the-funicular-that-lost-its-voice.txt` | `416bd4f0fa850c1ae8df436076b4fb68161cbd848634be78c33ea2a140bf25ac` |
| `the-goalkeepers-notebook.senses.json` | `13db6f23cd9e6baa7cfe87ed095516215c2a604170291d8ae4df1b4507defc1e` |
| `the-goalkeepers-notebook.txt` | `5fb3bfd33198983de274649f32264b83c3d3168f2d4a18f50d5c13e040867f26` |
| `the-lamps-of-dunga-road.senses.json` | `8192d52339cdcbf51c8cda09073be351b0560fe18229e941a50f95e22d8a3812` |
| `the-lamps-of-dunga-road.txt` | `9670e2a1aca7d93f5178fea3339a8ef2f74cba1d0b63d716b567782e23d3da8d` |
| `the-lighthouse-keeper.senses.json` | `e08f5467c99986feca7572800af886dc5b769dc45fca03ea31c396751b999082` |
| `the-lighthouse-keeper.txt` | `dfba714915a5ff7048bbfb291dec693235b016f385df1477c03ac73dfa8e21b5` |
| `the-lining.senses.json` | `22a7422412dc0f2c0e5a7da9aa92f5f44469d08870533c953d1e59ac1799df9e` |
| `the-lining.txt` | `7103a2eb535f831702dc096cbc345360d161a6cff6050694db9a55d34e7663a0` |
| `the-night-train-to-da-nang.senses.json` | `00fe5500dfb10f2880a754ee8f0ba40617befa1a3fb9b387d6fcbacfd1ddcdf0` |
| `the-night-train-to-da-nang.txt` | `c90a37bf9592c7b93039598b0eb8361a07a46dfaf731b2f8c015b4be662aea65` |
| `the-ninth-of-march.senses.json` | `3fa5cdd2ba38ed99c96ab5cfb1079a6575c1309c605124fa74693d2e3a319d3e` |
| `the-ninth-of-march.txt` | `31c608dec4c9b5d0b1d38d21fa65e308f15b9f2d3889f4864870eb22302a5c4a` |
| `the-oven-next-door.senses.json` | `0eff23f1ee3e8ca2365ad7dfe0ac9e88363a7fd4a5eccabe25c35962190f8eb0` |
| `the-oven-next-door.txt` | `f1919b19c767ccc0d62a010855add970b26861d355f3bc29255dbeca8d661652` |
| `the-presentation-in-kisumu.senses.json` | `a17f4e26e537f5a59a1c3a882fc94301ae764a506c868ffc37a35c618873ff2c` |
| `the-presentation-in-kisumu.txt` | `6ee8cd75fbb0908275b9de101a9dcd0c114890fc1d2dcc4d48d536784c3bff7d` |
| `the-red-boat.senses.json` | `41fee2d753f16c9e0088645c2bd373d877113fd035af567fb43e33d391d35f18` |
| `the-red-boat.txt` | `b28d3ae112ab319ea14eeae22c0c537fcae37bc385b3765b6e9de7b2ed4d059e` |
| `the-second-violin.senses.json` | `272fbe2274efad3416cfd371b7d62569c37759457e3a85247a4cb697aaa7ee86` |
| `the-second-violin.txt` | `d5fe41d685f19510778a369dc6eb673e53b163fc005a5f829085ff969afa342a` |
| `the-toy-hospital.senses.json` | `7fbb3707127fd43cd590cb91b698c34aab3dec7ca6b440c669912c7e751e3327` |
| `the-toy-hospital.txt` | `ce8a1c67508d1b294985d79032a2a1b437ba713f4d05d05dec96aab4f3e3041d` |
| `the-tree-in-the-second-row.senses.json` | `2a37caf91ca8430af18ccb3fcbd94197e0e7099b7b41c92c0e15c1c9f92ebd6a` |
| `the-tree-in-the-second-row.txt` | `fae43c2e67a4083a9b4eebb933457ec986c34313e3130528b54f222ebdd3411b` |
| `three-in-the-morning.senses.json` | `e0df4416cbd712b99b0e3e979f84130898802196451a0cfc143a2f8dbb62e2b6` |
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
