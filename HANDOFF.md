# Handover, 26 December 2026

For the Claude Code session that goes on with the 15 ideas of `docs/feature-discovery.md`. This branch is only for this file: don't merge it.

## What Lars decided

- All 15 ideas may be built, each as its own pull request, with several agents at once where that helps.
- Claude may merge pull requests itself. So far that was only done when **all** checks on GitHub had passed. Squash, title with the number.
- Publishing a release stays his (CLAUDE.md).
- He played, and sneaking felt safe. He likes challenging games. Winning and losing should both matter in later missions.

## Where it is

| Idea | State |
| --- | --- |
| 15 He keeps looking | Merged, #233, ADR-087 |
| 1 Every result echoes | Merged, #234, ADR-088 |
| 3 They learn | Merged, #235, ADR-089 |
| 2 Together | Merged, #236, ADR-090 |
| 11 The diary | **Draft #237**, `feature/diary`, ADR-092. Nearly done |
| 6 Choose your road | **Draft #238**, `feature/road`, ADR-091. Only the measurement and a last check |
| 4 Another six | **Draft #239**, `feature/six`, ADR-094. Nearly done |
| 7 The officer | Branch `feature/officer`, ADR-093. The rule works, he is in no mission yet |
| 8 The village works for you | Branch `feature/village`, ADR-095. Only the bell, partly |
| 9 A different day | Branch `feature/day`, ADR-096. First rules only |
| 5 The patrol workshop | Not started |
| 10 Loose ends | Not started |
| 12 The dog | Not started. Needs new pictures |
| 13 Smoke | Not started |
| 14 The borrowed coat | Not started. The design rules disguises out. Lars was told that this pull request stays open for him |

**Order that makes sense:** finish #237, #238 and #239 one by one. All three touch the campaign screen, so merge main into the next one after each. Then the officer, the village, the day, and the ideas that weren't started.

## Good to know

- The three drafts and three branches have main up to #236 in them. ADR numbers 91 to 96 are given out, so `docs/DECISIONS.md` conflicts each time: keep all of them, in order.
- Several long test files (`look`, `routes`, `whole`) hit the 300 s limit of `test.sh` when the machine is busy. Run them alone, or trust the checks on GitHub.
- Tour parts next to each other need a lot of memory. Run one at a time on a small machine.
- `Mission.VERSION` is 7 since #233.
- None of the new rules has been played by a person or on a tablet.

## `feature/road`


**Done:** rules, data, second texts, echoes per way, map and panel, tests, tour checks, docs, ADR.

**Left, in order:**
1. Measure, 10 campaigns each: `ROAD=first` and `ROAD=second` with `OUT=/tmp/road-$ROAD GAMES=10 JOBS=1 MAPS=campaign WAYS="quiet mixed open" game/tools/balance.sh`. Stopped before a result.
2. Put the numbers in ADR-091, in place of "Not measured yet".
3. Merge main again, run the tests, write the pull request text, push. Pictures are in the old session (gone; the tour makes them again).

**Tests:** none failing. After the merge: test_campaign*, test_mission_job and test_old_saves, 133 passed. Tour: comfort 82 ok, campaign 213 ok. Not run: the whole test set, the other tour parts on the merged branch.

**Unsure:**
- *They learn* has nothing prepared at Sorrel, Keldrow and Kestrane, so no habit counts there after a win.
- The fullest page in larger text takes exactly 100 draw calls, the limit.
- Fixed on the way: the road page asked for a tank picture by night, which doesn't exist, and logged errors.

## `feature/diary`

**Done:** rules (`Diary`, `DiaryWords`, `data/diary.json`), page and drawing (`DiaryPage`, `DiaryMap`), buttons on the road map and the last page, tests, tour checks, documents. Main merged up to #236. All committed, nothing pushed.

**Tested on this state:** 12 touched test files, 207 tests, 0 failed. Tour `ending` (158 ok) and `campaign` (177 ok), no FAIL. Tour `comfort` passed (50 ok) before main was merged, not since.

**Left, in order:**
1. Look at the pictures in the old session (gone; the tour makes them again): the thin lines between the parts of the drawing should be gone at Halden (seen gone at the mill).
2. Merge origin/main again if it moved.
3. Write the pull request text, push, open the pull request. GitHub runs all tests and parts; the full test run was never done here.

**Failing tests:** none known.

