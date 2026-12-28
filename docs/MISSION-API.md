# The rules, for who builds the screen

Everything is in `game/sim/mission/`, tested by `test_mission_*.gd`. **The screen asks and plays, it never works out a rule.** Soldiers are numbers (`Squad.id`), hexes are numbers (`row * cols + column`), directions are 0 east, then clockwise to 5 north-east.

```gdscript
var m := Mission.start("village_fight", 42)      # data/missions/village_fight.json, seed
var shown := m.preview(1, "shoot", 5, hex)       # first tap: what if he goes to hex and shoots at soldier 5
for e in m.move(1, hex) + m.act(1, "shoot", 5):  # second tap: it has happened, now show it
```

| Class | What it is |
| --- | --- |
| `Mission` | The whole state: `soldiers`, `turn`, `side` (whose turn), `over` ("", "won", "lost"), `level`. The only class that changes anything |
| `Squad` | One soldier: `id`, `side` (`OURS` 0, `THEIRS` 1), `name`, `type`, `hex`, `facing`, `strength`, `pinned` (not 0: pinned), `watching`, `lane` (hexes), `skill`, `moved`, `acted`, `is_out()`, `is_cold()` (knocked out, only theirs). Yours: `exposed`, `is_down()`, `fallen` (was down once), `fate` ("", "home" or "lost"). Theirs: `group`, `stays` (an old hand). `type.is_tank`: see `Tank`. `type.is_officer`: he sends the reserve |
| `Group` | One enemy, or two who walk together: `mark` ("", "?" or "!") and `place`, where that was |
| `SquadType` | Fixed values from `data/units.json`: `strength`, `speed`, `reach`, `actions` |
| `Level` | The place. A mission gets another one when something is opened or broken, so always ask `m.level`: `telephone` (its hex, or -1) and `is_cut_off`, `bell` (the hex of its rope, or -1) and `is_rung`, `lamps` and `dark_lamps` (at night, hex to where it stands in cm: those that burn, and those that were put out), `loads` (what can still fall: hex to `kind`, `hits`, its hexes in order, and `stands` in cm), `centre(hex)` in cm, `hex_at(point)`, `can_stand`, `distance`, `clear(a, b)` for sight, `cover(target, from)`, `house[hex]` (-1 outside) and `houses` (ids), `ground`, `places`, `edges`. At night (`is_night`) `lit` has the hexes in the light, and `is_dark(hex)` is where they see half as far. `red()` has that in it already |
| `Reach` | `hexes`, `has(hex)`, `pace(hex)` "sneak" or "walk", `path(hex)` |

## Ask: changes nothing, draws no number

