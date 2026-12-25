# CLAUDE.md – Project Freedom

An offline, single-player tactical game for Android tablets, in Godot 4 and GDScript. You lead a small task force behind enemy lines: move a unit, act, see the result at once. **The game is being rebuilt (ADR-058, ADR-062, ADR-063).** The secret, simultaneous battle in the code is the old game: don't add to it.

Read `docs/GAME-DESIGN.md` before changing how the game plays, and `docs/DECISIONS.md` before changing how it is built. `docs/INTERFACE.md` says how it is controlled. `docs/PLAN.md` says which phase we are in. The rules of the old battle are in the design at tag `v0.8`.

## Rules

1. Build only what the current phase needs. Its gate is closed by Lars, not by the agent.
2. A new feature must serve a design pillar (design, section 2). If it conflicts with one, leave it out.
3. All game rules live in `game/sim/`, without nodes or scenes. The view only plays events (ADR-008).
4. The simulation is deterministic: whole numbers, a fixed order, and chance only from the saved seed.
5. Never give the AI, the forecast or the view information that its side does not have (ADR-006).
6. Work test-first in `game/sim/`. Every rule in the design has a test.
7. Units, terrain and numbers are data, not code (ADR-011).
8. Record decisions with consequences as a short ADR. When a rule changes, update the design in the same commit.
9. Ask Lars about anything that changes how the game feels.
10. For visible changes, deliver something to look at: a screenshot, web build or APK.

## Conventions

- English everywhere: code, commits and documents.
- Static types in GDScript, one class per file.
- Keep messages short. Lars often reads on a tablet.
- Fictional countries only: no real nations, leaders or symbols.

## Commands

Everything runs in Docker: `make test`, `make balance` (AI against AI), `make tour` (plays the real screen, pictures in `out/`), `make sprites` (renders the 3D units again), `make maps` (paints the menu's map pictures again, needed after changing a map), `make levels` (draws the levels of the new game again with Blender, needed after changing a file in `data/levels/`), `make web`, `make apk`. Run `test` and `tour` before every commit that touches `game/`.

GitHub Actions runs `test` and every part of the tour on each pull request. Long runs can go there too, see `.github/workflows/checks.yml`. Measure thinking time and build the APK here: the machines there differ, and the signing key is only here.
