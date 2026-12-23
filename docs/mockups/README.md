# Map style mock-ups

One battle in three styles, for the choice in ADR-010. These are drawings, not game screens. They are 3200 × 2136, the size of the Pad 7's screen.

| Style | Planning | Turn plays out |
| --- | --- | --- |
| A. Printed map | [a-plan](a-plan.webp) | [a-run](a-run.webp) |
| B. Painted relief | [b-plan](b-plan.webp) | [b-run](b-run.webp) |
| C. Dusk | [c-plan](c-plan.webp) | [c-run](c-run.webp) |

`source/` holds what drew them: `terrain.py` makes the landscape (numpy, scipy, Pillow), and `scene.html` draws the rest in a browser. The page needs a local web server, the three images and `geo.json` from `terrain.py`, and the Barlow Condensed, Old Standard and Spectral fonts from npm's `@fontsource`.