| Call | Gives |
| --- | --- |
| `reach(id)` | `Reach`, empty when he can't move now. 2 hexes when pinned |
| `targets(id, from = -1, action = "shoot")` | A tag for each enemy your side knows: `id`, and a plan (below). For `"rescue"`: for each friend who is down |
| `actions(id, from = -1)` | The bar: `action, name, problem, tip, left` (-1: no limit). With `problem` "" it has at least one target. *Rescue* is only in it while someone is down, *Set off* while there is a charge, *Big charge* (`"work"`) until it lies there, *Leave* when he would stand on an exit, *Hold them* (`"hold"`) only when he can do it now. So an engineer can have more than six |
| `places(id, action, from = -1)` | For actions on the ground: the targets that make sense. `"grenades"` and `"distract"`: every hex in range that he can throw to, also where nobody known is. `"lane"`: each lane that can lie there. `"charge"` and `"open"`: hexes next to him. `"set_off"`: the hexes of charges that can go off. `"work"`, `"leave"` and `"hold"`: his own hex |
| `touching(id, action, from = -1)` | For `"grenades"` and `"distract"`: the `places()` where an enemy you know is hit or hears it |
| `lane_target(hex, direction)` | The target of a lane that starts on a hex. `Plans.lane_hexes(m, target)` gives its 6 hexes |
| `preview(id, action, target, from = -1)` | A plan, plus `from, pace, path, watchers, threats, hidden, noise, hears, seen_by, eyes`, and `track`: the hexes in the crops where he would leave one. For `"move"` the target is the hex |
| `pairs(id, action, target)` | Who of yours could strike another enemy in the same moment as he does this: a list of `id, action, target`. Only for `takedown`, `knock_out`, `pull` and `knife`, and only from where both stand. Someone who can do it in two ways is in it twice |
| `preview_together(id, action, target, with)` | `with` is one of `pairs()`. `first` and `second`, a preview of each, and `seen_by`: who sees either of them fall, without the two themselves. `problem` when it can't be done |
| `pairs_as_one(id, action, target, from = -1)` | The same for who has a bond with him, when one or both go there first. Each also has `from`, where the friend strikes from, `mine`, where he does himself, and `again`: the friend has moved already and gets a second move for it. Empty when both stand in place: that is `pairs()` |
| `preview_as_one(id, action, target, with)` | As `preview_together()`, `with` one of `pairs_as_one()`. Both previews have the way there. `risks()` of each tells what may still go wrong |
| `known(side)` | Who that side knows of and is still in the fight. **Draw only these enemies** |
| `rooms(id = -1, hex = -1)` | The houses your side looks into, as if he stood on `hex` when you give one: `house`, and `unseen`, its hexes that nobody sees |
| `within_reach(id, action)` | For `storm`, `takedown`, `knock_out` and `pull`: whom he can do it to if he moves first, and from where, enemy id -> hex |
| `knows_something(id)` | Whether you see that this enemy can let something slip that you haven't heard yet |
| `told()` | Enemies you only heard of: `id, hex, inside` (the house, or -1). They are in `remembered()` and have `orders()` too. Not any more once you see them, nor the reserve once it goes looking. In a mission that starts suspicious it still waits |
| `risks(id, plan = {})` | What may go wrong that a preview doesn't promise: `lost`, ids of enemies you lost sight of who were looking at his way, `near`, ids of those who looked elsewhere but were last seen within 4 hexes of where he ends, and `later`, ids of those whose ghost comes to see him, `smells`, ids of those whose dog comes to smell him, `trail`, of those whose dog only comes to find his trail, and `tracked`, ids of those who will see his track in the crops. Without a plan it is about where he stands |
| `remembered()` | Enemies you saw before and don't see now: `id, hex, facing, turn` of the last time |
| `loose_end()` | What lies off your way: `kind, name, hex, state` ("there", "carried", "home", "lost") and `by`: the id of who has it, or -1. Empty when the mission has nothing |
| `objective()` | What has to be done: `kind`, `state` ("", "done", "failed"), `hexes` it is about, `get_out` 1 if everyone has to leave after it, `exits` (hexes where they can). And `count, over` (break_out), `ready` 1 when the big charge lies there (blow_up), `held`, who can be freed: `name, type, hex, facing` (free). With `unsure` 1 you don't know yet at which place it is, and `hexes` has them all, and `held` is empty. `stray`, only while there is someone: who can join you on the way, the same as `held`, and with `held` 1 when the enemy has him |
| `lamp()` | The lamp, empty in a mission without alarm. `state` "quiet", "suspicious" or "alarm", `signs` of `signs_most`, `report`: your turns until they all report, 0 at the end of this one, -1 when you don't know. In the alarm `unseen` of `unseen_most` turns. `wave`: your turns until the reinforcements come, -1 when none do. `from`: the sides of the map they come from, of "north", "east", "south" and "west", empty until they are called. `cut` 1 when their telephone is dead and nobody called them before. `flag`: the hex where they think you are, or -1. `searches` 1 while they still search houses after the alarm. `stands` 1 when your side knows that no officer sends the reserve any more. The music goes by `state` as the screen shows it, so not before the event `alarm` has been played |
| `is_searched(hex)` | Whether he would be in a house that they search, near the flag or where that was. Not whether they have been there |
| `orders(id)` | An enemy that was observed, also when he is out of view: `role` ("" or "reserve"), `route` (`hex, facing`, one for each turn; facing -1 is where he walks), `looks` (a facing for each turn, if he stands and looks round), `alarm_post` (-1: he stays). Otherwise empty |
| `fates()` | What became of each of yours, as in the event `end`: `id, fate`. "" for who is still in it |
| `ahead(events = [])` | "" when the next turn may run by itself, otherwise why not in a few words. Give it the events of the last `end_turn()` |
| `down()` | Yours who lie there and can be rescued: `id, hex, turns` that are left, with this one. He is `is_out()`, but his hex is taken |
| `is_hidden(id)` | Whether one of yours is hidden, as far as you can know |
| `way_home(id, plan)` | Whether he slips away after the enemy's next turn, as far as you can know, from where he stands or with the preview of a move: "slip", "near" (a known enemy will be too near), "again" (someone was too near him on this hex a turn ago), "seen", "friend" (one is down), or "" when nobody can now. An enemy you don't know can still keep him there |
| `too_near()` | The hexes too near a known enemy to slip away from, for the red line. Empty when that doesn't matter |
| `red(id, smoke = -1, mine = -1)` | The red of an enemy you know: `dark` (sees you in the open) and `light` (notices you), lists of hexes. Changes when it turns, moves or gets a **!**. With `mine` it is the red for that one of yours: smaller when he wears the coat |
| `danger(hex, id = -1)` | What any hex means for who walks there, as the enemies you know stand and look now (ADR-109): `eyes` (`id, sees`: 1 sees him, 0 notices something), `hears` and `smelled_by` (ids), and `threats` as in a plan, without `knows`. `id` is whom it is about: the one you gave, otherwise who of yours is on that hex, otherwise -1, an ordinary rifleman. Who is there already is taken as he is now, and nobody hears him walk. `problem` is "No place" where nobody can stand, or "Taken", with the enemy you know in `by`. Then the lists are empty |
| `nose(id)` | The hexes where the dog of an enemy you know smells you (ADR-100). Empty without a dog, and while a stone holds its attention |
| `nose_next(id)` | The same for its way in the enemy's next turn, as its ghost shows it |
| `trail_marks()` | Where yours walked and a dog can still follow: `id, hexes`. Empty while you know of no dog |
| `ghosts()` | Where each enemy you know will be after its next turn if nothing disturbs it: `id, path, hex, facing, about`. `about` is 1 when he searches there after seeing something: he looks all round, and finds who is right next to him |