**Unsure:**
- How fast the drawing comes on the tablet.
- What brought the alarm is a guess from what you saw.
- The soldier cards on the road page are now drawn together, to stay under 100 draw calls (102 before, 61 after).
- A new mission or house needs words in `data/diary.json`; a test says so.

## `feature/six`

**Done, all committed, not pushed:** page to choose six from twelve after an ended campaign, six quirks (`quirks.gd`, `units.json`), the mill by type, saves, `TEAM` in balance.gd, docs and ADR. main is merged in, up to #236 (Together).

**Tests:** all 441 pass, after the merge. Tour part `home` passed, but before the merge and before two later changes: the *Start* button is repainted when it can't be used (its text was unreadable), and TEAM. Measured: 10 campaigns each, table in the ADR. Too few to say more than "nothing broke".

**Left, in order**
1. Tour `PARTS=home`, and look at `six-why` (the *Start* button).
2. Tour `PARTS=ending`: `_too_few` was changed for the new page and never ran. Then `campaign`.
3. Write the pull request text. Pictures are in the old session (gone; the tour makes them again).
4. Merge main again, push, pull request.

**Failing tests:** none known.

**Unsure**
- In a mission nothing says the gift and price in words. Only the bar shows it.
- Tove also learns which way a man looks through a wall.
- Together with quirks has no test of its own.
- The gifts were not measured: the simple commander doesn't use most of them.

## `feature/officer`

**Done**
- Rule in game/sim (`Alarm.is_led`, `sends`, `lose`, `is_seen_lost`), type `enemy_officer` (range 6).
- game/tests/test_mission_officer.gd.
- Words, lamp, playback. Lamp has a new key `stands`.
- Day sheet, all missions by day. Last peak size drawn, not looked at.

**Left, in order**
1. Run the tests again, look at the sheet.
2. Officer is in NO mission yet. Plan, first sets: Orrin `Road`, Wendrel `Gate`, Brannock `Hill` (none is in `learned`). Seen by another man now: 12, 6 and 17 of 24 turns. Change the routes at Orrin and Wendrel.
3. test_drawn_levels.gd: officer by day only, his poses. campaign_screen `_next_pictures` asks for a night sheet too.
4. Replay routes, add one where taking him pays off.
5. Measure with and without him.
6. Tour check with picture.
7. Design, MISSION-API, INTERFACE, mission pages, ADR.
8. Merge origin/main, PR text, pictures.

**Tests**
Last run: 96, 2 failed (lamp dictionary; reserve moved for cover). Both tests edited, not run since. The screen changes never ran. test_drawn_levels will fail (no night sheet).

**Unsure**
- Does the text fit the bar and lamp?
- A ghost can betray that he fell unseen.

## `feature/village`


**Done:** the bell. Rules in `sim/mission/use.gd`, `test_mission_use.gd`, reach 15 (14 misses the bridge guard). After ringing he may still move (`Squad.rang`): my choice, ask Lars. Way `halden_bell` wins, nobody lost. Screen, symbol, sound and rope drawing are written, but never seen or run in the tour.

**Left, in order:**
1. Bell: draw Halden (`heavy.sh make levels ARGS="halden"`), look at the rope (test piece in /tmp/part), tour check, docs, ADR.
2. Lamp: change `lamp_out`/`lamp_lit` in `Level.changed`; guard notices once per outage, walks there, lights it a turn later. Darken the painted glow in `ground_map.gdshader`. A written way.
3. Drums: post in `Level`, chain blasts, shot as own ground action. Replace barrels at Corvane and Orrin, so walking stays the same. Draw those levels.
4. Merge main, all tests, PR text.

**Failing:** `test_drawn_levels` must fail until Halden is drawn. Only `test_mission_use`, works and light were run (before the screen work). All other tests: not run.

**Unsure:** `halden_bell` holds for seed 1 only. Whether the bell is too strong: not measured.

## `feature/day`

**Done:** first rules only. `day.gd` (rain and fog, numbers in `units.json`), `tracks.gd` (the track in the crops), and changes in senses, notice, plans and rooms. `balance.sh` and `route.gd` can start with a day.

**Left, in order**
1. Tests. There are none yet, and the other tests weren't run on this branch.
2. *Inspection*: only tried in a throwaway experiment (the reserve starts a turn later), without a result. Decide whether it is worth it.
3. The campaign: which mission has which day, from the seed, saved and in the history. Never the mill or Halden the first time, never two in a row.
4. The page before the mission, the word and symbol beside the lamp, and rain and fog over the map as a still picture (ADR-086).
5. Measure, documents, ADR-096, tour check.
