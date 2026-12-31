# Give & Go: franchise plan and constitution

This is the constitution, design bible and roadmap of the **Give & Go**
franchise. It covers every game shipped and planned, the shared framework,
the names, the rules every game obeys, the visual style, the avatar crew and
the marketing pipeline. Game-specific plans live in each game repo (for
example `kickback/docs/campaign-plan.md`, `foodball/docs/foodball-plan.md`
and `foodball/docs/roadmap.md`) and the shared concept note stays in
`docs/mode-boomerang.md`. When a game plan disagrees with a shared rule here,
this document wins.

Status markers: **shipped** (exists in the repository today), **proposed**
(agreed direction, not built), **idea** (open for discussion).

## 1. What Give & Go is

Give & Go is a franchise of **one-screen, local-multiplayer co-op games about
skill, expression, teamwork, fast reactions, throwing things and platforming**.
The name is the core play and the core philosophy:

- **Give:** throw, pass, serve, hand over. Every object is a verb.
- **Go:** move, jump, dodge, catch the return, follow your throw.

One screen. Up to eight players on the couch (designed and tested around
1–4; the input hub fills up to 8 seats). No menus mid-fight. Everything you
can see, you can read; everything you can carry, you can throw; everything
you throw can be passed on. The chaos is fair, the failure is funny, and the
best moments are shared.

## 2. Names: the hierarchy

Use each name for one level of the hierarchy only. A strong name loses its
power when it is reused one level up or down.

| Level | Name | Status | Meaning |
| --- | --- | --- | --- |
| Franchise | **Give & Go** | shipped | Umbrella name, lore, shared roster, visual style, rules |
| Framework | **giveandgo-engine** | shipped | Shared Godot 4.8 code, data rules, art/audio toolkits, skills |
| Game 1 | **Kickback!** | shipped | Ball-bouncing co-op brawler: kick, pass, pop monsters |
| Game 2 | **Foodball** | shipped prototype | Cozy kitchen co-op: throw, pass and serve dishes to waiting customers |
| Game 3 (candidate) | **Comeback!** | proposed | Boomerang concept: throw pathing, one-throw combos, the return catch |
| Shared mode | **Teamshot** | shipped | Co-op score-attack mode in every Give & Go game |
| Foodball's Teamshot mode | **Pass Play** | shipped | Kitchen pass-chain ruleset; seeded weekly row **Pass Play of the Week** |
| Avatar roster | **The Go Crew** | shipped | The 12 shared playable creatures |
| Visual style | **Pass Ticket** | shipped | Bold ticket-print pixel style: finish-line checker/dither bands, bottle-cap ball seal, twin-chevron pass mark, ribbons, halftone |

### 2.1 Verdict on "Teamshot"

**Teamshot is a keeper: use it as the common game mode, not as a game
title.** Reasons:

- It sounds like a team sport, so it fits a franchise about passing and
  scoring together. "Shot" says *score attempt*; "team" says *co-op*.
- It is one word, easy to say, and has no overlap with Kickback!, Foodball,
  Comeback!, Give & Go or the framework. It can be a noun ("play a Teamshot")
  and a label on a menu card.
- It names the *mode*, not the *game*: every Give & Go game has its own
  fantasy (kicking balls, serving dishes, throwing boomerangs), and Teamshot
  is the same idea in each: **one team, one shared score, one shot at the
  high score.**

Name rules for what comes next:

- Game titles are short, punchy action words: **Kickback!**, **Foodball**,
  **Comeback!** The title says what the game is about; the release title
  takes an exclamation mark (Foodball keeps its plain rhythm).
- Never put "Give & Go" in a game title, and never reuse a game title for a
  mode. The franchise mark sits small above each game logo: a **Give & Go**
  lockup on the logo, box art and store pages.
- Modes inside a game are plain names: Campaign, Target Rush, Versus, Lab,
  Teamshot. A mode is named for what the team does, never for the game.
- **Foodball** is the second game (kitchen crew, dishes, customers). Its
  Teamshot ruleset is named **Pass Play** (menu row "PASS PLAY", seeded weekly
  row "PASS PLAY OF THE WEEK"): "passplay" was freed when the game title
  became Foodball and now names that mode only. Tossplay is dropped.

## 3. Franchise pillars

1. **Give, then go.** Every mechanic is a pass or the move after a pass. If a
   new idea cannot be described as give + go, it is not a Give & Go mechanic.
2. **One screen, whole game.** A 1280 × 720 window shows the entire arena at
   once (`CameraRig` zoom 1.25 over a 32 × 18 tile arena). Players never
   scroll, never pan, never open a map mid-fight.
3. **Everything is throwable.** Balls, dishes, boomerangs, crates and each
   other are objects with the same carry / aim / throw / catch / kick verbs.
4. **Co-op first, competition welcome.** Every game ships a co-op mode and a
   versus mode on the same rules. Players who want to compete can, without
   a separate game.
5. **Fair chaos.** Hazards are readable at a glance, telegraphed before they
   act and never spawn on top of a player. Close calls favour the player
   (hurt box inset, forgiving stomp, aim assist on Easy only).
6. **Anyone can be the hero.** No locked roles, no class abilities, no
   pay-to-win. The 12 avatars are 100% cosmetic; any player can do every
   job with any avatar.
7. **Juice with a job.** Squash-and-stretch, hit-stop, bursts, popups,
   FLOW, sound and screen fades confirm what happened. No effect hides a
   hazard.
8. **Reuse before rebuild.** A new game is a new mode folder, data, art and
   tests on top of `giveandgo-engine`. If two games need a piece, it moves
   into the framework.
9. **It must read at a glance.** At 1280 × 720, from the couch: avatars,
   balls, monsters, hazards and goals must be tellable apart by silhouette
   and colour in one frame.
10. **Fun to lose.** Losing a life, a run or a duel is quick, clear and
    funny, then you are back in the action.

## 4. The games

### 4.1 Kickback! — shipped (first game)

- **Hook:** kick everything. A party brawler where the ball is the weapon:
  carry it, aim 360°, throw it, bounce it off walls and pads, kick monsters
  with your body, stomp them while carrying a ball, and catch the return.