**Asking a lot at once:** `m.kept(ask)` calls `ask` and gives its answer. Inside it the same question is worked out once, and kept for the next `kept()` as long as the whole mission is the same (ADR-102). The screen asks everything after a tap this way. `ask` may not change the mission. Outside `kept()` every answer is new. Whatever a rule looks at must be in `to_dict()`, or an old answer can stay.

**A plan:** (the one of `"work"` also has `turns`, how many he still has to work, before holding there for one turn of the enemy)
- `problem`: "" when it can be done, otherwise at most two words: "Too far", "No view", "Not pinned", "Not hidden", "Not near", "Has moved", "Has acted", "None left", "No target". `tip` is a sentence that says what would help: "Storm needs a pinned enemy, or to sneak up on him. Brandt can pin him."
- Skills of veterans are actions too, only in the bar of who learnt them. The target of `knife`, `pull`, `go` and `patch` is a soldier (`targets`), of `climb`, `trap`, `smoke`, `cut_down` and `fuse` a hex (`places`). `Skills.of_type(type)` gives those to choose from: `id, name, text`. The preview of `smoke` has `saves`: ids of yours whom nobody you know can shoot at any more, and its `threats` and `hidden` are as with the smoke. `red(id, hex)` gives the red as it would be with smoke on that hex. `smokes` are the clouds that hang there: `hex, hexes, till` (the turn at whose end it is gone). The preview of `climb` has the `eyes`, `watchers`, `threats` and `hidden` of the hex he ends up on.
- `chance`: 100 is certain. `why`: the one reason to show, "behind a low wall", "pinned, from the side", "hidden".
- `lies`: only for `pull`, the hex where the body will lie.
- `homes`: only for `hold`, the ids of who gets home. What becomes of him isn't for the mission to know: ask `Campaign.if_he_holds(id)`.
- `telephone`: 1, only when it breaks their telephone.
- `use` has what stands next to him as its `places`. `Use.things(m)` has everything on the level that can still be used, and `Use.what(m, hex)` says what it is: "bell", "lamp", "logs" or "hoist". Its preview has `notices`: the ids of those you know of who look at the lamp now, and will come to light it again. For a load they are those who see it fall and aren't under it, and the preview has `hexes` and `hits` as for a grenade.
- `if_unseen`: 1 when it is only sure while nobody you don't know of sees him. Show "if unseen". It is the one case in which the result can differ.
- `min`, `max`: what a hit costs, never more than the strength that is left.
- `hits`: everyone it touches, **friends too**: `id, min, max, pins`. Ask to hold when one of yours is in it.
- `watchers`: known enemies that shoot on the way: `id, at, chance, why, min, max`. `threats`: known enemies that can shoot at him there in their turn, best first, without `at` but with `knows`: 0 when that enemy won't know he is there, so it won't shoot. They count the enemies as they are now, also the one you are about to shoot. Who is out cold until after that turn is not in it.

- `hidden`: 1 when he is hidden on that hex, before he acts. `eyes`: each step in red, `at, id, sees` (1 sees him, 0 notices something).
- `hears_it`, for `observe`: 1 when he is near enough to hear what the man knows, else 0.
- `cackles`: the flocks it sets off, `at` (hex) and `step` of the path, or the length of the path for what the action sets off.
- `noise`: up to three of `level, at, reach`, one for the move, one for each flock it sets off and one for the action. A stone among geese has only that of the geese. `hears`: the known enemies that hear it.
- `smelled_by`: the known enemies whose dog smells him where he ends his move.
- `seen_by`: the known enemies who will see their friend fall, for `takedown`, `knock_out`, `storm`, `knife` and `pull`. They get a **!**. Not those who have one.

