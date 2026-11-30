# Below Zero Recording Script

One take, straight down the page: 334 lines, about 15 minutes. [`../cut-recording.ps1`](../cut-recording.ps1) cuts the take into one MP3 per line in this folder, named by its ID. The tool then plays a sentence from the clips when every piece of it is recorded, and adds its own pauses at punctuation. [`clips.tsv`](clips.tsv) is the list both use; it matches `SAY` in `index.html` (the checks page fails if a sentence the tool says has no clip).

## Three rules

1. Read the big words, one line at a time. Breathe between lines.
2. Fumbled? Say "cancel" and read the line again.
3. Rest between groups as long as you like.

Record 48 kHz, 24-bit, mono, one file, no processing. Save it as `Below Zero raw - full run.wav`.

## Cutting it

```
powershell -ExecutionPolicy Bypass -File cut-recording.ps1 -Raw "<path>\Below Zero raw - full run.wav" -Model "<path>\ggml-base.en.bin"
```

- `-Model` matches each stretch to its line by its words, with a whisper.cpp model that runs on this computer. It handles a spoken "cancel," re-reads, and lines split by a pause.
- The report and a listening page land in `Below Zero cut check` next to the raw file. `-DryRun` reports only; `-Force` replaces clips already here.

### How the 29 November 2026 recording was cut

The take was read fast and soft in places, so it took several passes, combined:

1. `cut-recording.ps1 -DryRun` three times on `Below Zero.wav` (`-LineGap 0.4`; `-LineGap 0.15`; `-LineGap 0.15 -Quiet -38`, which keeps softly read numbers). Each run saves its matches.
2. Two pickup files of the lines still missing, each with `-Only <ids> -LineGap 0.3 -Noise -45` (or `0.12` for lines read close together).
3. `fill-gaps.ps1` places clips between good neighbors by transcribing each gap whole (number clips must match exactly).
4. `matches-fix.csv` in the check folder holds three hand fixes (a clip that ran into its neighbor, and one cut short).
5. `combine-runs.ps1 -Gain 4.9 -LiftNumbers 5 -Force` takes each clip from its best match (ties go to the shorter take), sets pickups to the level of main-take clips of the same kind, lifts the numbers 5 dB to sit level with the sentences, raises everything 4.9 dB, and cuts the MP3s. All plain volume, no EQ or compression.

Pickups 4 (`Below Zero PickUps 4.wav`, 29 November 2026) re-reads 36 lines: the three setup lines, the three narrator lines with "and" in their numbers, and all 30 character lines in each character's own voice. It was matched with `-Only <the 36 ids, in sheet order> -LineGap 0.3 -Noise -45`. Two hand fixes in `matches-fix.csv` keep the cancelled attempts out of the Shallow and Middle setup lines. Then:

```
combine-runs.ps1 -Raw "<path>\Below Zero.wav" -Prefer "Below Zero PickUps 4.wav" -EQ "highpass=f=60:poles=2,equalizer=f=120.1:t=q:w=12:g=-30,equalizer=f=120.1:t=q:w=12:g=-15,equalizer=f=240.2:t=q:w=15:g=-15,equalizer=f=152.3:t=q:w=15:g=-12" -EQFor "Below Zero PickUps 4.wav" -Gain 4.9 -LiftNumbers 5 -Force
```

- `-Prefer` makes the take-4 reads replace the older ones, even where the older words matched a little better.
- `-EQ`, at Jon's request (30 November 2026), applies to the take-4 clips only: a neighbor's machine left a steady 120 Hz hum in that take, about 30 dB above the room, with weaker tones at 152 and 240 Hz. The filter notches those few hertz out and rolls off below 60 Hz, under the voice. The earlier takes don't have the hum and get no EQ.

## 1. The narrator (29)

**Read:** Calm and dry, a little wry. Lines that start with a small letter finish a sentence.