- **Content:** Campaign with 10 levels across 10 arena themes (Mossy Ruins,
  Crystal Caverns, Ember Keep, Frozen Spire, Sky Citadel, Sunken Galleon,
  Clockwork Foundry, Thornwood Canopy, Neon Rooftops, Desert Caravan;
  3 difficulty modes Easy / Hardcore / Pro; 59 waves in total; 9 monster
  species; 3 ball types plus the boomerang behavior; 3 boon gates).
  **Target Rush** (solo or co-op target score attack on walled arenas:
  Sunny Yard, Bumper Loft). **Versus** (Duel Court duel on the same rules).
  **Physics Lab** (sandbox for all ball types, gates, slimes and bats, with
  live tuning). **Teamshot** (the shared co-op score-attack mode; Kickback!
  ruleset: Sunny Yard and Bumper Loft, match ball, slime, bat and grub,
  pass chain up to ×6, 5 shared lives, 2 min clock). Shared main menu and
  login screen; up to 8 seats.
- **Role in the franchise:** the reference implementation of every shared
  rule; every framework feature proves itself here first.

### 4.2 Foodball — shipped prototype (second game)

- **Hook:** Overcooked meets Towerfall, in a cozy semi-fantastical bistro.
  A kitchen crew of 1–8 cooks works three kitchens: grab ingredients from
  crates, combine two on a prep board to cook a dish, and throw or pass the
  dish into the serving window of the customer who ordered it. Every guest
  is a good or bad 1x1 tile customer; the last kitchen also has kitchen
  pests (kitchen rats) to stomp or pelt. Bad customers only accept the
  poison brew. Correct orders pay a tip and build a combo; wrong or missed
  orders cost points; every cook shares one life pool against spikes, pests
  and hazards. Three kitchens teach one new mechanic each (ready dishes ->
  poison -> prep boards and pests); 2+ cooks get a tip bonus for clean passes.
- **Content:** three kitchens (Mosslight Bistro, Hearthspice Kitchen,
  Moonpetal Patisserie) on the new `kitchen` theme group (vines, lanterns,
  moonlit windows, shelves, crates, serving windows); 9 ingredients, 10 dishes
  (three of them two-stage signature dishes)
  (Garden Stew, Hearth Pizza, Starberry Tart, Herb Omelette, Moon Melt,
  Starlight Custard) and the Poison Brew, all authored `BallSpec` data; 5
  14 side-view customer kinds (good guests: regular, VIP, big eater, twins,
  picky kid, health inspector, elder, foodie; bad customers: critic, rival,
  snob, rowdy, prankster, glutton) with patience and moods; prep boards,
  crates, poison stills and named serving-window zones; three unique arenas
  that wrap on both axes with entry gaps, tables, chairs, booths, stools and
  counters; customers route dynamically through the open arena to any table;
  thick ink outlines with bright actor halos.
