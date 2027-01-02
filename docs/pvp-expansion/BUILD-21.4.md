# Report · Build 21.4

Strategic reserve, combat validation and stabilization on top of Build 21.3b.

- **Branch:** `pvp/bvb-21.3b` (`4744ca2` → this commit), PR [#26](https://github.com/athenax23x/plague-invader-offline/pull/26) into `claude/project-thread-phh5oa`. `main` was not used.
- **Input:** the Idle Survivors 1.0.22 work folder and LuaJIT on this machine. Nothing from the game is in Git.
- **Scope:** Build 21.4 items 2 to 8. No Pick and Ban, no Fearless Draft, no APK, no merge of a PR, no change to `tools/il2.py` or `test/unreleased_heroes.lua` (both were already modified in the working tree and were left alone).

| Part | Code | Test |
| --- | --- | --- |
| A · Hero name from the saved hero's `baseId` | `Bvb.lua` (`bvb.name`) | `bvb.lua` |
| B · One snapshot for the reserve picker | `Bvb.lua` (`bvb.snapshot`), `Series.lua` (`c.pick`) | `bvb.lua`, `phone_arena.lua` |
| C · Reserve persistence | `Bvb.lua` (`bvb.setReserve`, `bvb.picked`, `bvb.reserveHero`) | `bvb.lua` |
| 4 · Strategic automatic reserve | `Bvb.lua` (`bvb.worth`, `bvb.why`, `bvb.recommended`) | `bvb.lua` |
| 5 · Rival reserve by identity and record | `Bots.lua` (`api.reserveScore`, reserve block), `Battle.lua` (reserve scaling) | `bvb.lua` |
| 6 · Power and fairness | `Battle.lua` (`lineups`) | `bvb.lua`, `battle.lua` |
| 3 · Actual reinforcement combat | engine, not the mod | **BLOCKED** — see below |

## 3 · Reinforcement combat: the sixth hero never enters the Arena fight

The Build 21 payload is built and sent, but the engine never fields it. Confirmed by reading the engine scripts and by running a full Arena fight in the simulator with a reserve set.

Engine evidence (Idle Survivors 1.0.22 client, private work folder):

- `lua/lua/battle/creater/bfzonecreater.lua.txt` picks `BFZoneReinforce` only for `zonecfg.type == 5`.
- `ConfigMgr ... BaseInstanceZone` id `10` (the Arena zone, `Arena.lua` `PLAYER_ZONE = 10`) has `type = 1`. A probe printed `zonecfg 10 1`, and the live zone has no `IsReinforceNull` / `CreateAttackerReinforce` method, so it is a plain `BFZone`.
- `lua/lua/entity/battlefieldinfoentity.lua.txt` `AnalysisReinforceTeamInfo` (line 270) keeps only `heroData.side == 1` entries, in the attacker team's reinforce formation. The rival's reserve (`side = 2`) is discarded while parsing the battle info.
- `lua/lua/battle/logic/bfzone/bfzonereinforce.lua.txt` is the only code that deploys a reinforcement, and only inside zone type 5.

Runtime probe (script in a temp copy of `test/`, not added to the repo; Arena fight with six saved heroes, reserve 107, formations 30014/40002/10018/30015/30018):

- Zone `100001`, `prepare.on = true`; after start the battle ran to settlement (`battleTime` 10.77 s).
- Initial units: five for camp 1, five for camp 2.
- Units seen beyond the initial five over the whole fight: **0 for camp 1, 0 for camp 2**.
- The attacker's `ReinforceFormation` still holds the one parsed entry (the player's sixth); the rival's sixth has no place in the engine to go.

Conclusion: the sixth hero travels in `battleReinforceHeros` and is shown on the pages, but it does not fight. Every acceptance item of Build 21.4 §3 that needs the reserve on the field — entry, position, targeting, skills, energy, gear, settlement — is therefore **BLOCKED** and **ANDROID QA REQUIRED** once a fix exists. The mod-side payload tests in `bvb.lua` prove only the payload.

What a fix would need (not approved, not started):

1. Make the Arena battle use a zone of type 5 (`BaseInstanceZone`), or start an Arena fight through a battle type whose zone config is type 5. Needs the game to have such a zone for player battles, or a mod-side zone patch, and needs verification that `BFZoneReinforce` handles an Arena fight (preparation phase, 30 s placement, orders, result settlement, `WndBattleSettlement`).
2. The rival side (`side = 2`) is not handled by `AnalysisReinforceTeamInfo` at all; a rival reserve would need either an engine patch in the mod's existing patch layer or a mod-side deployment hook.
3. A mod-side spawn through the battle API was not attempted: it changes combat behaviour beyond the approved payload scope and needs the owner's decision.

## A · Hero name

`bvb.name(id)` now reads the saved hero's `baseId` and asks `ConfigMgr.Get(ConfigData.BaseHero):GetById(base).name`; without a saved hero or a known config it falls back to the id as text. `bvb.snapshot()` exposes the resolved name, so the picker and the Arena button show the real hero name (e.g. baseId `10018` → "Martial Maiden"). Tests use known names from the config (not a round-trip through `bvb.name`).

## B · Selector performance