| File | Say |
|---|---|
| `hello-shallow.mp3` | Five characters, five rules. Each one tries four hundred and three minus one hundred and fifty-six. Adding back decides who is right. |
| `job-shallow.mp3` | Pip, Bunny and Owl are right every time, in different ways. Crab and Magpie only look right. Find out when their rules break, and fix them. |
| `why-shallow-crab.mp3` | Smaller from bigger throws away the regrouping. When the top digit is too small, you have to trade from the next column. |
| `why-shallow-magpie.mp3` | Zero on top does not mean copy the bottom. It means trade from the next column, just like any small top digit. |
| `fix-win-shallow.mp3` | Card B passes all eight. That is regrouping: when a top digit is too small, trade from the next column. |
| `all-shallow.mp3` | every problem from one minus zero to nine hundred and ninety-nine minus nine hundred and ninety-eight |
| `pattern-shallow-regroup.mp3` | a column needs regrouping (the top digit is smaller) |
| `pattern-shallow-zero-top.mp3` | a column has zero on top and a bigger digit under it |
| `hello-middle.mp3` | Four characters, four rules. It was three degrees, and it dropped five degrees. Each one says what the temperature is now. Adding back decides. |
| `job-middle.mp3` | Bunny and Owl are right every time. Find out when Pip's rule and Crab's rule break, and fix them. |
| `setup-middle.mp3` | These numbers are temperatures, in degrees Celsius. At zero degrees, a puddle freezes, so below zero means colder than freezing. (Added 29 November 2026: said before degrees first appear at the Middle depth.) |
| `setup-shallow.mp3` | These are whole numbers, up to nine hundred and ninety-nine. Subtracting tells you how far apart two numbers are, like the distance between two mile markers on a road. (Added 29 November 2026.) |
| `setup-deep.mp3` | These numbers are integers: whole numbers, zero, and their negatives. Negative numbers sit to the left of zero on the number line, like the floors below ground in an elevator. (Added 29 November 2026.) |
| `why-middle-pip.mp3` | A temperature can keep dropping below zero. Zero is not the bottom of a thermometer. |
| `why-middle-crab.mp3` | Sizes alone throw away which side of zero you are on. |
| `fix-win-middle.mp3` | Card C passes all eight. That is Bunny's rule. Below zero is real, and direction matters. |
| `all-middle.mp3` | every pair of different temperatures from negative ten degrees to ten degrees |
| `pattern-middle-below-or-second.mp3` | the answer is below zero, or the second temperature is below zero |
| `pattern-middle-neg-or-opp.mp3` | the answer is below zero, or the two temperatures are on opposite sides of zero |
| `hello-deep.mp3` | Five characters, five rules. Each one tries negative six minus negative two. Adding back decides who is right. |
| `job-deep.mp3` | Bunny and Owl are right every time. Pip, Crab and Magpie each work sometimes. Find out when their rules break, and fix them. |
| `why-deep-pip.mp3` | Pip treats negative four like four. Subtracting negative four means hopping the other way. That is Owl's rule: turn the second number around. |
| `why-deep-magpie.mp3` | Two minus signs make a plus is only true when the minus signs are next to each other: a minus negative b. Not when the first number is negative. |
| `why-deep-crab.mp3` | Sizes alone throw away the direction. Direction is the whole point below zero. |
| `fix-win-deep.mp3` | Card B passes all eight. Hop back for a positive, hop forward for a negative. That is Owl's rule: add the opposite. |
| `all-deep.mp3` | all four hundred and forty-one problems from negative ten minus negative ten to ten minus ten |
| `pattern-deep-second-neg.mp3` | the second number is negative |
| `pattern-deep-first-neg.mp3` | the first number is negative |
| `pattern-deep-neg-or-opp.mp3` | the right answer is negative, or the two numbers have opposite signs |

## 2. Numbers and math words (116)

**Read:** Level and crisp. These get joined to other clips, so no rise and no drop. Numbers over 100 get "and" only before a lone digit, like "four hundred and nine" (but "two hundred ten" and "four hundred fifty-six"): the tool adds the "and" clip itself.