- **Pass Play:** Foodball's Teamshot ruleset
  (`modules/foodball/data/teamshot.tres`, id `foodball`, title "FOODBALL PASS
  PLAY") on the three kitchens with every dish as a ball. **Pass Play of the
  Week** uses the shared seeded weekly mode and local leaderboard.
- **Where it lives:** the sibling project `foodball/` (a Godot project on the
  same engine submodule, not inside Kickback!). Module
  `modules/foodball/{game,ui,authoring,data,tests,art}`; `foodball.tscn`; the
  mode catalog `data/modes.tres` (FOODBALL, PASS PLAY, PASS PLAY OF THE WEEK);
  default profile `data/foodball-default.tres`. Tests
  `tests/test_foodball.gd` and `tests/test_foodball_director.gd`.
- **Role in the franchise:** proves the framework reuse claim: the second
  game is data, art, rules and a HUD on the shared stage, shell and Teamshot
  mode, with a new visual world (bistro interiors blended with nature).
- **Docs:** `foodball/README.md`, `foodball/docs/foodball.md`,
  `foodball/docs/roadmap.md`. The original design plan stays in
  `foodball/docs/foodball-plan.md` (Foodball repo).

### 4.3 Comeback! (working concept: Boomerang) — proposed

- **Hook:** a boomerang comes back, and that one rule turns every throw
  into a plan: where it flies out, what it touches, how it curves home and
  whether you are standing in the right place to catch it. Throw pathing,
  one-throw combos, the return catch.
- **Pillars:** one throw, many hits; the path is the puzzle; the catch is
  the combo button; readable physics; grows out of the existing core.
- **Reused from the framework:** the shipped `BoomerangBallBehavior`,
  `BallBehaviors` registry, aim/throw/catch, wrapping arenas (seams become
  pathing puzzles), stage, chrome, login, UI kit, `FlowMeter`, tuning, The
  Go Crew.
- **New for this game:** `modules/boomerang/` (director, HUD, combo rules),
  a shipped boomerang `BallSpec`, temple/ruin arena themes, the Teamshot
  ruleset (chained hits per throw).
- **Full plan and build order:** [mode-boomerang.md](mode-boomerang.md).

### 4.4 Teamshot — the shared mode (shipped, framework-owned, Dec 2026)

Teamshot is the franchise's common game mode: a co-op score attack where
the team chases one high score. It belongs to the **framework**, not to one
game, so every Give & Go game ships it from day one. It shipped first in
Kickback!.

- **Rules that hold in every game:** one team and one shared score; a fixed
  shot clock; no player elimination (downed players pop back at the next
  beat); the score comes from a chain of **team touches** before a scoring
  event (a pass between two players raises the Teamshot multiplier, and the
  scoring event cashes it in); the run ends when the clock hits zero or the
  team runs out of shared lives; the results panel shows the team score,
  rank (S/A/B/C), and each player's contribution so everyone owns the win.
- **Per-game rulesets (data, not new code):**
  - Kickback! Teamshot: targets and monsters pop out in waves; a ball hit
    or stomp that follows at least one teammate pass scores the multiplier
    chain; walls and pads keep the ball alive.
  - Foodball Pass Play: a rush of tickets; consecutive passes between cooks
    raise the ticket multiplier before delivery.
  - Comeback! Teamshot: one boomerang per throw; hits before the catch
    raise the chain; dropping the catch resets it.
- **Why framework-owned:** it guarantees a shared mode name across the
  franchise, gives every new game a second complete mode almost for free,
  and makes cross-game scores and medals comparable.
- **Shipped shape:** `modules/lobby/teamshot/` (inside the shared lobby
  module, next to Versus, so `modules/` stays at 10 folders):
  `TeamshotDirector`, `TeamshotRules` (pure rules), `TeamshotRuleset` (data),
  `TeamshotHud`, `TeamshotTune` (appended via `TuningProfile.extra_sections`),
  plus `teamshot-setup`, `teamshot-hazards` and `teamshot-feedback`
  helpers and `teamshot.tscn`. Base numbers in `TeamshotTune`: 120 s clock,
  5 shared lives, up to 6   monsters at once, spawn interval 2.2 s → 0.7 s,
  +1 monster max health per 30 s (max +2), pass window 3 s, max multiplier ×6, base score
  25, life bonus 150, ranks S 5000 / A 3000 / B 1500. Monsters stream in
  continuously (no waves); a downed player pops back at the next beat; the
  clock or an empty life pool ends the run and the results panel shows the
  team score, rank and each player's points and passes.
- **Kickback! ruleset:** `modules/lobby/teamshot/data/kickback.tres`,
  authored in `tools/authoring/author-specs.gd` (`_teamshot()`): arenas
  Sunny Yard and Bumper Loft (never the same one twice in a row), match
  ball, enemies slime, bat and grub. One menu row (`MainMenu.ENTRIES`) and
  one login row (`LoginScreen.MODES`); no new login screen. Tests:
  `modules/lobby/tests/test_teamshot.gd`. Capture scene key: `teamshot`.
- **Foodball Pass Play ruleset:** `modules/foodball/data/teamshot.tres` (in
  the Foodball project): arenas Mosslight Bistro, Hearthspice Kitchen and
  Moonpetal Patisserie; every dish as a ball; enemies slime and bat. Catalog
  rows in `modules/foodball/data/modes.tres`: FOODBALL
  (`modules/foodball/foodball.tscn`), PASS PLAY and PASS PLAY OF THE WEEK
  (`modules/lobby/teamshot/teamshot.tscn` with that ruleset).
- **Comeback! ruleset:** `modules/lobby/teamshot/data/comeback.tres` with the
  sun-temple arena (`comeback-arena.tres`), `chain_rule = &"boomerang"` and the
  boomerang ball; the reference game lists it as a mode-catalog row.
- **Modes are data:** `ModeCatalog` / `ModeDef` (`modules/lobby/session/`) drive
  the shared `MainMenu` and `LoginScreen`: game title, subtitle, sticker text
  ("ORDER UP!" for Foodball), mode rows, scene, ruleset path and the `weekly`
  flag. A new game ships its own catalog and `[giveandgo] mode_catalog`
  setting; no menu code changes.
- **Seeded weekly:** `TeamshotWeekly` (`modules/lobby/session/teamshot-weekly.gd`)
  gives each ISO week a fixed seed and a ruleset hash (`weekly_card`,
  `week_info`); `TeamshotLeaderboard` keeps the local best runs per week and
  ruleset. The weekly row shows the week in the HUD and results.

### 4.5 Later ideas — idea

- **Give & Go Party:** one launcher that bundles the games and modes, with
  the shared login, one crew pick and a rotating "mode of the day".
- **Teamshot Global:** shared local leaderboards and weekly seeded Teamshot
  challenges (same seed, same ruleset, same map).
- **Online co-op:** the input hub already turns devices into
  `PlayerIntent` slots; an online layer feeds the same slots. Nothing in the
  game rules may read devices directly, so this stays possible.
- **Crew cosmetic sets:** seasonal costumes layered over the 12 avatars
  (never changing their silhouette or team-cloth rule).

## 5. Core rules shared by ALL Give & Go games

These are the articles of the constitution. Every game must obey them; a
change needs a note in this file.

1. **The shared verbs.** Every game has the same player verbs: run, jump
   (plus the movement kit: double jump, wall cling, air dash when tuned
   on), 2/3/4-button setups, 360° aim while holding, throw, dash, catch,
   body kick and carry-stomp. A game may map new *meanings* onto them
   (a dish, a boomerang) but never add a core button a returning player
   does not know.
2. **One stage, many modes.** Every mode runs on `GameStage` with the same
   actors, contacts, feedback, camera, audio, input hub and chrome. A new
   game replaces data and adds a director, HUD and rules; it does not fork
   the stage.
3. **Arena law.** Tile size 32 px, 32 × 18 tile arenas (`GameSizes`), one
   screen at zoom 1.25. Campaign-style arenas wrap through 1–3 edge gaps per
   axis and pass `ArenaRules` (gaps, mirror, open ratio, clearance, pad
   headroom, spike spacing). Side-mode arenas may be closed boxes. Every
   arena is data (`StageLayout`) and works in the Lab.
4. **Fair hits.** The hurt box is inset 4 px per side; stomps are forgiving;
   monster hit boxes get `EnemyTune.hit_bonus` reach; contact with spikes,
   monsters and shots always does exactly one readable thing. Close calls
   favour the player.
5. **Passing matters.** Every game must have at least one mechanic where
   giving the object to a teammate is better than keeping it (pass growth
   in Kickback!, pass chains and prep-board dishes in Foodball, the catch in
   Comeback!).
6. **The three difficulties.** Every campaign-style mode offers Easy /
   Hardcore / Pro, tuned only through the profile (lives, aim assist, speed
   and damage knobs); content, levels and unlocks decode from the same data.
   Easy may add aim assist; Hardcore and Pro never do.
7. **FLOW and rewards.** Skill events feed a `FlowMeter`; full FLOW briefly
   boosts and rewards the team. Each game copies the pattern of
   `FlowRules`/`FlowRun` with its own skill table.
8. **Boons and goals.** Bonus gates reuse `GoalSpec` (Speed, Shield, Extra
   Ball); new boons are one enum value plus one `StageContacts` branch.
9. **Monsters are fair and never stuck.** Enemies are data (`EnemySpec` +
   behavior script in the `EnemyBehaviors` registry) and must pass the
   exhaustive `EnemyStuckProbe`; hazards are telegraphed.
10. **Players are never locked out.** 1–8 seats through `InputHub`; any mix
    of keyboards and gamepads; hot-join in the shared login; in-play joining
    and leaving can be locked only by a mode that needs it; no role or
    avatar is gated behind progress.
11. **The same shell everywhere.** One `MainMenu` and one shared
    `LoginScreen` (join, pick crew avatar + colour, ready) launch every
    mode and every game. `GameChrome` provides pause, settings, tuning and
    debug text behind `debug_visible()`. `ResultsPanel` ends every run.
12. **Nothing hard-coded.** Numbers live in tune sections or specs; new
    mode numbers go through `TuningProfile.extra_sections`; art and audio
    are generated by `tools/generate-assets.py`; generated files are never
    edited by hand.
13. **The law of the codebase.** `.gd` and `.py` files stay at or below 500
    lines; every folder holds at most 10 non-dot entries; modes never
    reference each other's classes (share through `core/` or a lower
    shared module); navigation uses guarded scene paths in
    `tools/framework.json` / `NAV_PATHS`. `python tools/lint-structure.py`
    enforces it.