**Days:** `m.day` is a `Day` (`days` in `units.json`): `id, name, words` (one sentence), `help` (all of it), `sight` (how far anyone sees at most), `keeps_tracks` and `hushes` (nobody hears who walks). `m.tracks` are those in the crops: `id` of who made it, `hexes` in the order he went, `found`. They are only yours, so you may show them all. A mission file or the result of `Setup.fill` has it as `"day": "rain"`.

**Quirks:** some of yours have a `quirk` (`Quirks`, and `quirks` in `units.json`): `without` some actions of their type, other `numbers` for an action, and `hears`, `sneak` or `guns_on`. So ask `s.can(action)`, `s.actions()`, `s.sneak()` and `s.number(action, what)`, not his type. In a mission file it is `"quirk"` of a soldier. The plan of `"open"` has `turns`: 0 when it is open at once, and its event then has `now` 1.

**The coat** (ADR-101): `"coat": "scout"` in a mission file says which type can take one, once. `m.coat` is "" when there is none or it was taken. The target of `coat` is the hex of a fallen enemy (`places`), of `coat_off` anything. `s.coat` says that he wears it, and then every plan, `red(id, -1, mine)` and `s.sneak()` count with it.

## Do: returns a list of events

`move(id, hex)`, `act(id, action, target)`, `act_together(id, action, target, with)`, `act_as_one(id, action, target, with)`, `end_turn()`. An empty list means that nothing changed. `act_as_one()` gives up to two moves and then a `together`. Without that one they were stopped, and `struck` of both stays false, unless the friend came `again`. The target of `shoot`, `suppress`, `storm`, `takedown`, `knock_out`, `rescue` and `observe` is a soldier, of `grenades`, `distract`, `charge` and `set_off` a hex, of `open` the hex behind what is closed, of `use` the hex of the thing, of `work`, `leave` and `hold` anything, of `lane` a lane target. A move stops early when he comes upon an enemy you never saw: then `moved` stays false, and `reach` gives the rest of his move. The state is already the new one, so take positions and strength from the events while they play.

