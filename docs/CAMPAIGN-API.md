# The campaign, for who builds the screens

In `game/sim/campaign/`, tested by `test_campaign*.gd`. The rules are in the [design](GAME-DESIGN.md), section 9, and the road is `game/data/campaign.json`. **The screen asks and shows, it never works out a rule.** Playing the mission itself is in [MISSION-API.md](MISSION-API.md).

```gdscript
var c := CampaignSave.read()                # Continue. null: nothing to go on with, CampaignSave.why() says "none", "old" or "broken"
if c == null: c = Campaign.fresh(randi())   # Campaign.story.intro is the text to begin with
if c.mission == null:
	c.begin(c.briefing().proposed, "road")  # "" when it has begun, otherwise why not
CampaignSave.write(c)                       # after EVERY change, before anything is shown (ADR-061)
var events := c.mission.move(0, hex)        # play c.mission, and write each time
CampaignSave.write(c)
if c.mission.over != "": var page := c.close()   # then write again
```

**On loading:** `c.over != ""`: the campaign has ended. `c.mission == null`: the route map. `c.mission.over != ""`: it was killed before the result page, so `close()` and show that. Otherwise go on with the mission.

## Ask

| Call | Gives |
| --- | --- |
| `road()` | The route map: `id, name, place, at` (percent of the map), `won` and `failed` (the ids those roads lead to, "" is home), `state`: "now", "won", "failed", "ahead" or "passed" (no road leads there any more) |
| `briefing(which = -1)` | `id, name, place, job, text, least, most, fixed` (true: no choice), `team` (as `roster`), `proposed` (names), `starts` (`id, name, text, hexes`; empty: nothing to choose), `rest`, `held` (as `held_there`), `problem` ("" when it can be played) |
| `rest_choice()` | Also `briefing().rest`. Rest or march: `who` is wounded (`name, strength, full`), `rests` (chosen now), `signs` of `signs_most` and `early` (turns) that resting costs. Empty: nothing to choose |
| `held_there(which = -1)` | Who of yours is held in that mission: `name, type, where` ("in the stable"). Empty when nobody is |
| `missing` | Who was left behind alive: a soldier with `name, type, mission`. Empty when nobody is. He is not in `roster()` or `lost`. `taken` counts how many there have been |
| `problem(names, which = -1)` | Why these can't go, to show beside *Start*: "At least 3", "One scout at most". "" when they can |
| `roster(which = -1)` | Each soldier: `name, type, strength` he starts with, `full, wounded, missions, skill, learns`: the two skills he can choose from now (`id, name, text`), empty when he can't |
| `can_call()` | The types command can send now, empty when none. `replacements` is how many are left |
| `lost` | Who is gone: `name, type, mission` |
| `history` | What was played: `id, won, soldiers` (`name, fate`), `joined`, `held` (who was missing before it) and `found` (as in `close()`). Older saves lack the last two. Don't show `setup.set`: that would tell which routes the enemy walks |
| `scars(name)` | The ids of the missions this soldier was down in and lived |

`which` is a place in `history`, for *Play another way*.

## Do

| Call | Does |
| --- | --- |
| `rest(yes)` | Rest or march, until the mission begins. `roster()` and `proposed` then show them well. False when there is no choice |
| `begin(names, start = "", which = -1)` | Begins the mission in `c.mission`. The soldiers of `came` are the first in `mission.soldiers`. With `which` it is played another way: against the other routes, and it changes nothing |
| `mission.give_up()` | *Break off*. Ask first: who is down stays behind, and whom they know of comes home wounded. Then `close()` |
| `close()` | After the mission is over. The result page: `id, won, again` (another way: nothing has changed), `soldiers` (`name, fate`: "home", "wounded", "missing", "lost"), `joined` (someone new, or ""), `found` (what became of who was held there: `name, fate`, also "held": nobody freed him, so he is lost. Empty when nobody was held), `next` (the id of the next mission), `over` ("", "won" or "lost") |
| `learn(name, skill)` | For good, so ask twice. Not while a mission is going on. He can also choose later |
| `call_in(type)` | Someone green comes, returns his name |
| `CampaignSave.erase()` | Only for a new campaign, after asking |

A wounded soldier can be chosen: show "4 of 8". Staying behind for one mission makes him well, and so does `rest(true)`. What resting costs is `rest` in `campaign.json`: it is added to the `alarm` of the mission.