14. **Anyone can be the hero.** The Go Crew is cosmetic. Balance never
    depends on which avatar or colour a player picks.

## 6. Terminology (glossary)

| Term | Meaning |
| --- | --- |
| **Give & Go** | The franchise; the pass-and-move play; the engineering rule of every mechanic |
| **giveandgo-engine** | The shared framework repository (`Pandaqi/giveandgo-engine`) |
| **Go Crew** | The 12 shared playable avatars |
| **Avatar / crew row** | One of the 12 characters (row of the sheet); purely cosmetic |
| **Team-cloth** | The neutral-grey parts of an avatar (scarf, sash, gi, wings, suit) that take the player colour |
| **Own colours** | An avatar's painted identity colours (hat, skin, beard, feathers) that never take the team colour |
| **Ink** | The dark outline colour (32, 32, 32) shared by all pixel art |
| **Team colour** | The player colour picked on the login screen; drives team-cloth and the halo |
| **Halo** | The player-coloured glow around an avatar, readable against any arena |
| **Pass Ticket** | The visual style: finish-line checker/dither bands, ball seal, twin-chevron pass mark, ribbons, halftone, stickers, pixel type |
| **Arena** | One-screen tile stage (32 × 18 tiles of 32 px) |
| **Edge gap / wrap** | Opening on opposing arena edges that wraps movement around the screen |
| **Gate / boon** | A bonus pickup gate granting Speed, Shield or an Extra Ball |
| **Wave** | One authored spawn group of a campaign level |
| **Landmark** | A campaign level's spot on the world map |
| **Flow** | The shared charge meter that fills from skill and rewards the team when full |
| **Teamshot** | The shared co-op score-attack mode: one team, one score, one chain |
| **Target Rush** | Kickback!'s side score-attack mode on closed arenas |
| **Duel / Versus** | Kickback!'s competitive mode on the same rules |
| **Lab** | The sandbox mode with live tuning and every object |
| **Stage / StageLayout / StageLoadout** | The shared world, its arena+spawns data, and what a mode loads into it |
| **Spec** | Data resource describing content (BallSpec, EnemySpec, GoalSpec, LevelSpec, ...) |
| **Tune / profile / preset** | Tuning sections grouped in a TuningProfile, saved and loaded as presets |
| **Kit** | The asset kit: `tools/art/` generators; `UiKit` is the UI helper layer |
| **Content pipeline** | `generate-assets.py` → import → `author-resources.gd` → tests → capture |

## 7. The Go Crew: shared avatars

**The Go Crew** shipped with this plan: 12 distinct, non-human, vaguely
humanoid tile creatures in the 1 × 1 squish style (~1 tile, 44 px frame with
a 36 px feet line). Every Give & Go game uses the same sheet
(`modules/players/art/players-compact.png`, generated by `tools/art/crew/`).

| Row | Avatar | Archetype | Silhouette hook | Own colours |
| --- | --- | --- | --- | --- |
| 0 | **Wizard** | The mage | Bent pointed hat with a star, glowing orb staff | Purple hat, cream face, gold star, blue orb |
| 1 | **Explorer** | The ranger | Pith helmet, big backpack, rolled scroll, scarf | Khaki clothes, brass lamp, parchment |
| 2 | **Knight** | The guardian | Bucket helm with team plume, round shield | Steel helm, visor slit, gold trim |
| 3 | **Dragon** | The beast | Horns, snout, wings and a spade tail | Green scales, orange horns, cream belly |
| 4 | **Ninja** | The trickster | Cat-eared hood, eye slit, headband tails, katana | Indigo hood and gi, peach face |
| 5 | **Pirate** | The rogue | Tricorn hat, parrot, eyepatch, hook hand | Plum coat, red parrot, gold buckle |
| 6 | **Chef** | The maker | Tall cream toque, moustache, wooden spoon | White toque and coat, ginger moustache |
| 7 | **Robot** | The machine | Square monitor head, antenna, chest lights | Grey steel, cyan screen, amber lights |
| 8 | **Astronaut** | The voyager | Bubble helmet, alien face, life-support pack | Silver helmet, green face, purple visor |
| 9 | **Ghost** | The spirit | Floating sheet body, gold halo, pink cheeks | Gold halo, pink cheeks, cream eyes (sheet body is team cloth) |
| 10 | **Viking** | The brawler | Horned helm, big ginger beard, round shield | Steel helm, ginger beard, oak shield |
| 11 | **Mushroom** | The sprite | Giant cap with spots, leaf sprout | Coral cap, cream spots, green sprout |

Default picks for the first four seats: Wizard, Explorer, Knight, Dragon.

### 7.1 Avatar art rules (the law of the crew)

- **Frame:** 44 × 44 px, feet on y = 36, one empty pixel row at the top so
  the outline and halo never clip. The sheet is 18 frames wide × 12 rows
  high (792 × 528 px).