zero (`n0`) · one (`n1`) · two (`n2`) · three (`n3`) · four (`n4`) · five (`n5`) · six (`n6`) · seven (`n7`) · eight (`n8`) · nine (`n9`) · ten (`n10`) · eleven (`n11`) · twelve (`n12`) · thirteen (`n13`) · fourteen (`n14`) · fifteen (`n15`) · sixteen (`n16`) · seventeen (`n17`) · eighteen (`n18`) · nineteen (`n19`) · twenty (`n20`) · twenty-one (`n21`) · twenty-two (`n22`) · twenty-three (`n23`) · twenty-four (`n24`) · twenty-five (`n25`) · twenty-six (`n26`) · twenty-seven (`n27`) · twenty-eight (`n28`) · twenty-nine (`n29`) · thirty (`n30`) · thirty-one (`n31`) · thirty-two (`n32`) · thirty-three (`n33`) · thirty-four (`n34`) · thirty-five (`n35`) · thirty-six (`n36`) · thirty-seven (`n37`) · thirty-eight (`n38`) · thirty-nine (`n39`) · forty (`n40`) · forty-one (`n41`) · forty-two (`n42`) · forty-three (`n43`) · forty-four (`n44`) · forty-five (`n45`) · forty-six (`n46`) · forty-seven (`n47`) · forty-eight (`n48`) · forty-nine (`n49`) · fifty (`n50`) · fifty-one (`n51`) · fifty-two (`n52`) · fifty-three (`n53`) · fifty-four (`n54`) · fifty-five (`n55`) · fifty-six (`n56`) · fifty-seven (`n57`) · fifty-eight (`n58`) · fifty-nine (`n59`) · sixty (`n60`) · sixty-one (`n61`) · sixty-two (`n62`) · sixty-three (`n63`) · sixty-four (`n64`) · sixty-five (`n65`) · sixty-six (`n66`) · sixty-seven (`n67`) · sixty-eight (`n68`) · sixty-nine (`n69`) · seventy (`n70`) · seventy-one (`n71`) · seventy-two (`n72`) · seventy-three (`n73`) · seventy-four (`n74`) · seventy-five (`n75`) · seventy-six (`n76`) · seventy-seven (`n77`) · seventy-eight (`n78`) · seventy-nine (`n79`) · eighty (`n80`) · eighty-one (`n81`) · eighty-two (`n82`) · eighty-three (`n83`) · eighty-four (`n84`) · eighty-five (`n85`) · eighty-six (`n86`) · eighty-seven (`n87`) · eighty-eight (`n88`) · eighty-nine (`n89`) · ninety (`n90`) · ninety-one (`n91`) · ninety-two (`n92`) · ninety-three (`n93`) · ninety-four (`n94`) · ninety-five (`n95`) · ninety-six (`n96`) · ninety-seven (`n97`) · ninety-eight (`n98`) · ninety-nine (`n99`) · one hundred (`h1`) · two hundred (`h2`) · three hundred (`h3`) · four hundred (`h4`) · five hundred (`h5`) · six hundred (`h6`) · seven hundred (`h7`) · eight hundred (`h8`) · nine hundred (`h9`) · one thousand (`k1`) · negative (`neg`) · degrees (`deg`) · degree (`deg1`) · minus (`op-minus`) · plus (`op-plus`) · equals (`op-equals`)

## 3. Lead-ins (64)

**Read:** A number comes next. Keep your voice up at the end.

