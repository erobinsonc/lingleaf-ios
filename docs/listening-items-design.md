# Listening items (design, not built)

Status: proposed by `learning-science-reviewer`. The maintainer decides whether it is built. It adds a setting and stored data.

## Why
"to", "for" and "can" are soft only inside a sentence, and today `listen` plays one word, which the voice says in its full
form. In `ship-sheep` the learner sees the word while hearing it. Compared and rejected: text only (teaches the fact, not
the ear), a visible sentence with Listen (the eye gives the answer), and no rule (drops shortcut 11 of the roadmap).
It helps the learner follow the read-aloud; it adds little to silent reading.

## Data
`hidden` (optional boolean) on a `listen` item: the text is heard, and shown only after the answer. The reader refuses:
- a `hidden` that is not a boolean, or `hidden: true` without `listen: true`, on a `gap` or with `textLang`;
- a `text` that is neither one word (a-z, 1-20 letters) nor a sentence of 2-12 words and at most 80 characters, with only
  A-Z, a-z, single spaces, commas and `'`, starting with a capital and ending in one `.` or `?`;
- an `options[answer]` that is not identical to `text`.

`focus` is allowed with `listen` only when `hidden` is true. Tests: the pretest is never hidden; each rule has at least 4
items with no `hidden` and no `textLang`; each set of options appears in two items with different answers.

## Behaviour
- Before the answer: a large Listen button and the options. No autoplay, unlimited replays. "Not sure" counts as a mistake.
- After: the text with `focus` in bold and its Listen; after a mistake, the chosen and the right option each have Listen.
- Screen readers: "Listen to the exercise"; the hidden text is in no label, value, identifier or log.
- "Can't listen now": only `seen` changes; hidden items pause until the next review day (only the day number is stored). Try it uses
  another item, or the round is shorter.
- Setting "Listening exercises", on by default.
- Review: with the pause, the setting off or no English voice, a hidden item is not eligible, as with `textLang: "es"`. The
  setting off or no voice doesn't stop the rule from leaving Review; a one-day pause does wait. Box and date are kept.
- can / can't is explained but never scored: the t is often not heard.

## Before release
- A person with good English hearing checks each hidden item on an iPhone and an Android phone with the default voice. An
  item that can't be told apart is changed. If the voice says to, for and can in full, `weak-forms` waits (own recordings
  are the maintainer's decision). `ship-sheep` doesn't depend on this.
- `accessibility-reviewer`: labels, no leak of the hidden text, speech over the audio, deaf learners (also `gym`, `key`,
  `build`, `field`). `ux-experience-reviewer`: "Can't listen now" next to "Not sure", no autoplay, the pause, the setting.
- Security, parity, content and writing reviewers.