| `kind` | Fields |
| --- | --- |
| `move` | `id`, `path` (hexes, with the start), `pace`, `facing` at the end. One move can be several, with shots in between |
| `turn` | `id`, `facing` |
| `shot` | `id`, `target`, `from`, `at`, `facing` of the shooter, `chance`, `why`, `hit` 0 or 1, `damage`, `strength` that is left, `watch` 1 if he was waiting for it |
| `suppress`, `storm`, `takedown` | `id`, `target`, `from`, `at`, `facing`. What it does follows as `pinned` or `hurt` |
| `knock_out` | The same, and `ends` 1 when it finishes who was out cold already |
| `together` | `ids`, `targets`, two of each. Two blows follow, one after the other, each with what comes of it: show them at the same time. Who saw it gets his `mark` after both |
| `cold`, `woke` | `id`, `at`. He is out cold, and awake again |
| `grenade` | `id`, `from`, `at` (hex), `facing`, `left` |
| `smoke` | `id`, `from`, `at` (hex), `facing`, `left` |
| `smoke_lifts` | `at` (hex) |
| `stone` | `id`, `from`, `at`, `facing`, `knock` (1: on a hex next to him, and nothing flies) |
| `bell` | `id`, `from`, `at`, `facing`. He rang it, an `opened` and a `noise` follow. If he hasn't moved yet, `reach` still has where he can go |
| `load` | `id`, `from`, `at` (the thing), `facing`, `what` ("logs" or "hoist"), `hexes` in the order it hits them. Let go. An `opened`, what it does to everyone there, and a `noise` follow. `reach` still has where he can go, as with the bell |
| `charge` | `id`, `from`, `at`, `facing`, `left`. It lies there, see `m.charges` (`hex`, `turn`) |
| `blast` | `id` who set it off, `at`, `hexes` where it goes off, `job` 1 for the big one. What it does follows |
| `open` | `id`, `from`, `at` (the hex behind it), `facing`, `what`: "wire", "hedge", "locked_door" or "telephone". He starts, it is ready next turn |
| `lamp` | `id`, `from`, `at`, `facing`. He puts it out, an `opened` follows |
| `lit` | The same, of an enemy who lights it again. Only if you see him |
| `opened` | `what`: `kind` "cut" (a hole in wire or a hedge), "unlock" (a door), "blast" (walls and lines within 1.6 m are gone), "telephone" (it is dead), "bell" (it has rung), "lamp_out" and "lamp_lit" (you are told that also when you see nobody there, since the light itself can be seen), "load" (it fell, with `what` and `hexes`, so that you can draw what lies there), each with `x` and `y` in cm. Or "gone", a bridge, with `hexes`. All of them so far are in `m.changes` |
| `work` | `id`, `from`, `at`, `facing`, `left`: turns of work after this one. With 0 he only has to hold there |
| `ready` | `id`, `at`. The big charge lies there, anyone can set it off |
| `job` | `state` "done" or "failed", when there is still a way out to go. Otherwise `end` follows at once |
| `freed` | `id` of a new soldier of yours, `at`, `name`. Who was held, or was lost and joins you |
| `took` | `id` of who takes along what lies `at` that hex, and `find`: its kind |
| `slipped` | `id` of who talks, `about`: ids of whom he told of, `hexes`: where they are now. Empty if none of them still stands |
| `learned` | `place`, `hexes`: now you know where the job is |
| `home` | `id`, `at`, `how`: "edge", he walked off, "slip", he slipped away, "held": another held them off for him, or "carried": he was down, the job is done and no enemy is left. Nobody slips away while a friend can still be rescued. He is `is_out()` now |
| `hold` | `id`, `at`, `facing`. He stays behind (`m.holder`). A `home` for each of the others follows, and `end`, in which he is "lost". He never gets an `out`, because nobody saw him fall |
| `too_near` | `id`, `at` (his own hex): the job is done and he is hidden, but in the alarm an enemy is within `actions.leave.clear` hexes. It never says who or where |
| `knife`, `pull`, `go`, `patch` | `id`, `target`, `from`, `at`, `facing`, `left`. `patch` also has the `strength` he has now |
| `dragged` | `id`, `from`, `at`. An enemy who was pulled in lies there now |
| `climb`, `trap`, `cut_down`, `fuse` | `id`, `from`, `at` (hex), `facing`, `left`. After `climb` comes a `move`, after `cut_down` an `opened`, and a fuse ends in a `blast` |
| `coat` | `id`, `at`, `on`: 1 when he puts on the coat of who lies at `at`, 0 when it is gone, for whatever reason |
| `trap_fires` | `at`. A tripwire goes off. Those that lie there are in `m.traps` (`hex`) |
| `lane` | `id`, `hexes`, `facing`. It lies there until your next turn, or until he is pinned |
| `lane_fires` | `id`, `target`, `from`, `at`. Then `pinned` |
| `hurt` | `id`, `at`, `damage`, `strength` |
| `pinned`, `free` | `id`. Down, and up again |
| `watch` | `id`, `facing`. An enemy that waits for who moves in its front |
| `out` | `id`, `at`. He falls. One of yours: he is gone for good |
| `down` | `id`, `at`, `turns` you have to rescue him. One of yours, for the first time |
| `rescued` | `id`, `target`, `from`, `at`, `facing`, `strength` he is back with. He can act next turn, and until then nobody shoots at him (`spared`) |
| `spotted`, `lost` | `id`, `at`. An enemy comes into view (`facing`, `new` 1 for the first time), or goes out of it |
| `exposed`, `hidden` | `id`, one of yours. They know of him, and no longer. Who attacked isn't hidden again before he leaves that hex: `Squad.is_marked()` |
| `noise` | `level`, `at`, `reach`. Yours only |
| `observe` | `id`, `target`, `from`, `at`, `facing`. Now `orders()` tells |
| `alarm` | `state`, `flag`. The lamp changes |
| `sign` | `signs`: they miss a group, or with `phone` 1 their telephone |
| `call`, `report` | `id`, `at`. One you see calls the others, or reports |
| `track` | `id`, `at`: an enemy sees a track in the crops, of which this is the last hex. His `mark` follows |
| `flag` | `at`. In the alarm they think you are somewhere else now |
| `wave` | The reinforcements are there. Those in view follow as `spotted` |
| `cackle` | `at` (hex of the flock). Always told, whoever set it off, and never who. For yours the `noise` and the marks follow |
| `smelled` | `id` of the handler, `of`: who of yours, `at` where. His `mark` follows |
| `trail` | `id` of the handler, `of`: who walked, `at` where that ended. His `mark` follows |
| `mark` | `id`, `mark`, `at`. One for each soldier of the group. "" when it gives up looking |
| `side` | `side`, `turn`. That side's turn begins |
| `end` | `won` 1 or 0, `soldiers`: what became of each of yours, `id, fate` "home", "wounded" (home, but was down once) or "lost". After this nothing can be done |

New rules add new kinds, so skip a kind you don't know.

**Nothing here tells of an enemy you don't know.** A path of theirs only has the part you saw. A shot by someone you can't see has `id` and `from` -1.

## Save