| File | Say | In the tool |
|---|---|---|
| `i-count-back-by-ones-from.mp3` | I count back by ones from | I count back by ones from 2. 1 hop later, I land on 1. |
| `hops-later-i-land-on.mp3` | hops later, I land on | I count back by ones from 403. 156 hops later, I land on 247. |
| `start-at.mp3` | Start at | Start at 247 and add back 156. |
| `and-add-back.mp3` | and add back | Start at 2 and add back 1. You land on 3, the first number. It checks. |
| `you-land-on.mp3` | You land on | Start at 2 and add back 1. You land on 3, the first number. It checks. |
| `from.mp3` | From | From 0, I jump +1 to 1. That is 1. |
| `i-jump.mp3` | I jump | From 156, I jump +4 to 160, +40 to 200. |
| `to.mp3` | to | From 156, I jump +4 to 160, +40 to 200. |
| `that-is.mp3` | That is | From 0, I jump +1 to 1. That is 1. |
| `add.mp3` | Add | Add 9 to both: 11 − 10. Same gap, friendlier numbers. That is 1. |
| `and.mp3` | and | Ones: 3 and 6, smaller from bigger: 3. |
| `so.mp3` | So | Ones: 1 and 0: 1. So 1. |
| `not.mp3` | not | You land on 13, not −3. It does not check. |
| `is-on-top-so-i-write-the.mp3` | is on top, so I write the | In the ones, 0 is on top, so I write the 1. The rest is normal. So 11. |
| `pip-says.mp3` | Pip says | Pip says 0°. It does not check. |
| `bunny-says.mp3` | Bunny says | Bunny says 2°. It checks. |
| `owl-says.mp3` | Owl says | Owl says 2°. It checks. |
| `crab-says.mp3` | Crab says | Crab says 2°. It does not check. |
| `magpie-says.mp3` | Magpie says | Magpie says 8. It does not check. |
| `none-of-the-rules-here-gives.mp3` | None of the rules here gives | None of the rules here gives 8. |
| `crabs-rule-and-magpies-rule-both-say.mp3` | Crab's rule and Magpie's rule both say | Crab's rule and Magpie's rule both say 15. |
| `the-mystery-would-not-say.mp3` | The mystery would not say | The mystery would not say 9. Look at its three answers again. |
| `the-mystery-says.mp3` | The mystery says | The mystery says 8. Now, whose rule gives that? |
| `magpies-rule-says.mp3` | Magpie's rule says | Magpie's rule says 9 for 3 − (−6). The mystery said 3. |
| `for.mp3` | for | Crab's rule says 3 for 4 − 7. The mystery said −3. |
| `the-mystery-said.mp3` | The mystery said | Crab's rule says 3 for 4 − 7. The mystery said −3. |
| `says.mp3` | says | A right rule (Bunny or Owl) says 9 for 3 − (−6). |
| `crabs-rule-says.mp3` | Crab's rule says | Crab's rule says 3 for 4 − 7. |
| `card-a-breaks-on.mp3` | Card A breaks on | Card A breaks on 6 of 8. |
| `of.mp3` | of | Card A breaks on 6 of 8. |
| `card-b-passes-all.mp3` | Card B passes all | Card B passes all 8. |
| `card-c-breaks-on.mp3` | Card C breaks on | Card C breaks on 4 of 8. |
| `card-d-breaks-on.mp3` | Card D breaks on | Card D breaks on 6 of 8. |
| `i-count-down.mp3` | I count down | I count down 1 from 1°. 0°. |
| `go-to.mp3` | Go to | Start at 0°. Go to 1°. That is 1 degree up, so 1°. |
| `degrees-down-so.mp3` | degrees down, so | That is 2 degrees down, so −2°. |
| `is.mp3` | is | 1° − 0° is 1° + 0°. |
| `go-down.mp3` | Go down | Go down 1 from 2°: 1°. |
| `degrees-up-so.mp3` | degrees up, so | That is 2 degrees up, so 2°. |
| `pips-rule-and-crabs-rule-both-say.mp3` | Pip's rule and Crab's rule both say | Pip's rule and Crab's rule both say 3°. |
| `degree-down-so.mp3` | degree down, so | That is 1 degree down, so −1°. |
| `degree-up-so.mp3` | degree up, so | That is 1 degree up, so 1°. |
| `pips-rule-says.mp3` | Pip's rule says | Pip's rule says 0° for −6 − 7. |
| `card-b-breaks-on.mp3` | Card B breaks on | Card B breaks on 3 of 8. |
| `card-c-passes-all.mp3` | Card C passes all | Card C passes all 8. |
| `and-they-agree-on.mp3` | and they agree on | The tool tried all 441 problems from −10 − (−10) to 10 − 10, and they agree on 441. |
| `hop-back.mp3` | hop back | Minus means hop back. From 0, hop back 0. I land on 0. |
| `i-land-on.mp3` | I land on | From 0, hop back 0. I land on 0. |
| `hop-to.mp3` | Hop to | Start at 1. Hop to 0. That is 1 hop back, so −1. |
| `hops-back-so.mp3` | hops back, so | That is 2 hops back, so −2. |
| `turn.mp3` | Turn | Turn 0 around to 0. 0 + 0 = 0. |
| `around-to.mp3` | around to | Turn 0 around to 0. 0 + 0 = 0. |
| `hops-forward-so.mp3` | hops forward, so | That is 2 hops forward, so 2. |
| `hop-forward-so.mp3` | hop forward, so | That is 1 hop forward, so 1. |
| `hop-back-so.mp3` | hop back, so | That is 1 hop back, so −1. |
| `hop-later-i-land-on.mp3` | hop later, I land on | I count back by ones from 2. 1 hop later, I land on 1. |
| `go-up.mp3` | Go up | Go up 0 from 1°: 1°. |
| `i-am-already-on.mp3` | I am already on | Start at 0. I am already on 0. Zero hops, so 0. |
| `zero-hops-so.mp3` | Zero hops, so | Start at 0. I am already on 0. Zero hops, so 0. |
| `the-tool-also-checked.mp3` | The tool also checked | The tool also checked every problem from 1 − 0 to 999 − 998. |
| `crabs-rule-breaks-exactly-when.mp3` | Crab's rule breaks exactly when | Crab's rule breaks exactly when a column needs regrouping (the top digit is smaller). |
| `magpies-rule-breaks-exactly-when.mp3` | Magpie's rule breaks exactly when | Magpie's rule breaks exactly when a column has 0 on top and a bigger digit under it. |
| `pips-rule-breaks-exactly-when.mp3` | Pip's rule breaks exactly when | Pip's rule breaks exactly when the second number is negative. |
| `the-tool-tried.mp3` | The tool tried | The tool tried all 441 problems from −10 − (−10) to 10 − 10, and they agree on 441. |