- **Frames:** IDLE, RUN_0–RUN_3, JUMP, FALL, KICK, HOLD, CHEER, DASH, HURT,
  THROW, CATCH, CLING, WIN, LOSE, WAVE (indices 0–17, `PlayerAnim.Frame`). New
  actions are appended as new columns; existing indices never move.
- **Colour law:** ink is grey (32, 32, 32). Identity colours (hat, face,
  feathers, beard, belly) are painted saturated and stay. Team-colour cloth
  is painted in the neutral grey ramp (250, 214, 170, 116, 78). The player
  shader multiplies neutral pixels (saturation < 0.05, brightness > 0.24)
  with the player colour and leaves ink and own colours alone; portraits use
  the same rule at runtime (`PlayerPortrait`). No avatar is identifiable by
  its cloth colour alone.
- **Silhouette first:** each avatar must read from its shape alone (hat,
  horns, wings, halo, cap, antenna, helmet, hook) in one colour, at 30 px.
  Every avatar carries at least one big shape above or beside the head.
- **Face:** big eyes, a mouth or beak or snout, one readable expression;
  blush optional. No avatar is a plain human; every avatar is a creature,
  a costume-shaped being or an archetype with a prop.
- **Facing:** all frames are drawn facing right (the visual flips left) and
  squash/stretch, bob, lean and flashes are applied by the engine.
- **One sheet for all games:** a game never edits the crew sheet for one
  mode. A game that needs a costume ships a new sheet variant under its own
  `modules/<mode>/art/` and keeps the crew as the default. The override path
  is shared: `PlayerVisuals.set_costume(name or res:// path)`,
  `Player.apply_skin(..., costume)`, `stage.set_crew_costume(costume)`;
  `PlayerPortrait.texture(..., costume)` and `make_icon(..., costume)` tint
  portraits with the same rule.

### 7.2 How to add or change an avatar

1. Paint it in `tools/art/crew/roster_a.py` or `roster_b.py` with the
   helpers in `paint.py`, using the 15 poses in `sheets.py`.
2. Run `python tools/generate-assets.py sprites`; check the pre-outline
   clipping and preview the sheet tinted in four team colours.
3. Update `AVATAR_NAMES` in `sheets.py` and `PlayerAnim.CHARACTER_NAMES`,
   `CHARACTER_COUNT` and the login pick count; add the row to the table
   above and to the README.
4. `test_player_sizes` must pass: 12 unique avatars, 18 frames, each with
   team-cloth and own colours, portraits tint correctly.
5. Capture a login still (`python tools/dev/marketing.py --only ui`) and
   look at it at real size before keeping the change.

## 8. Visual style: Pass Ticket in a pixel diorama

The Give & Go look is **Pass Ticket**: bold ticket-print graphics on top of a
soft, glowing pixel diorama. Two layers that must never fight:

- **The world (diorama):** hand-painted 640 × 360 backdrops stretched behind
  32 px autotiled arenas, each biome with its own palette, glow, depth
  layers, lanterns and animated fireflies; tiles with caps, cracks and
  character; particles for dust and sparks; bouncy pads with the signature
  checker top. Fourteen themes ship today: the ten classic themes (Mossy
  Ruins, Crystal Caverns, Ember Keep, Frozen Spire, Sky Citadel, Sunken
  Galleon, Clockwork Foundry, Thornwood Canopy, Neon Rooftops, Desert
  Caravan), three bistro kitchens for Foodball (Mosslight Bistro,
  Hearthspice Kitchen, Moonpetal Patisserie) and the Sun Temple.