## Content: rule `weak-forms`
```json
{"id":"weak-forms",
"category":"sounds",
"level":"B1",
"title":{"en":"Small words, soft sounds: to, for, can","es":"Palabras pequeñas, sonidos suaves: to, for, can"},
"rule":{"en":["In a sentence, small words are usually short and soft. Their vowel is often /ə/, a very short, relaxed sound.","to is often /tə/ and for is often /fər/: I want to go. It's for you.","can is often /kən/, but can't keeps its full vowel: I can swim. I can't swim.","At the end of a sentence, or when they are important, they keep their full sound: Yes, I can."],"es":["En una frase, las palabras pequeñas suelen sonar cortas y suaves. Su vocal suele ser /ə/, un sonido muy corto y relajado.","to suele sonar /tə/ y for suele sonar /fər/: I want to go. It's for you.","can suele sonar /kən/, pero can't conserva su vocal completa: I can swim. I can't swim.","Al final de la frase, o cuando son importantes, conservan su sonido completo: Yes, I can."]},
"examples":[{"en":"We need to buy some bread.","es":"Tenemos que comprar pan."},{"en":"I made this for my brother.","es":"Hice esto para mi hermano."},{"en":"She can play the guitar.","es":"Ella sabe tocar la guitarra."},{"en":"Can she sing? Yes, she can.","es":"¿Sabe cantar? Sí, sabe."}],
"contrast":{"forms":["She can drive.","She can't drive."],"gloss":{"en":"can is short and soft: /kən/. can't is stronger: /kænt/. The t is often hard to hear, so listen to the vowel.","es":"can es corta y suave: /kən/. can't es más fuerte: /kænt/. La t a veces casi no se oye, así que fíjate en la vocal."}},
"note":{"en":"of, at, from, and and was do the same. Some voices say these words more softly than others. In British English, can't is /kɑːnt/.","es":"of, at, from, and y was hacen lo mismo. Unas voces dicen estas palabras más suave que otras. En inglés británico, can't es /kɑːnt/."},
"spanish":{"en":"In Spanish the vowels of small words stay clear: «de», «para». In English they almost disappear, so it can seem that a word is missing.","es":"En español las vocales de las palabras pequeñas se oyen claras: «de», «para». En inglés casi desaparecen, y puede parecer que falta una palabra."},
"aliases":["weak forms","formas débiles","schwa","to","for","can","can't","small words","palabras pequeñas","reduced","pronunciation","pronunciación","listening","escuchar","sounds","sonidos","shortcuts","atajos","tips"],
"books":{"mode":"none"},
"practice":[
{"id":"weak-forms-1","level":"B1","kind":"choose","text":"Tom can cook.","ask":{"en":"Which word is usually the softest?","es":"¿Qué palabra suele sonar más suave?"},"options":["Tom","can","cook"],"answer":1,"feedback":[{"en":"Tom is a name: it says who, so it is clear.","es":"Tom es un nombre: dice quién, así que se oye claro."},{"en":"can is a small word here: short and soft.","es":"can es aquí una palabra pequeña: corta y suave."},{"en":"cook says what he does, so it is strong.","es":"cook dice qué hace, así que suena fuerte."}]},
{"id":"weak-forms-2","level":"B1","kind":"choose","text":"He looked at the house.","ask":{"en":"Listen. What did you hear?","es":"Escucha. ¿Qué oíste?"},"options":["He looked for the house.","He looked at the house.","He looked after the house."],"answer":1,"feedback":[{"en":"for has f and r. Here you hear at: looked at = turned his eyes to it.","es":"for tiene f y r. Aquí se oye at: looked at = miró."},{"en":"at is short and soft: /ət/. looked at = turned his eyes to it.","es":"at es corta y suave: /ət/. looked at = miró."},{"en":"after has two syllables. Here it is only one: at.","es":"after tiene dos sílabas. Aquí hay una sola: at."}],"listen":true,"hidden":true,"focus":"at"},
{"id":"weak-forms-3","level":"B1","kind":"choose","text":"for","ask":{"en":"In which sentence does this word keep its full sound?","es":"¿En qué frase conserva esta palabra su sonido completo?"},"options":["This cake is for Ana.","I waited for an hour.","Who is this cake for?"],"answer":2,"feedback":[{"en":"Ana comes after it, so for is soft: /fər/.","es":"Después va Ana, así que for es suave: /fər/."},{"en":"an hour comes after it, so for is soft: /fər/.","es":"Después va an hour, así que for es suave: /fər/."},{"en":"for is the last word: it keeps its full sound.","es":"for es la última palabra: conserva su sonido completo."}]},
{"id":"weak-forms-4","level":"B1","kind":"choose","text":"This letter is from Anna.","ask":{"en":"Listen. What did you hear?","es":"Escucha. ¿Qué oíste?"},"options":["This letter is for Anna.","This letter is to Anna.","This letter is from Anna."],"answer":2,"feedback":[{"en":"for has no m. Here you hear the m of from.","es":"for no tiene m. Aquí se oye la m de from."},{"en":"to starts with t. Here you hear fr and m: from.","es":"to empieza con t. Aquí se oye fr y m: from."},{"en":"from is short and soft: /frəm/. Anna wrote it.","es":"from es corta y suave: /frəm/. La escribió Anna."}],"listen":true,"hidden":true,"focus":"from"},
{"id":"weak-forms-5","level":"B1","kind":"choose","text":"to","ask":{"en":"In which sentence does this word keep its full sound?","es":"¿En qué frase conserva esta palabra su sonido completo?"},"options":["I'd love to.","I'd love to dance.","We drove to Lima."],"answer":0,"feedback":[{"en":"to is the last word: it keeps its full sound.","es":"to es la última palabra: conserva su sonido completo."},{"en":"dance comes after it, so to is soft: /tə/.","es":"Después va dance, así que to es suave: /tə/."},{"en":"Lima comes after it, so to is soft: /tə/.","es":"Después va Lima, así que to es suave: /tə/."}]},
{"id":"weak-forms-6","level":"B1","kind":"choose","text":"He looked for the house.","ask":{"en":"Listen. What did you hear?","es":"Escucha. ¿Qué oíste?"},"options":["He looked for the house.","He looked at the house.","He looked after the house."],"answer":0,"feedback":[{"en":"for is short and soft: /fər/. looked for = tried to find it.","es":"for es corta y suave: /fər/. looked for = buscó."},{"en":"at has no f. Here you hear for: he tried to find it.","es":"at no tiene f. Aquí se oye for: la buscó."},{"en":"after has two syllables. Here it is only one: for.","es":"after tiene dos sílabas. Aquí hay una sola: for."}],"listen":true,"hidden":true,"focus":"for"},
{"id":"weak-forms-7","level":"B1","kind":"choose","text":"can","ask":{"en":"In which sentence does this word keep its full sound?","es":"¿En qué frase conserva esta palabra su sonido completo?"},"options":["He can drive a bus.","I don't drive, but he can.","We can drive there."],"answer":1,"feedback":[{"en":"drive comes after it, so can is soft: /kən/.","es":"Después va drive, así que can es suave: /kən/."},{"en":"can is the last word: it keeps its full sound, /kæn/.","es":"can es la última palabra: conserva su sonido completo, /kæn/."},{"en":"drive comes after it, so can is soft: /kən/.","es":"Después va drive, así que can es suave: /kən/."}]},
{"id":"weak-forms-8","level":"B1","kind":"choose","text":"This letter is for Anna.","ask":{"en":"Listen. What did you hear?","es":"Escucha. ¿Qué oíste?"},"options":["This letter is for Anna.","This letter is to Anna.","This letter is from Anna."],"answer":0,"feedback":[{"en":"for is short and soft: /fər/. Anna will read it.","es":"for es corta y suave: /fər/. La va a leer Anna."},{"en":"to starts with t. Here you hear f and r: for.","es":"to empieza con t. Aquí se oye f y r: for."},{"en":"from has an m. Here there is no m: for.","es":"from tiene una m. Aquí no hay m: for."}],"listen":true,"hidden":true,"focus":"for"}
]}
```