## 4. Short sentences (95)

**Read:** Let each one land.

| File | Say | In the tool |
|---|---|---|
| `meet-the-rules.mp3` | Meet the rules. | Meet the rules. Five characters, five rules. |
| `pips-rule.mp3` | Pip's rule. | Pip's rule: Count back by ones. |
| `add-back.mp3` | Add back. | Add back. Start at 8 and add back 1. |
| `the-first-number.mp3` | the first number. | You land on 3, the first number. It checks. |
| `it-checks.mp3` | It checks. | You land on 3, the first number. It checks. |
| `bunnys-rule.mp3` | Bunny's rule. | Bunny's rule: How far, and which way, from the second number to the first? |
| `owls-rule.mp3` | Owl's rule. | Owl's rule: Minus means add the opposite. |
| `to-both.mp3` | to both. | Add 9 to both: 11 − 10. |
| `same-gap-friendlier-numbers.mp3` | Same gap, friendlier numbers. | Add 9 to both: 11 − 10. Same gap, friendlier numbers. That is 1. |
| `crabs-rule.mp3` | Crab's rule. | Crab's rule: Sizes only. Take the smaller from the bigger. |
| `ones.mp3` | Ones. | Ones: 1 and 0: 1. So 1. |
| `smaller-from-bigger.mp3` | smaller from bigger. | Sizes only: 9 and 9. Smaller from bigger: 0. |
| `tens.mp3` | Tens. | Tens: 1 and 1: 0. So 1. |
| `hundreds.mp3` | Hundreds. | Hundreds: 1 and 1: 0. So 1. |
| `it-does-not-check.mp3` | It does not check. | You land on 13, not −3. It does not check. |
| `magpies-rule.mp3` | Magpie's rule. | Magpie's rule: Two minus signs make a plus. |
| `in-the-tens.mp3` | In the tens. | In the tens, 0 is on top, so I write the 9. |
| `the-rest-is-normal.mp3` | The rest is normal. | In the ones, 0 is on top, so I write the 1. The rest is normal. So 11. |
| `your-job.mp3` | Your job. | Your job. Bunny and Owl are right every time. |
| `type-your-answer-and-tap-check-it.mp3` | Type your answer and tap Check it. | Type your answer and tap Check it. |
| `that-is-pips-rule-bunnys-rule-and.mp3` | That is Pip's rule, Bunny's rule and Owl's rule. | That is Pip's rule, Bunny's rule and Owl's rule. From 45, I jump +5 to 50. |
| `crab-and-magpie-get-this-one-right.mp3` | Crab and Magpie get this one right too. | Crab and Magpie get this one right too. Their rules just happen to work here. |
| `their-rules-just-happen-to-work-here.mp3` | Their rules just happen to work here. | Pip and Magpie get this one right too. Their rules just happen to work here. |
| `thats-crabs-rule.mp3` | That's Crab's rule. | That's Crab's rule. Sizes only: 5 and 6. |
| `bunnys-way.mp3` | Bunny's way. | Bunny's way. From 27, I jump +3 to 30, +4 to 34. That is 7. |
| `in-the-ones.mp3` | In the ones. | In the ones, 0 is on top, so I write the 1. |
| `thats-magpies-rule.mp3` | That's Magpie's rule. | That's Magpie's rule. 2 minus signs. That makes a plus. |
| `problems-checked.mp3` | problems checked. | 6 problems checked. Every answer got added back, right or wrong. |
| `every-answer-got-added-back-right-or.mp3` | Every answer got added back, right or wrong. | 6 problems checked. Every answer got added back, right or wrong. That is the habit. |
| `that-is-the-habit.mp3` | That is the habit. | Every answer got added back, right or wrong. That is the habit. |
| `magpie-gets-this-one-right-too.mp3` | Magpie gets this one right too. | Magpie gets this one right too. That rule just happens to work here. |
| `that-rule-just-happens-to-work-here.mp3` | That rule just happens to work here. | Pip gets this one right too. That rule just happens to work here. |
| `look-at-what-the-mystery-does-in.mp3` | Look at what the mystery does in each column. | Look at what the mystery does in each column. Then predict. |
| `then-predict.mp3` | Then predict. | Look at what the mystery does in each column. Then predict. |
| `look-at-its-three-answers-again.mp3` | Look at its three answers again. | The mystery would not say 9. Look at its three answers again. |
| `is-the-right-answer-but-the-mystery.mp3` | is the right answer, but the mystery does not follow a right rule here. | 5 is the right answer, but the mystery does not follow a right rule here. |
| `predict-what-it-would-say.mp3` | Predict what it would say. | The mystery does not follow a right rule here. Predict what it would say. |
| `now-whose-rule-gives-that.mp3` | Now, whose rule gives that? | The mystery says 8. Now, whose rule gives that? |
| `try-another-rule.mp3` | Try another rule. | The mystery said −3. Try another rule. |
| `a-right-rule.mp3` | A right rule | A right rule (Bunny or Owl) says 9 for 3 − (−6). |
| `pip-bunny-or-owl.mp3` | Pip, Bunny or Owl | A right rule (Pip, Bunny or Owl) says 96 for 170 − 74. |
| `it-was-crab.mp3` | It was Crab. | It was Crab. Sizes only. Take the smaller from the bigger. |
| `yes.mp3` | Yes. | Yes. The mystery says 5. You have its rule in your head. |
| `you-have-its-rule-in-your-head.mp3` | You have its rule in your head. | The mystery says 5. You have its rule in your head. Now name it. |
| `now-name-it.mp3` | Now name it. | You have its rule in your head. Now name it. |
| `it-was-magpie.mp3` | It was Magpie. | It was Magpie. Two minus signs make a plus. |
| `all-mysteries-solved.mp3` | All mysteries solved. | All mysteries solved. You predicted a rule from the outside. |
| `you-predicted-a-rule-from-the-outside.mp3` | You predicted a rule from the outside. | All mysteries solved. You predicted a rule from the outside. |
| `that-is-how-you-spot-it-in.mp3` | That is how you spot it in your own work, too. | You predicted a rule from the outside. That is how you spot it in your own work, too. |
| `you-broke-crabs-rule.mp3` | You broke Crab's rule! | You broke Crab's rule! Fine. Sometimes you have to regroup. |
| `find-two-more-breaks-then-look-for.mp3` | Find two more breaks, then look for what they share. | Find two more breaks, then look for what they share. |
| `that-pattern-fits-every-test-on-your.mp3` | That pattern fits every test on your board. | That pattern fits every test on your board. The tool also checked every problem from 1 − 0 to 999 − 998. |
| `some-of-your-tests-do-not-fit.mp3` | Some of your tests do not fit that pattern. | Some of your tests do not fit that pattern. Look at the highlighted ones. |
| `look-at-the-highlighted-ones.mp3` | Look at the highlighted ones. | Look at the highlighted ones. The pattern would put them in the other column. |
| `the-pattern-would-put-them-in-the.mp3` | The pattern would put them in the other column. | Look at the highlighted ones. The pattern would put them in the other column. |
| `no-zeros-on-top-so-i-subtract.mp3` | No zeros on top, so I subtract as usual. | No zeros on top, so I subtract as usual. So 1. |
| `you-broke-magpies-rule.mp3` | You broke Magpie's rule! | You broke Magpie's rule! Zero is not nothing. Noted. |
| `pick-a-card-and-test-it.mp3` | Pick a card and test it. | I would like a rule that works below zero. Pick a card and test it. |
| `pick-a-card-first-then-tap-a.mp3` | Pick a card first, then tap a problem to see it on the line. | Pick a card first, then tap a problem to see it on the line. |
| `tap-a-problem-marked-breaks-to-see.mp3` | Tap a problem marked "breaks" to see it on the line. | Card A breaks on 6 of 8. Tap a problem marked "breaks" to see it on the line. |
| `card-a.mp3` | Card A. | Card A: 7 − 3 = 4. |
| `card-b.mp3` | Card B. | Card B: 7 − 3 = 4. |
| `card-c.mp3` | Card C. | Card C: −3 − 5 = 2. |
| `card-d.mp3` | Card D. | Card D: −3 − 5 = 2. |
| `pip.mp3` | Pip. | Pip: 398 hops. |
| `hops.mp3` | hops. | Pip: 398 hops. |
| `bunny.mp3` | Bunny. | Bunny: 2 jumps. |
| `jumps.mp3` | jumps. | Bunny: 2 jumps. |
| `owl.mp3` | Owl. | Owl: one slide. |
| `one-slide.mp3` | one slide. | Owl: one slide. Add 2 to both: 405 − 400. |
| `three-right-rules.mp3` | Three right rules. | Three right rules. Some are much faster here. |
| `some-are-much-faster-here.mp3` | Some are much faster here. | Three right rules. Some are much faster here. |
| `when-the-two-numbers-are-close-counting.mp3` | When the two numbers are close, counting up or sliding both numbers beats counting back by ones. | When the two numbers are close, counting up or sliding both numbers beats counting back by ones. |
| `but-a-drop-stops-at-zero.mp3` | but a drop stops at zero. | I count down 9 from 0°, but a drop stops at zero. So 0°. |
| `sizes-only.mp3` | Sizes only. | Sizes only: 9 and 9. Smaller from bigger: 0. |
| `use-plus-minus-for-a-number-below-zero.mp3` | Use plus-minus for a number below zero. | Type your answer and tap Check it. Use ± for a number below zero. |
| `that-is-bunnys-rule-and-owls-rule.mp3` | That is Bunny's rule and Owl's rule. | That is Bunny's rule and Owl's rule. Start at −4. Hop to −5. |
| `pip-and-crab-get-this-one-right.mp3` | Pip and Crab get this one right too. | Pip and Crab get this one right too. Their rules just happen to work here. |
| `thats-pips-rule.mp3` | That's Pip's rule. | That's Pip's rule. I count down 7 from 2°, but a drop stops at zero. |
| `crab-gets-this-one-right-too.mp3` | Crab gets this one right too. | Crab gets this one right too. That rule just happens to work here. |
| `look-for-what-the-mystery-does-with.mp3` | Look for what the mystery does with zero, the signs and the sizes. | Look for what the mystery does with zero, the signs and the sizes. Then predict. |
| `bunny-or-owl.mp3` | Bunny or Owl | A right rule (Bunny or Owl) says 9 for 3 − (−6). |
| `it-was-pip.mp3` | It was Pip. | It was Pip. Count down, but a drop stops at zero. |
| `you-broke-pips-rule.mp3` | You broke Pip's rule! | You broke Pip's rule! Huh. It can get colder than zero. |
| `two-ways-same-answer.mp3` | Two ways, same answer. | Two ways, same answer. Bunny measures the gap. Owl adds the opposite. |
| `bunny-measures-the-gap.mp3` | Bunny measures the gap. | Two ways, same answer. Bunny measures the gap. Owl adds the opposite. |
| `owl-adds-the-opposite.mp3` | Owl adds the opposite. | Bunny measures the gap. Owl adds the opposite. |
| `minus-means-hop-back.mp3` | Minus means hop back. | Minus means hop back. From 0, hop back 0. I land on 0. |
| `minus-signs.mp3` | minus signs. | 2 minus signs. That makes a plus. 9 + 0 = 9. |
| `that-makes-a-plus.mp3` | That makes a plus. | 2 minus signs. That makes a plus. 9 + 0 = 9. |
| `pip-crab-and-magpie-get-this-one.mp3` | Pip, Crab and Magpie get this one right too. | Pip, Crab and Magpie get this one right too. Their rules just happen to work here. |
| `pip-gets-this-one-right-too.mp3` | Pip gets this one right too. | Pip gets this one right too. That rule just happens to work here. |
| `pip-and-magpie-get-this-one-right.mp3` | Pip and Magpie get this one right too. | Pip and Magpie get this one right too. Their rules just happen to work here. |
| `only-one-minus-sign-so-i-subtract.mp3` | Only one minus sign, so I subtract as usual. | Only one minus sign, so I subtract as usual: 0. |
| `is-already-friendly.mp3` | is already friendly. | 0 is already friendly. 1 − 0 = 1. |

