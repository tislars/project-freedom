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

**Another six.** When `CampaignSave.has_ended()`, ask who goes before a new campaign begins, and only then erase: `Campaign.fresh(randi(), Campaign.story, names)`. Without names it is the usual six.

## Ask

| Call | Gives |
| --- | --- |
| `road()` | The route map: `id, name, place, at` (percent of the map), `won` (a list, more than one where the road forks) and `failed` (the ids those roads lead to, "" is home), `state`: "now", "choice" (you can go there instead), "won", "failed", "ahead" or "passed" (no road leads there any more) |
| `briefing(which = -1)` | `id, name, place, job, text, least, most, fixed` (true: no choice), `team` (as `roster`), `proposed` (names), `starts` (`id, name, text, hexes`; empty: nothing to choose), `rest`, `held` (as `held_there`), `echo` (what the last mission changes here: 0 to 2 sentences to show as they are, and one for what you found that counts by itself), `find` (a sentence: what lies off your way there, or ""), `day` (`id, name, words`; empty on an ordinary day), `problem` ("" when it can be played) |
| `day_of(which = -1)` | The kind of day of the mission that comes next, or of one in `history`: an id of `Day`, "" for an ordinary one. Show `briefing().day` |
| `rest_choice()` | Also `briefing().rest`. Rest or march: `who` is wounded (`name, strength, full`), `rests` (chosen now), `signs` they start with after a rest and `now` without one, of `signs_most`, and `early`: how many turns sooner their reinforcements come than without a rest. Empty: nothing to choose |
| `choices()` | Where the road forks after a victory, until the mission begins: for each way `id, name, place, job, offer` (one line), `held` (as `held_there`), `day` (its name, "" for an ordinary one) and `chosen`. The first is proposed. Empty: nothing to choose |
| `told(id)` | A mission as in `campaign.json`, with the words that fit how you came to it |
| `held_there(which = -1)` | Who of yours is held in that mission: `name, type, where` ("in the stable"). Empty when nobody is |
| `Campaign.candidates()` | The twelve: `name, type, quirk, text` (the gift and the price, "" for the usual six), `usual` |
| `Campaign.problem_of_six(names)` | Why a campaign can't begin with these: "Choose 2 more", "At least one scout". "" when it can |
| `missing` | Who was left behind alive: a soldier with `name, type, mission`, and `stayed` when he held them off for the others. Empty when nobody is. He is not in `roster()` or `lost`. `taken` counts how many there have been |
| `if_he_holds(id)` | What would become of this one of the mission that is going on if he held them off (`hold`): "missing" or "lost". "" when he can't, or when the mission is played another way. It plays a copy to the end, so ask it once for each preview |
| `echo` | What the last mission does to the one that comes next: `from, won, habit`. For the rules: show `briefing().echo`. Empty before the first, and in older saves |
| `problem(names, which = -1)` | Why these can't go, to show beside *Start*: "At least 3", "One scout at most". "" when they can |
| `roster(which = -1)` | Each soldier: `name, type, strength` he starts with, `full, wounded, treated` (the medical chest is for him), `missions, skill, about` (his gift and price, or ""), `learns`: the skills he can choose from now (`id, name, text`), empty when he can't, `bond` (`with`, `story` and `does`: two sentences, `short`: one for a full page, `sleeps`: his friend is missing; empty without one) and `once` (a sentence for each bond that ended) |
| `can_treat()` | The names of who can have the medical chest: the wounded, while you have one and don't rest. `treats` is who gets it, or "" |
| `finds` | What was brought home and not used yet: "chest", "grenades" |
| `can_call()` | The types command can send now, empty when none. `replacements` is how many are left |
| `lost` | Who is gone: `name, type, mission` |
| `history` | What was played: `id, won, soldiers` (`name, fate`), `joined`, `held` (who was missing before it) and `found` (as in `close()`). `echo` is the one it was played under, `diary` and `theirs` are for `diary()`, `day` is the kind of day, and `bonds` as in `close()`. Older saves lack the last six. Don't show `setup.set`: that would tell which routes the enemy walks |
| `diary()` | A page for each of `history`: `id, name, place, won, level` ("" when it isn't made) and `cols` of it, `text` (2 to 4 sentences to show as they are), `report` (what the enemy makes of it, the same way, empty in an older save), `ways` (`name, hexes`: where he began and stood after each turn) and `marks` (`name, hex, what`: "down", "missing" or "lost"). The last two are empty for an older save, or when the level has another size now |
| `scars(name)` | The ids of the missions this soldier was down in and lived |

`which` is a place in `history`, for *Play another way*.

## Do

| Call | Does |
| --- | --- |
| `choose(id)` | Takes the other way of `choices()`, until the mission begins. `briefing()`, `rest_choice()`, `held_there()` and `next_level()` are then about that one. False when you can't go there |
| `rest(yes)` | Rest or march, until the mission begins. `roster()` and `proposed` then show them well. False when there is no choice |
| `treat(name)` | The medical chest is for him, "" for nobody. Until the mission begins it can be changed. It is only used when he goes. False when he can't have it |
| `begin(names, start = "", which = -1)` | Begins the mission in `c.mission`. The soldiers of `came` are the first in `mission.soldiers`. With `which` it is played another way: against the other routes, and it changes nothing |
| `mission.give_up()` | *Break off*. Ask first: who is down stays behind, and whom they know of comes home wounded. Then `close()` |
| `close()` | After the mission is over. The result page: `id, won, again` (another way: nothing has changed), `soldiers` (`name, fate`: "home", "wounded", "missing", "lost"), `joined` (someone new, or ""), `stayed` (who held them off for the others, or "". His fate is in `soldiers`), `brought` (`kind, name, text`: who brought something, empty when nobody did), `report` (what the enemy makes of it: sentences to show as they are, or none), `found` (what became of who was held there: `name, fate`, also "held": nobody freed him, so he is lost. Empty when nobody was held), `bonds` (the new ones: `by, who, how`), `next` (the id of the next mission), `over` ("", "won" or "lost") |
| `learn(name, skill)` | For good, so ask twice. Not while a mission is going on. He can also choose later |
| `call_in(type)` | Someone green comes, returns his name |
| `CampaignSave.erase()` | Only for a new campaign, after asking. That one has ended is remembered, in `campaign.json.ended` |

A wounded soldier can be chosen: show "4 of 8". Staying behind for one mission makes him well, and so does `rest(true)`. What resting costs is `rest` in `campaign.json`: it is added to the `alarm` of the mission.

**A fork** is a list in `won` of `campaign.json`. Each way needs an `offer`. `after_win` of a mission has the words that differ when you come there after a victory: here `job` and `text`, in the mission file `briefing`, `goal`, `won`, `lost`, and `names` for who you free. Nothing is saved for it: `history` says whether the last one was won.

**Days** are in `campaign.json`: `"days": ["rain", "fog"]` of a mission are those it can have, and `other_days` is the chance in percent. Which one follows from the seed and how many missions were played, so nothing is saved for it but what it was.

**What you find** is `finds` in `units.json`: `name`, the sentences `there` (with `{where}`) and `home` (with `{who}`), and what it does. `keeps`: it waits until it is used, as the chest. Otherwise it goes through `Setup.change()` for one mission, as an echo does, with its `text`. The history remembers it in `finds`.

**Echoes** are in `campaign.json`, on the mission that causes them: `"echo": {"won": {...}, "failed": {...}}`, each with one effect and its `text`. Where the road forks, a way can have its own instead of `won`, under the id of where it leads. `Setup.change()` puts it in the next mission: `late` and `early` (turns), `signs`, `"told": "reserve"`, `"instead": {"enemy_gunner": "enemy_rifleman"}` (who comes with the reinforcements in the place of whom) and `"old_hand": true` (that mission names him in each set). What the enemy learnt is in `Habits`. It only counts, and is only said, when every set of the next mission has something for it.