`to_dict()` is fit for JSON, `Mission.from_dict(JSON.parse_string(text))` goes on exactly the same. The seed is text in it, because JSON has no large whole numbers. `diary` is what the campaign keeps of it (`Diary`, in `game/sim/campaign/`): it reads the same events as the screen, and no rule reads it.

`hearsay` is what the officer of the enemy hears (`Hearsay`). It knows what your side doesn't, so nothing may read it during a mission: `m.hearsay.facts(m)` is empty until it is over. Whatever makes a group notice something says why just before that: `m.hearsay.because(m, group, "stone", hex)`. For a noise that comes from the event before it, see `Hearsay.SOUNDS`: a new kind of noise only needs a line there and words in `data/report.json`, under `first` and `soft`. Without them it is "something".

`m.did` is how often yours did each action, by its name, and `blast`, `lane_fires` and `trap_fires` for what went off. It is saved too. `Habits.of(m)` makes a habit of it once the mission is over.

## A mission file

`game/data/missions/<id>.json`: `name`, `level` (a file in `data/levels/`), `win` (below), `soldiers` and `enemies`, each with `type`, `hex` [column, row] and `facing`, and yours with a `name`, and a `strength` if that isn't full, a `skill` if he has one, and a `bond`, the name of who he can strike as one with. Both must name each other. `saved` of the mission says who of yours saved whom: `by, who, how`.

For the screen it also has `briefing` (the job in one sentence), `goal` (the same in a few words, for under the lamp, `%d` is how many enemies are out) and `won` and `lost` (what the last page says).

| `win` | Won when |
| --- | --- |
| `{"kind": "all_out"}` | all enemies are out |
| `{"kind": "take", "place": "mill"}` | one of yours ends your turn on the place, and still stands on it after the enemy's |
| `{"kind": "blow_up", "place": "bridge"}` | the big charge has gone off. Hexes of the place on a `bridge` are water after it, and who stands on them is gone |
| `{"kind": "free", "place": "cell", "soldiers": [{"name", "type", "hex", "facing"}]}` | as `take`. At least one of them must get home |
| `{"kind": "break_out", "edge": "west", "count": 3}` | so many went over that edge |

- `"among": ["upper", "lower"]` in `win`: `place` is one of these, and the player doesn't know which. He learns it when one of his observes an enemy with `"tells": true`, or stands on one of the places. A set of routes can have its own `win`, so each set has it somewhere else.
- `"stray": [{"name", "type", "hex", "facing"}]`: soldiers on the way who join as soon as one of yours stands next to them, and can move and act at once. They count for `break_out`. `"strength"` if that isn't full.
- `"geese": [[column, row]]`: flocks, the same in every set of routes. Each fills its hex, so put none on a way that is needed. They have pictures by day only. `m.flocks` has them, `Geese.ready(m)` those that mind somebody now, and `Geese.hexes(m, flock, "walk")` where. The numbers are `geese` in `units.json`; `reach` must be more than that of a stone by `lands`.
- `"find": {"kind", "hex", "where"}`: something to take along, the same in every set of routes, because the briefing tells it. `kind` is one of `finds` in `units.json`. Put it near an enemy, and not on the way to the job. `"more": {"grenades": 1}` of a soldier gives him more of what he has already. The campaign adds that.
- `"held": {"hex", "facing", "where"}`, and in each set of routes a `"guard"`, an enemy: the place for a soldier who is missing (design, section 9). `Mission.start(id, seed, choice, held)` puts him there with that guard, as a `stray`. Without somebody missing it changes nothing. The place is the same in every set, because the briefing tells it. A mission without it is skipped. The guard may not see the place all the time, or nobody can get there.
- `"get_out": true`: after the job everyone still has to get out, by an edge or by slipping away. That is so for the last three unless it says `false`, and not for the first two unless it says `true`.
- `"exits": ["west"]`: the edges of the level where they can leave. Without it: all of them.
- You lose when nobody of yours is left in it and the job isn't done, or nobody got home. If the job has become impossible it is "failed", and the others can still walk off.