## 5. The characters (30)

**Read:** Dry and deadpan. Pip sincere, Crab curt, Magpie smug, Bunny patient, Owl calm.

| File | Say |
|---|---|
| `pip-shallow-rule.mp3` | Count back by ones. |
| `pip-middle-rule.mp3` | Count down, but a drop stops at zero. |
| `pip-middle-quip.mp3` | Zero is the bottom. Everyone knows that. |
| `pip-middle-broke.mp3` | Huh. It can get colder than zero. |
| `fix-ask-middle.mp3` | I would like a rule that works below zero. |
| `pip-deep-rule.mp3` | Minus means hop back the number. |
| `pip-deep-quip.mp3` | Minus means back. It has worked every day of my life. |
| `pip-deep-broke.mp3` | Huh. The pond never used to go this low. |
| `crab-shallow-rule.mp3` | In each column, take the smaller digit from the bigger digit. |
| `crab-shallow-quip.mp3` | Top or bottom, smaller from bigger. Simple. |
| `crab-shallow-broke.mp3` | Fine. Sometimes you have to regroup. |
| `fix-ask-shallow.mp3` | I would like a rule that works when a column needs regrouping. |
| `crab-middle-rule.mp3` | Sizes only. Take the smaller from the bigger. |
| `crab-middle-quip.mp3` | Above zero, below zero. Sizes are sizes. |
| `crab-middle-broke.mp3` | Fine. Which side of zero matters. |
| `crab-deep-rule.mp3` | Take the smaller size from the bigger size. Ignore the signs. |
| `crab-deep-quip.mp3` | Signs are drama. I just do sizes. |
| `crab-deep-broke.mp3` | Fine. Signs matter. Sometimes. |
| `magpie-shallow-rule.mp3` | Zero on top? Just write the bottom digit. Otherwise subtract as usual. |
| `magpie-shallow-quip.mp3` | Zero minus anything is that thing. Obviously. |
| `magpie-shallow-broke.mp3` | Zero is not nothing. Noted. |
| `magpie-deep-rule.mp3` | Two minus signs make a plus. If you see two or more, add the sizes. Otherwise subtract as usual. |
| `magpie-deep-quip.mp3` | Two minus signs? Plus. Everyone knows that. |
| `magpie-deep-broke.mp3` | Two minus signs. And yet. |
| `bunny-shallow-rule.mp3` | Count up from the second number to the first, in friendly jumps. |
| `bunny-middle-rule.mp3` | How far, and which way, from the second temperature to the first? |
| `bunny-deep-rule.mp3` | How far, and which way, from the second number to the first? |
| `owl-shallow-rule.mp3` | Add the same amount to both numbers to make the second one friendly. The gap stays the same. |
| `owl-middle-rule.mp3` | Minus means add the opposite. A drop of five degrees is adding negative five degrees. |
| `owl-deep-rule.mp3` | Minus means add the opposite. Turn the second number around, then hop. |

Recordings in this folder are all rights reserved, not under the tool's open license (see `../LICENSE`).
