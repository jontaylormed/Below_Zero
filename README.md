# Below Zero

Subtraction puzzles for grades 4 to 6. Every common mistake is a character with a rule. Students predict the rules, break them, and fix them, and adding back decides who is right.

**Live site:** <https://jontaylormed.github.io/Below_Zero/>

**Source:** <https://github.com/jontaylormed/Below_Zero>

**Site created by Claude and Jon Taylor.**

[![License: CC BY-NC-SA 4.0](https://img.shields.io/badge/License-CC%20BY--NC--SA%204.0-lightgrey.svg)](https://creativecommons.org/licenses/by-nc-sa/4.0/)

---

## What it does

Students' wrong answers aren't random. They follow consistent rules that work some of the time. Below Zero turns each of those rules into a character, acts it out on a number line, and checks every answer the same way: start at the answer, add back the second number, and see whether you land on the first number.

### Three depths

| Depth | Numbers | Rules that look right | Rules that are right |
|---|---|---|---|
| Shallow (grade 4) | Whole numbers to 999, on an open number line | **Crab:** smaller digit from bigger in each column (52 − 27 = 35). **Magpie:** a 0 on top means copy the bottom digit (40 − 17 = 37) | **Pip** counts back by ones (right, but slow). **Bunny** counts up in friendly jumps (403 − 398 is +2, +3). **Owl** adds the same to both numbers (403 − 156 becomes 407 − 160) |
| Middle (grade 5) | Temperatures from −10° to 10° | **Pip:** a drop stops at 0°. **Crab:** sizes only | **Bunny:** how far, and which way. **Owl:** add the opposite |
| Deep (grade 6) | Integers from −10 to 10 | **Pip:** minus means hop back, so 4 − (−4) = 0. **Crab:** sizes only. **Magpie:** two minus signs make a plus, so −3 − 5 = 8 | **Bunny:** how far, and which way. **Owl:** add the opposite |

### Five activities at every depth

| Activity | What the student does |
|---|---|
| Watch the opener | A roll call: every character tries the same problem, each answer is added back, and a summary shows who checked |
| Your turn | Solves a problem. A wrong answer that matches a rule is named as that rule ("That's Crab's rule"), not as the student, and both are named when two rules agree |
| Mystery character | Sees three answers from a hidden rule, predicts its next answer, then names the rule |
| Break the rule | Builds problems until a rule fails, sorts them into "checks" and "breaks," then picks the pattern. A wrong pattern gets a counterexample |
| Fix the rule | Tests four fixes on eight problems. Exactly one passes, and then the right rules are compared |

The **For teachers** page has the learning targets, a 10-minute small-group routine, and **Make a mystery**, where a teacher or student builds a mystery for the group. The tool refuses sets that two rules would answer the same way.

## Who it's for

Grades 4 to 6, and students in intervention who rely on "keep, change, change" or "smaller from bigger" without a picture behind it.

Common Core State Standards for Mathematics:

| Standard | What it asks |
|---|---|
| 4.NBT.4 | Fluently add and subtract multi-digit whole numbers using the standard algorithm |
| 6.NS.5 | Understand positive and negative numbers in real-world contexts such as temperature (the middle depth is a grade-5 preview) |
| 6.NS.7 | Understand ordering and absolute value of rational numbers |
| 7.NS.1c | Understand subtraction as adding the additive inverse, and the distance between two numbers as the absolute value of their difference (the deep depth is intervention or extension in grade 6) |
| MP3 | Construct viable arguments and critique the reasoning of others |

## How it teaches

- **See it first.** Every rule is acted out on a number line, right or wrong.
- **Structure before numbers.** Students work out a rule from its answers and predict what it will say next before they name it.
- **Check every claim.** The tool never just says right or wrong. Adding back decides, and students see it happen.
- **No one feels remedial.** A wrong answer is named as a character's rule, and every wrong rule works some of the time. "Show Bunny's way" is always there.

Comparing solution methods side by side (Rittle-Johnson & Star, 2007) and explaining incorrect examples (Booth, Lange, Koedinger & Newton, 2013) are the research ideas behind the design.

## How the math was checked

- **Checks page:** [`checks.html`](https://jontaylormed.github.io/Below_Zero/checks.html) runs 97 checks in the browser. All 97 pass. They cover:
  - every rule at every depth against the page's own arithmetic on every problem: 499,500 at the shallow depth (1 − 0 to 999 − 998), 420 at the middle depth and 441 at the deep depth;
  - the right rules: right on every problem;
  - each wrong rule's pattern: it breaks exactly when its pattern says, on every problem, and every wrong pattern has a counterexample;
  - Fix the rule: exactly one card passes, and it is right on every problem;
  - 60 mystery sets per depth: the three answers fit exactly one rule, and the prediction is never the right answer;
  - each opener: every wrong rule gives its own wrong answer;
  - all five activities played through the real buttons at every depth;
  - color contrast and a scan for outside requests and stored data.
- **Found while checking:**
  - On a to-scale line from 0 to 403, Bunny's +2 and +3 jumps were a few pixels wide. The shallow depth now uses an open number line, as drawn in class: not to scale, with only the key numbers marked.
  - For 403 − 158, Crab's rule and Magpie's rule both give 355. The tool names both instead of guessing which one the student used.
- **Known limits:**
  - Subtraction only.
  - Not yet tried with students.
  - "Smaller digit from bigger" is widely reported as a common column-subtraction mistake (Brown & Burton, 1978); check the original before quoting a ranking.

## Accessibility

- **Keyboard:** answers are typed and checked with Enter; every button, card and stepper works with Tab and Enter.
- **Read aloud:** off by default for older students. Every explanation has a speaker button, and Read aloud in the menu reads each new explanation. Sentences play in a recorded voice once the clips are in `audio/` (see [`audio/README.md`](audio/README.md)); until then, and for any sentence missing a clip, the device voice reads it.
- **Screen readers:** explanations and the opener's roll call are announced through live regions.
- **Color is never the only signal:** every add-back says "checks" or "lands on …" in words.
- **Contrast:** text is 7.2:1 or better; drawings are 3:1 or better.
- **Motion:** animations shorten when the device asks for reduced motion.
- **Font:** Atkinson Hyperlegible, a typeface drawn for low-vision readers.

## Privacy

No accounts, no scores, no tracking, no cookies and no stored data. The page makes no network requests.

## Running it

Open `index.html` in any modern browser. It works offline.

To run the checks on your own computer, serve the folder and open the checks page:

```
powershell -ExecutionPolicy Bypass -File serve.ps1
```

Then go to <http://localhost:8791/checks.html>. Before publishing a change, run `check-build.ps1`. It fails if a network call, stored data or an outside file sneaks in.

**Publishing:** GitHub Pages, deployed from the `main` branch at the repository root.

## License

- **Text, code, puzzles, characters and drawings:** [CC BY-NC-SA 4.0](LICENSE).
- **Atkinson Hyperlegible,** Braille Institute of America: [SIL Open Font License 1.1](fonts/OFL-atkinsonhyperlegible.txt).