- An enemy can have `route`, its stops as [column, row] or [column, row, facing], one for each turn, starting where it stands. Or `looks`, a facing for each turn. After the last comes the first.
- `"slips": "Gun"` lets an enemy know about all others with that name in the same set (ADR-084). At most one in a set, not where someone `tells`, another man in each set, and not one a scout can sneak up to in his first turn.
- `"stays": true` makes a rifleman an old hand, who never leaves his post (ADR-070). He can have `looks`, but no `route` and no `role`. At most two in a set.
- `"learned": {"pairs": [...], "old_hand": [...], "looks": [...]}` in a set: what the enemy changes there because of how you won the mission before (design, section 9). Each is a list of changes to its `enemies`: `name` says who, and must be the only one with that name. What else is in it takes the place of what he had, and `null` takes it away.
  - `pairs`: a guard without a `route` gets the same `group` as a lone patrol, and a `route` beside it with as many stops. Who comes first in `enemies` walks first, so in a narrow lane he must not have to pass the other. `old_hand`: a rifleman gets `stays`. `looks`: a guard gets `looks`, and the first is where he looked before.
  - The reinforcements of `sooner` need nothing here, only that the set has a `learned`, and an `alarm` with a `wave`.
  - `Habits.adapt(filled, habit)` puts it in the result of `Setup.fill`, after a rest. It says `false` when nothing is prepared. What counts as a habit, from how many, and the words for the briefing are `habits` in `units.json`. `test_habits.gd` checks every set that you reach by winning.
- `"type": "enemy_tank"` takes up its hex and the six around it (ADR-085). Its stops and `alarm_post` need room on all sides, `test_mission_tank.gd` checks it. You always know where it is. `m.tanks` has them all, also as a wreck. A knife, a shot or a lane on it has the problem "Armoured", and so has a grenade from the wrong place. A stop with a facing is where it stands: turning takes a turn.
- `"type": "enemy_officer"` sends the reserve (ADR-093, `Alarm.is_led()`). With more than one, the last counts. Without any, the reserve goes as always. By day only, because he has no pictures by night, and never with `role` or `stays`. A friend sees him for at least two thirds of his round, `test_mission_officer.gd` checks it.
- `"type": "enemy_handler"` is a rifleman with a dog (ADR-100): his type has a `nose`, in hexes. By day only, because he has no pictures for the night. You always know where he is. Give him a `route` that leaves every way open for a few turns, and check with a written way that it can be won unseen.
- Enemies with the same `group` share what they notice. When one of them falls, the others only know it if one of them sees it.
- `"alarm": {}`: the enemy calls, reports, misses who is gone and has an alarm. Without it each group is on its own. `"alarm": {"wave": [{"type", "hex", "facing", "goal": [column, row, facing], "group"}]}` are the reinforcements: they appear on `hex` and go to `goal`. On a level with a `telephone` only while it works. With `"role": "reserve"` one comes looking for you instead. `"wave_in"`: how many turns after the call, `alarm.wave` of units.json if not given. `"signs": 1` starts suspicious, `"early": 1` brings the reinforcements a turn sooner. A number below 0 brings them later. Never more signs than one below the alarm, and never sooner than `alarm.wave_least` turns after the call. The campaign adds to these two after a rest or for an echo.
- `"told": "reserve"`: your side knows of everyone with that role from the start, as if somebody had let it slip. They are in `told()` and have `orders()`. Who could only have told of them has no `slips` any more. The campaign adds it for an echo.
- `"old_hand": "West"` in a set names a rifleman who becomes an old hand when an echo says so. Without that it changes nothing. He stands alone, without `route`, `role`, `tells` or `slips`, and with him there are at most two in the set, not counting the `guard`.
- An enemy with `"role": "reserve"` searches and attacks. A patrol with `"alarm_post": [column, row, facing]` goes there in the alarm, without one it stays where it is.
- `"open": true`: everyone knows everyone from the start, and nobody can hide.
- Words for the screen, the rules skip them: `"briefing"` (one sentence before it begins), `"goal"` (a few words, under the lamp), `"won"` and `"lost"` (one sentence when it is over). Every mission of the campaign has them. `"after_win"` has those that differ when the campaign came here after a victory, and `"names"`: who is freed is then called otherwise. `Setup.words(m)` gives the right ones. `m.setup.after_win` says which it was.

**Where yours start, and which routes the enemy walks.** Both are left out when there is nothing to choose.

```json
"starts": [
  {"id": "south", "name": "The south wood", "text": "Along the bank.", "hexes": [[12, 25, 0], [10, 26, 0]]},
  {"id": "north", "name": "The north wood", "text": "Behind the church.", "hexes": [[10, 3, 1], [9, 4, 1]]}
],
"sets": [{"enemies": [...]}, {"enemies": [...]}]
```

- `starts`: `hexes` has [column, row, facing] for each soldier, in the order of `soldiers`, who then need no `hex` and `facing` of their own. It may have more than there are soldiers. The first start is the one to propose.
- `sets`: each has its own `enemies`, and may have its own `alarm`. They take the place of those of the mission.
- `Mission.start("halden", seed, {"start": "north", "set": 1})` begins with that choice. Without `start` it is the first one, without `set` the seed decides. `m.setup` says what it became, also after loading. Give it to `start()` for *Again*, and with `set` one higher for *Play another way*.
- To ask before the mission starts: `Setup.starts("halden")` gives `id, name, text, hexes` (hexes as numbers, for the map) and `Setup.sets("halden")` how many sets there are.

