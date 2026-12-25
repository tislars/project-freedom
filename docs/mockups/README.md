# Map style mock-ups

One battle in three styles, for the choice in ADR-010. These are drawings, not game screens. They are 3200 × 2136, the size of the Pad 7's screen.

| Style | Planning | Turn plays out |
| --- | --- | --- |
| A. Printed map | [a-plan](a-plan.webp) | [a-run](a-run.webp) |
| B. Painted relief | [b-plan](b-plan.webp) | [b-run](b-run.webp) |
| C. Dusk | [c-plan](c-plan.webp) | [c-run](c-run.webp) |

Lars chose B, with calmer fields, lighter arrows and 3D units (ADR-013):

| Units | Planning | Turn plays out | Zoomed in |
| --- | --- | --- | --- |
| **3D models (chosen direction)** | [d-plan](d-plan.webp) | [d-run](d-run.webp) | [d-zoom](d-zoom.webp) |
| Flat symbols, for comparison | [e-plan](e-plan.webp) | [e-run](e-run.webp) | [e-zoom](e-zoom.webp) |

`source/` holds what drew them: `terrain.py` makes the landscape (numpy, scipy, Pillow), `models.html` builds the 3D units (three.js), `sprites.js` saves them as images in `sprites/`, and `scene.html` draws the rest in a browser. The page needs a local web server, the sprites, the images and `geo.json` from `terrain.py`, and the Barlow Condensed, Old Standard and Spectral fonts from npm's `@fontsource`.

## Life size

A sample for ADR-063: [picture](village.webp), `source/village.html`. You pan over a village, send four soldiers, and see guards walk and look. Lars approved the scale and the walking soldiers, **not the art style**. It opens in a browser by itself, but needs the internet for three.js.