- **The print (Pass Ticket):** deep navy halftone backdrop, the **ball seal**
  (a bold bottle-cap badge with rivets and a dither crescent, never rotated)
  behind titles, the **twin-chevron pass mark** (`>>`, mirrored on the right
  so both point at the middle), **finish-line bands** (two checker rows that
  fade into dither over ink rules) at the top and bottom of screens, HUDs,
  loading transitions and capsules, level ribbon stickers ("GRAB · PASS
  · POP!", "ORDER UP!"), chunky pixel type from the Pixeloid family with
  offset shadows, keycaps, ticket-like cards with corner brackets and
  coloured top bars, sticker-like mode tickets. `PopStyle` and `UiKit` carry
  it; the flower/cloud puff and the old spiky star are gone everywhere.

**Characters:** The Go Crew, in bold ink + own colours + team-coloured cloth
with a coloured halo. Everything else (monsters, balls, FX) shares the ink,
the squash-and-stretch spring and the dark-outline shader.

### 8.1 Rules of the look

- Ink outlines on every actor; no soft anti-aliased pixels in sprites or UI.
- One readable accent per arena, one dominant palette per biome; hazard
  colours (spikes, enemy shots) never match the accent of a boon.
- UI sits on the screen unboxed with outlines/shadows; boxes only group
  (cards, modal boards, popups). Reuse `UiKit`, never hand-roll a panel.
- Type sizes come from `UiTune`; headings are bold pixel capitals, captions
  are small caps ribbons.
- Every screen has one Pass Ticket signature (finish-line band, ball seal,
  twin-chevron pass mark, ribbon and/or sticker) so the franchise is
  recognizable in a single screenshot.
- **Pixel-grid rules for key art and marketing:** nothing is rotated; every
  sprite is drawn at an integer 1x/2x/4x scale only; every element sits on
  the same pixel grid as the 1:1 gameplay stills; anything that overlaps is
  separated on purpose (the front piece has an outline, shadow or glow, or
  the back piece is dimmed); marketing leads with framed real arenas and
  actions, not four random characters and text.

### 8.2 How to make the visual style stronger and bigger

Prioritized; the top of the list is the cheapest big win.

| Priority | Idea | Touches |
| --- | --- | --- |
| **Now** | Use the 12-avatar crew on the Steam page, box art and login as the franchise cast; build the **Give & Go** mini-lockup above each game logo | art, marketing kit |
| **Done** | Hero key art and every Steam capsule size: clean real in-arena stills (`clean=1`: real cooks, 1x1 customers and dishes inside the arena at world scale, integer zoom, no pasted sprites) plus finish-line bands, the ball seal and the twin-chevron pass mark; three bold layouts a/b/c, drawn by `tools/dev/steam-art.gd` and refreshed by `python tools/dev/marketing.py --only capsules` | marketing kit |
| **Done** | Avatar expression pack: WIN, LOSE and WAVE columns appended (18 frames per avatar) for results panels and login poses | `tools/art/crew/` |
| **Next** | Team patterns: a second neutral-grey ramp painted as stripes/chevrons so players can pick a colour *and* a pattern (colour-blind safe) | shader + `paint.py` |
| **Done** | One signature biome per new game: three kitchen interiors for Foodball, the Sun Temple for Comeback!; 10 classic themes stay for arena variety | `tools/art/themes_*.py` |
| **Next** | Per-avatar voice blips (one short chirp per crew row) and a mascot sting per biome | `tools/art/audio.py`, `Sfx` |
| **Next** | Animated title screens: slow-pulsing ball seal, blinking stars, a crew member peeking; world map weather and day/night palette variants | `PopStyle`, `UiKit` |
| **Later** | Boss arenas with a pop-up intro card and a health ribbon; foreground parallax silhouettes | arenas, enemies |
| **Done (path)** | Costume sheet overrides per game (chef whites for Foodball, explorer gear for Comeback!) through the shared costume path, never replacing the crew; the sheets are optional art in `modules/<mode>/art/` | per-game `modules/<mode>/art/` |
| **Later** | Sticker pack and emotes from the crew and monsters for Steam and social posts; seasonal palette-swap events | marketing kit |

Guardrail: every visual addition must keep the **read at a glance** test and
the **one accent per arena** rule. If it adds noise over gameplay pixels, it
belongs in the background, not in the arena layer.

## 9. The framework: what it gives, what it should give

**Today (`giveandgo-engine`, shipped):** tile arenas and rules, grid/mover,
wrapping; balls with pluggable behaviors; players with the full verb kit,
aim/throw/catch, body kicks, respawn, the shared 12-avatar crew (18 frames,
WIN/LOSE/WAVE poses, costume sheet overrides, colour-blind team patterns) and
portraits; 9 monster behaviors and specs; shared `GameStage`, contacts,
feedback, camera, hit-stop, audio, input hub, debug; goals/boons; stage
extras `ThreatSweep`, `LivesLedger`, `Scoreboard`, `SpawnPortal`,
`StageDebug`; shared hooks `ArenaSpec.markers`, `stage.add_zone`,
`stage.spawn_item`, `stage.set_crew_costume`; `MainMenu`, `LoginScreen`,
`LobbySession`, `ModeCatalog`/`ModeDef`, `PlayerPicks`, Versus mode and the
shared Teamshot mode (director, pure rules, HUD, tune section, ruleset
resource, seeded `TeamshotWeekly` + `TeamshotLeaderboard`); `UiKit`, `UiTheme`,
`PopStyle`, `PauseMenu`, `SettingsPanel` (screen shake, flash strength,
colour-blind patterns, large text, toggle aim, swapped pad buttons),
`ResultsPanel`, `JoinCards`; `Replay` tapes + `ReplayExport` (GIF/WebM);
tuning sections, presets, live panel; 14 arena themes (10 classic, 3 kitchen,
Sun Temple); authoring tools, art/audio generators (including `tools/art/crew/`
and the tiled world-map toolkit); demo bots and capture (still/clip, hires,
replay, GIF/WebM); test kit, warning gate, structure lint, contract tests;
role skills; docs; the runnable `template/` project; and the `foodball/` game
as the second worked example. Shared with every game through
the `giveandgo-engine` git submodule at the root of every game repo.

**The marketing pipeline (shipped with this plan):**
`python tools/dev/marketing.py` reads a per-game
`tools/dev/marketing-plan.json` and records the whole media kit in one
command: UI and arena stills (1280 × 720 PNG), gameplay clips (60 fps H.264
MP4), a concatenated `showcase.mp4`, a 1080 × 1920 vertical and a 1080 × 1080
square version on a blurred background, and a captioned `README.md`. The
`capsules` group runs `tools/dev/steam-art.gd` to draw the key art and every
Steam capsule, library art, page background and client icon (`.png` + `.ico`)
and writes the store copy (`store/steam-page.md` + `store/steam-page.json`:
short and long description, feature list, tags, genres, requirements, asset
checklist); `--only store` rewrites only the store text. It builds on the
shared `capture.sh`/`capture.gd`/`bot-pilot.gd` drivers, so a later game
only writes its own plan. Details: `docs/marketing.md`.

**North Star status:** follow-ups 3–10 from section 13 shipped in Dec 2026
(accessibility, template refresh, expression pack and costume override,
weekly Teamshot and leaderboard, Foodball, replay and GIF/WebM export,
marketing release pass, Comeback! prototype). 12 is partly done (costume
override shipped; the Give & Go Party launcher is still proposed); 1, 2 and
11 remain open. The earlier seven-item North Star list is kept and superseded
by section 13.

Framework rules stay: data first, no cross-mode classes, ≤ 500 lines per
file, ≤ 10 entries per folder, tests for shared behavior, docs updated with
the code, commit + push the engine repo, then bump the submodule pointer in each game.

## 10. Roadmap

| Phase | Focus | Exit criteria |
| --- | --- | --- |
| **0. Foundation** (done) | Kickback! playable on 10 levels; framework extracted; Go Crew shipped; marketing pipeline; this plan | `tools/check.sh full` green; framework in sync and pushed; marketing kit recorded |
| **1. Kickback! launch** (now) | Teamshot in Kickback! (done, shared `modules/lobby/teamshot/`); key art, capsules and Steam page text from the marketing kit (done); weekly Teamshot (done); balance pass on Hardcore/Pro; demo build; Steamworks platform kit | Teamshot playable in Kickback!; store page live; demo build and store assets uploaded; full check green |
| **2. Foodball** (shipped prototype, Dec 2026) | Second game in the sibling project `foodball/`: kitchen arena themes, recipes, serving rules, Pass Play Teamshot ruleset, Pass Play of the Week row, own marketing plan | Playable prototype shipped; marketing plan written; stills, Pass Play clip and showcase montages recorded; Steam art/store kit, press kit and launch art pass still open. New game obeys section 5 and reuses Teamshot with data only |
| **3. Comeback!** | Boomerang game; ships boomerang `BallSpec`; chain Teamshot; 3D only re-evaluated after the 2D release (prototype shipped: ruleset, sun-temple arena, boomerang ball, catalog row) | Remaining: full game modes on the boomerang core; boomerang stays playable in Kickback!'s Lab through the shared ball specs |
| **4. Franchise multipliers** | Give & Go Party launcher with the shared login and mode of the day; seeded weekly Teamshot (done); crew cosmetic sets; online co-op bridge | One login launches every game and mode; Teamshot seeds comparable across games (weekly seeds and local leaderboards are in) |
| **5. Later bets** | Online co-op release, anthology bundles, platform achievements | Decided on data from phase 4 |

Order rule: build shared pieces in the framework **before** the second game
needs them; ship each game only when it would still be fun with the
franchise name removed.

## 11. Constitution checklist (definition of done)

For any new game, mode or major feature in the franchise:

- [ ] It is describable as give + go, and follows the 14 shared articles.
- [ ] It uses the shared stage, chrome, login, HUD kit and Pass Ticket motif.
- [ ] It uses The Go Crew sheet (or a documented override) and tints
  team-cloth only.
- [ ] Its numbers live in tune sections/specs; its content is authored, not
  hand-edited; its art/audio comes from `tools/generate-assets.py`.
- [ ] `python tools/lint-structure.py` passes; `bash tools/check.sh full`
  passes; `tools/check-warnings.py` is clean.
- [ ] Real frames were viewed at 1280 × 720 (stills/clips); the crew and
  hazards read at a glance.
- [ ] `python tools/dev/marketing.py` records the game's media kit.
- [ ] Shared changes are committed and pushed to `giveandgo-engine`, and
  every touched game's submodule pointer is committed.
- [ ] Docs updated: this plan's game section and roadmap, README, workflow.

## 12. Decisions log

| Date | Decision |
| --- | --- |
| 2026-12 | "Give & Go" chosen for the franchise; the engine repo renamed to `giveandgo-engine`. |
| 2026-12 | **Teamshot** accepted as the shared co-op score-attack mode name (not a game title). |
| 2026-12 | Player avatars replaced by **The Go Crew**: 12 creatures, one 15-frame sheet (now 18 frames after the expression pack), full-colour sprites with team-cloth tinting; classic archer sheet and look removed. |
| 2026-12 | Marketing pipeline added to the framework as `python tools/dev/marketing.py` with a per-game plan and montage output. |
| 2026-12 | This constitution added as `docs/franchise-plan.md` and shared through the framework. |
| 2026-12 | **Teamshot** shipped as the first shared framework mode in `modules/lobby/teamshot/` with the Kickback! ruleset `data/kickback.tres`; live menu row "TEAMSHOT" and shared login row; tests in `modules/lobby/tests/test_teamshot.gd`. |
| 2026-12 | **Steam art + store kit:** `tools/dev/steam-art.gd` draws the Go Crew hero key art and every Steam capsule/library art/page background/icon; `marketing.py` adds `capsules` and `store` groups and writes `store/steam-page.md` + `.json`. |
| 2026-12 | **Submodule model:** `giveandgo-engine` is a git submodule at the root of every game repo (`giveandgo-engine/`), used directly at `res://giveandgo-engine/...`. Raw copy/sync removed. The engine owns shared modules, tools, the art toolkit + theme builder, dev pipeline and reference data; games own their modes, themes, art generators, catalogs and docs. |
| 2026-12 | **Name swap:** the food game is **Foodball**; "Pass Play" now names Foodball's Teamshot mode (and "Pass Play of the Week" its seeded weekly row). Tossplay is dropped. |
| 2026-12 | **Foodball shipped** as the second Give & Go game (sibling project `foodball/`): three kitchens, 9 ingredients, 10 dishes + poison (3 signature dishes), 5 customer kinds, Pass Play teamshot ruleset, weekly row. |
| 2026-12 | **Outlines + arrow + Foodball identity:** shared pixel-perfect outline shader (`core/fx/outline.gdshader` + `PixelOutline`) on players, monsters, balls/dishes, stations, customers and order icons; fixed right-pointing menu arrow icon; Foodball tickets show recipe cards (ingredients → dish) and Foodball owns its three kitchen themes, recipes and Pass Play catalog. |
| 2026-12 | **Accessibility pass:** screen shake and flash strength, colour-blind team patterns (stripes, chevrons), large text, toggle aim, swapped gamepad buttons; shared `GameSettings` + settings panel. |
| 2026-12 | **Game template refresh:** runnable `template/` project (director, authoring stub, Teamshot ruleset stub, marketing plan, contract tests) and the new-game checklist `docs/new-game.md`. |
| 2026-12 | **Go Crew expression pack:** WIN, LOSE and WAVE frames appended (18 frames per avatar); costume sheet override path and portrait tinting. |
| 2026-12 | **Seeded weekly Teamshot + local leaderboard:** ISO-week seed, ruleset hash, local best runs per week and ruleset; "Teamshot of the Week" row in Kickback! and "Pass Play of the Week" in Foodball. |
| 2026-12 | **Replay and export:** `Replay` tapes record `PlayerIntent` streams; `Replay.Pilot` plays them back; `capture.gd` records, replays and exports GIF/WebM with ffmpeg. |
| 2026-12 | **Marketing release pass:** `--hires` 1920 × 1080 stills, `--only variants` A/B capsules, `--pack` press kit. |
| 2026-12 | **Comeback! prototype:** boomerang-chain Teamshot ruleset, sun-temple theme, boomerang ball spec; listed in the reference game's catalog. |
| 2026-12 | **Stage extras and hooks:** `ThreatSweep`, `LivesLedger`, `Scoreboard`, `SpawnPortal`, `StageDebug` live in `modules/stage/extras/`; `ArenaSpec.markers`, `stage.add_zone`, `stage.spawn_item` and `stage.set_crew_costume` are shared hooks; capture gains `ruleset=` and `kitchen=` keys. |

## 13. Ranked follow-ups (Dec 2026)

The most valuable next steps from the franchise plan, the Go Crew avatars
and the marketing pipeline, plus new ideas. Ranked by value. Status as of
Dec 2026: 3–10 shipped (marked Done); 12 is partly done; 1, 2 and 11 are open.
Effort: S (days), M (a week or two), L (a month or more), XL (multi-month).

| # | Follow-up | Why it is valuable | Effort | Status | Source |
| --- | --- | --- | --- | --- | --- |
| 1 | **Steam launch pack:** export preset + one-command build/demo build (`tools/dev/build.py`), `steamcmd` depot/upload scripts generated from `store/steam-page.json`, and an upload checklist (capsules, screenshots, trailer, store text) | The kit already makes every asset and text for the store page; the only missing piece for a real Steam release is the repeatable build and upload step | M | **Open** | new; Phase 1 exit criteria |
| 2 | **Steamworks platform kit:** data-driven achievement/stat specs per game, cloud save of presets/progress, a thin `Steam` adapter that is a no-op without Steam | Achievements, cloud saves and stats are expected on Steam and give players long-term goals (ranks S/A/B/C per arena, pass-chain records) | M–L | **Open** | §9 North Star 7 |
| 3 | **Accessibility and comfort pass:** screen-shake and flash intensity, colour-blind team patterns (stripes/chevrons on team-cloth), larger text, hold-vs-toggle for aim/hold, remappable pad buttons | Broadens who can play, helps Steam Deck and keyboard-only players, low code risk in shared tunables | S–M | **Done:** `GameSettings` screen shake, flash strength, team patterns (stripes, chevrons), large text, toggle aim, swapped jump/dash pad buttons; settings panel rows and tests | §9 North Star 4; §8.2 |
| 4 | **Game template refresh:** `docs/new-game.md` + template project with a mode skeleton, menu/login rows, Teamshot ruleset stub and marketing plan stubbed; contract tests | Every next game boots with the shared login, one arena and a Teamshot ruleset on day one, so Foodball/Comeback! start from data instead of plumbing | M | **Done:** `template/` project (director, authoring stub, Teamshot ruleset stub, marketing plan, `test_contract.gd`), rewritten `docs/new-game.md` | §9 North Star 2 |
| 5 | **Go Crew expression pack + avatar hooks:** append WIN, LOSE and WAVE frames (append-only columns), per-game costume sheet override path, poses in the results panel and login | Makes the crew feel alive in results/stills, strengthens the franchise cast on the store page, and opens costume sets per game | S–M | **Done:** 18-frame crew sheet (WIN, LOSE, WAVE), costume override path (`set_costume`, `apply_skin(..., costume)`, `set_crew_costume`), tinted portraits, login poses | §8.2 Now; §9 North Star 3 |
| 6 | **Seeded "Teamshot of the week" + local leaderboard:** fixed seed and ruleset hash per week, a `TeamshotWeekly.weekly_card(seed)` card, local best runs per seed and arena | Turns Teamshot into a reason to return; the seeded capture already exists, so the mode becomes comparable across players and games | S–M | **Done:** `TeamshotWeekly` (ISO-week seed, ruleset hash, card, HUD/results) + `TeamshotLeaderboard`; "Teamshot of the Week" and "Pass Play of the Week" catalog rows | §4.5 Teamshot Global; §9 North Star 5 |
| 7 | **Foodball vertical slice:** kitchen arena theme, dish balls + serving director, Teamshot ruleset, own marketing plan | Proves the framework reuse claim (second game, Teamshot by data) and gives the next title a playable core | L | **Done:** sibling project `foodball/` with 3 kitchens, recipes, serving rules, Pass Play ruleset, weekly row and marketing plan | §4.2; §10 Phase 2 |
| 8 | **Replay/ghost recording + GIF export:** record `PlayerIntent` streams per slot (the hub already abstracts devices), replay a run, export short GIF/WebM from the capture driver | Best moments become shareable clips for social posts and store page extras; also the base for ghosts and online later | M | **Done:** `Replay` (`.replay` tapes), `Replay.Pilot`, `ReplayExport` (GIF/WebM), capture `replay=`, `gif=`, `webm=` keys and tests | §9 North Star 5; new |
| 9 | **Marketing release pass:** optional 1920 × 1080 stills, capsule A/B variants from `steam-art.gd` (Ticket Band, Big Type, Ticket Stub layouts and palettes), press-kit zip (`marketing.py --pack`) | Steam recommends 1920 × 1080 screenshots and a press kit; variants cost little on top of the data-driven capsule generator | S | **Done:** `--hires` 1920 × 1080 stills, `--only variants` A/B capsules, `--pack` press-kit zip with a press release | new; marketing pipeline |
| 10 | **Comeback! prototype:** boomerang chain Teamshot ruleset (hits before the catch raise the chain), sun-temple theme | Second franchise twist on the shared mode; the boomerang ball behavior already ships | L | **Done:** `comeback.tres` (chain_rule boomerang), `comeback-arena.tres`, Sun Temple theme, boomerang ball spec, catalog row, `test_comeback.gd` | §4.3; §10 Phase 3 |
| 11 | **Online co-op bridge:** transport that fills `PlayerIntent` slots (room codes, input relay), no rule reads devices | Opens online co-op later without touching any game rule; large, so keep for after launch data | XL | **Open** | §9 North Star 6 |
| 12 | **Give & Go Party launcher and crew cosmetic sets:** one launcher with shared login and mode of the day; seasonal costumes layered on the 12 avatars | Franchise multiplier once two or more games ship; needs the catalog first | L | **Partial:** mode catalog + costume override path shipped (follow-up 5); the Give & Go Party launcher is planned only | §4.5; §10 Phase 4 |

Recommended order of work now: 1 (Steam launch pack) and 2 (Steamworks
platform kit) to finish the Kickback! launch, then 11 (online co-op bridge)
when launch data is in; 12's Party launcher comes after Foodball's launch
pass. Done items stay listed as the record; the North Star items they came
from are kept in section 9.