## Content: four more items for `ship-sheep`
File order: 1, 2, 8, 3, 4, 9, 5, 6, 10, 7, 11.
```json
[
{"id":"ship-sheep-8","level":"A2","kind":"choose","text":"ship","ask":{"en":"Listen. What did you hear?","es":"Escucha. ¿Qué oíste?"},"options":["ship","sheep","shape"],"answer":0,"feedback":[{"en":"Short and relaxed: /ɪ/.","es":"Corta y relajada: /ɪ/."},{"en":"sheep is longer: /iː/. Listen to the two.","es":"sheep es más larga: /iː/. Escucha las dos."},{"en":"shape has two sounds together: /eɪ/, as in day.","es":"shape tiene dos sonidos juntos: /eɪ/, como en day."}],"listen":true,"hidden":true},
{"id":"ship-sheep-9","level":"A2","kind":"choose","text":"seat","ask":{"en":"Listen. What did you hear?","es":"Escucha. ¿Qué oíste?"},"options":["sit","seat","set"],"answer":1,"feedback":[{"en":"sit is shorter: /ɪ/. Listen to the two.","es":"sit es más corta: /ɪ/. Escucha las dos."},{"en":"Long, with the lips wide: /iː/.","es":"Larga, con los labios estirados: /iː/."},{"en":"set has /e/, with the mouth more open.","es":"set lleva /e/, con la boca más abierta."}],"listen":true,"hidden":true},
{"id":"ship-sheep-10","level":"A2","kind":"choose","text":"sheep","ask":{"en":"Listen. What did you hear?","es":"Escucha. ¿Qué oíste?"},"options":["ship","sheep","shape"],"answer":1,"feedback":[{"en":"ship is shorter: /ɪ/. Listen to the two.","es":"ship es más corta: /ɪ/. Escucha las dos."},{"en":"Long, with the lips wide: /iː/.","es":"Larga, con los labios estirados: /iː/."},{"en":"shape has two sounds together: /eɪ/, as in day.","es":"shape tiene dos sonidos juntos: /eɪ/, como en day."}],"listen":true,"hidden":true},
{"id":"ship-sheep-11","level":"A2","kind":"choose","text":"sit","ask":{"en":"Listen. What did you hear?","es":"Escucha. ¿Qué oíste?"},"options":["sit","seat","set"],"answer":0,"feedback":[{"en":"Short and relaxed: /ɪ/.","es":"Corta y relajada: /ɪ/."},{"en":"seat is longer: /iː/. Listen to the two.","es":"seat es más larga: /iː/. Escucha las dos."},{"en":"set has /e/, with the mouth more open.","es":"set lleva /e/, con la boca más abierta."}],"listen":true,"hidden":true}
]
```
