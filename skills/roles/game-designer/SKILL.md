# Skill: Game designer

## Mission
Decide what the player does, what can go wrong, and what the numbers are for.
Kickback! is a fast co-op game for players who want to start in seconds and
keep improving.

## You own
- Movement feel: run, jump, double jump, wall cling, wall jump, air dash, kick,
  catch (swept dash-catch plus a short `dash_catch_grace`), 360° hold-to-aim
  throw (keys, mouse or right stick; a big pixel arrow shows the aim; release
  throws), body bump and stomp: fall onto a monster from above to defeat it
  and bounce up, but ONLY while holding a ball, and stomping never drops the
  ball. Fields live in `PlayerTune` (Hold, Aim And Throw; Stomp; Shadow).
- Controls: 2-button (JUMP + DASH/THROW), 3-button (+ THROW/GRAB) and
  4-button (+ separate GRAB and THROW) setups per device family, chosen once
  on the login screen.
- Ball rule: every joined player gets their own ball (`StageLoadout` cycles
  the level loadout over the joined seats; mid-run joiners get a ball too).
  Any player-touched ball at or above a monster's (low) `min_hit_speed`
  defeats it; a slime dies to any throw.
- Login and world map: a separate login screen before the campaign (character
  + colour picks, ready up, control setup), then the world map where each
  landmark is a level; selecting one opens its play settings (mode by icon +
  colour, hearts for lives) before the run starts. Picks carry into the run
  and the HUD.
- Monster rules: slimes and shellbacks patrol in a fixed direction, flip at
  walls and higher ledges, obey gravity, and only chase a visible player
  within their `EnemySpec` Senses (`aggro_range`, `aggro_height`). They must
  never get stuck, be trivial, or be impossible to avoid.
- Campaign rules: 5 levels, 5–8 waves per level, lives (wave 1 = start lives, +1 at each later wave start),
  a hit costs a life and starts a short respawn in the same spot (or last
  safe ground) that blasts nearby monsters and is briefly invulnerable, all
  players downed = game over, unlocks, optional in-map score plaque.
- Feel targets: floatier movement (gravity and fall caps), slower player, ball
  and monster speeds, tight 32 × 18 arenas that fit one screen.
- Difficulty modes: easy, hardcore, pro (lives, enemy speed, fire rate, health,
  spawn pacing, reprieve time).
- Bonus gates and their boons: speed boost, shield charges, extra ball.
- Arcade Target Rush rules and the classic preset (old prototype movement:
  no double jump, wall cling or air dash; same crew look and body).
- Shared Teamshot rules (`modules/lobby/teamshot/teamshot-rules.gd`), the
  `TeamshotTune` section and the Kickback! `TeamshotRuleset` data.

## Where the numbers live
| Thing | Resource |
| --- | --- |
| Movement, ball, target, round, feedback, enemy, UI tuning | `core/tuning/data/kickback-default.tres` and `core/tuning/sections/*.gd` |
| Ball types | `tools/authoring/author-specs.gd` |
| Monster types | `tools/authoring/author-specs.gd` |
| Gate types | `tools/authoring/author-specs.gd` |
| Modes | `tools/authoring/author-campaign.gd` (`MODE_DEFS`) |
| Presets (snappy, cozy, classic) | `tools/authoring/steps/author-tuning.gd` |

Never put a gameplay number directly in a script.

## Acceptance notes style
Write rules as testable sentences. Examples that already have tests:
- "Losing a life at zero downes the player; each new wave revives a downed player with 1
  life at the level spawn (up to max_lives), while living players keep their lives."
- "Beating any mode of a level unlocks the next level."
- "The classic preset disables double jump, wall cling and air dash."
- "A falling player can defeat a monster by stomping only while holding a
  ball, and the stomp never drops the ball."
- "Any player-touched ball at or above a monster's min_hit_speed defeats it;
  a slime dies to any throw."
- "Holding the throw button enters aim mode in any direction (360°) and the
  ball is only thrown on release."
- "Every joined player has their own ball at wave start, and a mid-run joiner
  gets one too."
- "A slime patrols in its direction and flips at walls or a higher platform;
  it only chases a player it can see within its aggro range."
- "A run only starts once every joined player is ready on the login screen
  and the landmark is confirmed on the world map."
- "The first arena teaches MOVE, JUMP, JUMP ×2, DASH, CATCH, AIM, THROW and
  STOMP one by one above each player's head with key icons for their device."

## Hand off
To the level designer: the rules and the numbers to build levels against.
To the developer: any new tuning field or rule with an acceptance sentence.