## A way through a mission, as a test

`game/tests/routes/<mission>_<way>.txt` is a way written down turn by turn. `test_mission_routes.gd` plays all of them with the real rules. A mission with `_quiet`, `_ambush`, `_open` and `_wait` is also held to the rules for a mission map: the three win, never have two turns in a row without an action, and do better than waiting.

```
# Behind his back.
mission halden
seed 7
turn 1
  Corin sneak 16,5
  Marek move 9,8 ; work
turn 2
  expect Guard unaware
  Corin sneak 18,5 ; takedown Guard
  ? Harker shoot best
fight 5
expect won
expect losses 0
```

- `start north` and `set 1` under `mission` choose how it begins. The routes against the second set of Halden are called `halden_b_quiet` and so on, against the third `halden_c_quiet`.
- `skill Corin pull` under `mission` gives a soldier a skill, as a veteran in the campaign has.
- `held Ansel engineer` puts a missing soldier in it, with half his strength.
- `habit pairs` has the enemy prepared for a habit: `pairs`, `old_hand`, `sooner` or `looks`. `HABIT=pairs` does the same for `balance.sh`.
- `day rain` or `day fog` under `mission` is the kind of day. `route.sh` also takes `day=fog`, and `DAY=fog` does it for `balance.sh`.
- `turn 3` ends turns until it is turn 3. After `#` and a space comes a remark.
- **Going:** `move 9,8` goes there, `sneak 9,8` too but it is wrong if that is a walk, `towards 9,8` and `creep 9,8` go as far as they can this turn. `careful 9,8` stops when someone new comes into view, and that isn't wrong: he may still go on with another order.
- **Doing:** any action by the name it has in the rules: `shoot`, `suppress`, `storm`, `takedown`, `observe`, `rescue` with a soldier, `grenades`, `distract`, `charge`, `open`, `use` with a hex, `lane 9,8 0` with a direction, `work`, `leave`, and `set_off` with or without a hex.
- **A soldier** is a name, a number as `#5`, or the hex where he is. `best` is the best chance there is. So give enemies a `name` in the mission file.
- **`?`** in front: it is fine if this can't be done, or if the mission is over by then.
- `fetch 14` is as `fight 14`, but who is nearest goes for what lies there first. `FIND=1` does the same for `balance.sh`.
- **`expect`**: `find there` (or `carried`, `home`, `lost`), `won`, `lost`, `going`, `alarm quiet`, `marks 0`, `losses 0`, `turns 8` (at most), `job done`, or of a soldier `hidden`, `exposed`, `standing`, `out`, `down`, `home`, `unaware`, `?`, `!` or his hex.
- `fight 5`: for at most 5 turns a simple commander plays, who knows only what your side knows and does the job if he can. `wait 5`: he only waits, and takes loners in silence.

`godot --headless --path game -s res://tools/reports.gd` prints the report of the enemy for every way, or only those that begin with a word after `--`. With `facts` also what it is made of.

`game/tools/route.sh halden_quiet maps` tells the whole story, with a map in letters for each turn. Also what your side doesn't know, because it is for making missions. `seed=8` tries another seed, `seeds=20` gives one line for each of 20.

**The patrol workshop.** `game/tools/workshop.sh halden 1 10` proposes ten other sets for Halden, plays them, and prints a line for each with what is wrong. For a good one it also prints the set, for `data/missions/`, and its ways, for `tests/routes/`. The same number always gives the same set. `workshop.sh halden sets` judges the sets that are there, and `stories` at the end tells every try. It takes about a minute for each, so spread it on GitHub. It was made on Halden. On most other missions its rules reject their own sets, so there it needs work first (ADR-097). Read what it finds before you use it.

**How long a tap takes.** `godot --headless --path game -s res://tools/taps.gd -- halden brannock` plays the ways that begin so on the real screen, taps about, and tells how long the taps took. `each` gives a line for each tap. With `--fixed-fps 60` and `answers` it prints a sum of all that the rules and the screen said after each step. Two versions with the same lines say the same, so use it after making the rules faster.

**Playing by text, as a player sees it.** `game/tools/route.sh /path/to/my.txt maps known` plays a file from anywhere, and tells and draws only what your side knows. `ask Corin` lists his reach, actions and targets. `ask Corin move 9,8`, `ask Corin shoot #5` and `ask Corin takedown #5 9,8` (from there) tell what the first tap would show, and change nothing. A `T` is a tank. It also warns, as the screen does, of who comes by in the enemy's turn. Add a turn, play again, and read on: with the same seed the start stays the same.