`Series.lua` `c.pick` opens the selector with one `api.bvb.snapshot()`: candidates sorted once, recommendation and its reason computed in the same pass, the picked hero's index kept in a map. `api.bvb.picked()` no longer sorts. A 300-hero roster snapshot runs well under the 500 ms bound in `bvb.lua` (about 40 ms in a probe), and two snapshots on the same save agree.

## C · Reserve persistence

Covered in `bvb.lua`: save → write → reload keeps `bvbReserve`; the file written by the test is removed afterwards so a rerun in the same folder starts clean. A reserve moved into the formation, removed, or an unknown id falls back to automatic; old saves without `bvbReserve` stay automatic; an empty candidate list recommends nobody.

## 4 · Strategic automatic reserve

`bvb.worth(cand, five, camps)` = hero power × role factor × faction factor:

- role: healer when the five have no healer (`1.20`, reason "penyembuh yang belum ada"); tank when no tank (`1.12`, "tank yang belum ada"); any other when the five have fewer than two damage roles (`1.06`, "penyerang tambahan"); otherwise the plain "kekuatan tertinggi".
- faction: `1.01` when the candidate shares a faction with the five.
- deterministic (star, level, id as tie-break); manual pin always wins when valid.
- the existing Arena button and the game's own selector are unchanged; only the text of the "Rekomendasi" option and the marked hero follow the new recommendation.

## 5 · Rival reserve

`Bots.lua`: after the core five (and their gear) are built as before — same RNG use — one reserve is chosen with `api.reserveScore(record, ctx)`:

- base: `(q >= SSS+ and 1.25 or 1) × (atk×2 + hp/5 + def×2 + 1)`;
- role need: healer missing `+0.45`, tank missing `+0.25`, damage role when fewer than two `+0.30`; guarding plan (3) or a rival that keeps losing its backline (`ml > mw` or `dive > 35`) rewards tank/healer `+0.15`; pushing plan (1, 2) or a rival with more wins rewards damage `+0.35`;
- faction favour `api.rivals.favour(id, heroId) / 100000`.
- personality comes from `api.rivals.nature(id).temper.plan` and record from `api.rivals.life(id)`; only the rival's own legal roster is considered (own factions, SSS+ limit kept); no dice, no player data.
- `Battle.lua` now applies the rival team factor to its reserve as well and adds the rival faction-skill buffs to the reserve, matching the player's side.

Commander and Brain act on units by camp and position, so a reserve that is never deployed (see §3) never appears in their view; nothing reads `battleReinforceHeros`.

## 6 · Power and fairness

- Displayed formation power and the power band `P ≤ opponent ≤ P + 2,000,000` are computed on the five in formation, on both sides; the text of `Bots.lua` `botFormation` was not changed.
- The reserve is outside that band on both sides (the player's reserve can be any owned hero; the rival's reserve comes from its own roster with the same quality rule). Not redefined: a new formula needs the owner's approval.
- Symmetry fixed: the rival's reserve is now scaled and buffed by the same team factors as the player's reserve. Previously the rival's sixth was unscaled.
- Player-exclusive Light + Dark, one legal attribute path for AI heroes, Unreal Heroes: unchanged.

## 7 · Regression and checks

Commands run on this machine (LuaJIT built from source in `/tmp/luajit`, work folder `pi-idle/work-client`):

- `luajit bvb.lua` — 43 ok, 0 FAIL, twice in a row in the same folder (clean, no leftover save).
- `luajit phone_arena.lua` — 188 ok; `series.lua` 40 ok; `rival_life.lua` 46 ok; `series_late.lua` 41 ok; `rivals.lua` 7 ok; `bots.lua` 55 ok; `arena.lua` 43 ok; `tactical.lua` 57 ok; `watch.lua` 44 ok; `awaken_paths.lua` 27 ok; `lineup.lua` 18 ok; `fights.lua`, `battle.lua`, `save.lua` exit 0 with no FAIL.
- `git diff --check HEAD` exit 0; `python3 -m compileall -q tools` exit 0.

SUITE RESULTS: `bash test/run_all.sh` on a frozen copy of this commit — **144 cases, 143 passed, 1 failed**: `bots` ("offer 5 is between 151 and 157, none above the one before", share 1.017 in the suite; 1.031 on a standalone rerun, a different offer each time). The same check fails at the Build 20 baseline `917cd97` (run in a separate worktree of that exact commit, share 1.017): the window is a few permille wide and a seed can land an offer outside it. Pre-existing RNG flake, not from Build 21.4 — the check, `botEdge` and `rivalPower` are untouched this build; only the reserve block after the core five changed. `tough` passed this run.

Known and left open: `tough` and `bots` fail on some start seeds and did before Build 19 (see `docs/handoff/T3-CODE.md`).

## 8 · Build 21.3 proposal: Strategic Reserve and Adaptive AI integration

The 21.3 design (manual pin, automatic recommendation, native list) is implemented. What remains is integrating the reserve with adaptive AI once the reserve actually fights (§3):

- Recommend by the same `worth` plus the rival's last plan against the player (one more tank when the rival keeps diving, one more healer when the player's last rounds killed healers).
- Rival reserve changes between rounds only when the last round was lost and a better legal candidate exists, never inside a locked round.
- Manual pick stays on top; the Arena page shows the reason text already present in the selector.

## Rollback

`git revert` of this commit restores 21.3b. No save shape changed (`bvbReserve` already existed); old saves load unchanged.
