# Report · Build 19.3 (source candidate)

- **Base:** `0f22094` (Build 19.2, not yet in an APK). `main` was not used.
- **Instructions:** `docs/pvp-expansion` at `6d71626`, all four files.
- **Input:** the same merged client as Build 19, in a private work folder. Nothing from it is in Git.
- **Scope:** reforging, specializations by role and signature equipment, as the roadmap lists them. Nothing of Build 20 or later. No APK, signing or merge: the owner asked for development only.

| Part | Code | Test |
| --- | --- | --- |
| Reforging | `Gear.lua` | `mastery.lua` |
| Specializations | `Mastery.lua`, `Battle.lua`, `Brain.lua` | `mastery.lua` |
| Signature toys | `Mastery.lua`, `EventShop.lua` | `mastery.lua`, `event_shop.lua` |
| Opponents | `Bots.lua` | `mastery.lua`, `rival_power.lua` |

## What the game already has

| Wanted | Found in the game | So |
| --- | --- | --- |
| Reforging | Recasting for watches only. Set armour comes in five forms, one for each role, with a fixed second stat | A piece of set armour can take another of its five forms, with the game's own numbers |
| Specializations | Potentials and talents, which only add | Two for each role, each with a gain and a price |
| Signature equipment | 33 signature toys for the 33 best heroes | Toys for the 13 other heroes that ascend as far, sold the same way |

## Specializations

| Role | First | Second |
| --- | --- | --- |
| Tank | Benteng: damage reduction +10%, damage -10% | Penerobos: damage +10%, damage reduction -10% |
| Shooting | Penembak Jitu: crit rate +12%, damage reduction -8% | Penembak Lincah: dodge +10%, damage -8% |
| Assault | Eksekutor: crit rate +12%, damage reduction -8% | Petarung: damage reduction +12%, damage -8% |
| Support | Tabib: heal +20%, damage reduction -8% | Pendeta Perang: damage +12%, heal -20% |
| Firepower | Penghancur: energy gain +15%, damage reduction -8% | Penyihir Perisai: damage reduction +10%, damage -10% |

- A choice is free and can be changed or taken back at any time. None chosen: everything as in Build 19.
- In a Tactical Arena it also changes how some heroes move. Benteng takes the place of the guard, Penerobos and Petarung fight in front, Pendeta Perang goes for crowds.
- The numbers are a proposal, as the roadmap says. They are in one table in `Mastery.lua`.

## What each does

| Part | The player | The opponents | Save |
| --- | --- | --- | --- |
| Reforging | Free. The set effect, stars and refining stay. The main stat changes with the form | One hero in three, all its pieces in one form | `reforge` of a piece |
| Specializations | As above. The strength shown does not change | None, first or second, equally often | `spec` of a hero |
| Signature toys | In the shop tab "Event Toys". Worn only by their hero | Have none of the 13: their teams use heroes that have a toy of the game | `S.signature` |

Opponents choose with dice of their own. Reforging counts in the strength shown, so the +2M cap covers it. A specialization is not in that number, for either side.

## Native controls

| Control | Item of the game | Place and why |
| --- | --- | --- |
| "Reforge" | Third entry of the page's own menu, `ComTabSelectedMenu` in `WndEquipGrowUp` | Beside refining and stars of the same piece |
| Role sign on a hero's page | `btnProfession` of `WndHeroMain`, already there | It explained the role in a bubble. For an own hero it opens the choice, with that text below the list. Other heroes keep the bubble |
| Both lists | `WndPotentialSkillSelectNew`, the game's list of talents | The same act: pick one of several |
| Signature toys | Tab 403 of the shop, the game's toy page | With the other signature toys |

No new window, picture or permanent button.

## Checks

| Check | Result |
| --- | --- |
| `mastery.lua`, new | 59 of 59 |
| Whole simulator suite | 139 of 141 cases PASS, `bots` and `tough` FAIL |
| Walks over the strict interface | PASS, 8 of 8 |

- **`bots` failed before as well.** It draws opponents from the clock. Over the same 40 seeds it fails in 27 on Build 19.2 and in 22 now, with the same two checks and misses of the same size (strength in the fight 2.52% off where 2% is allowed, an offer up to 3.9% above the one before it).
- **Balance:** 20 full fights for each case, at equal strength. The player won 14 when nobody had a specialization, 12 when only the opponents had, 13 with all heroes on the first and 11 with all on the second. Twenty fights show no large gap; they cannot rule out a small one.
- **`tough` depends on its dice.** With the clock as seed it sometimes loses the fight before the opponent's Behemoth arrives, and then two checks fail. Over the same 120 seeds that check fails in 22 on Build 19.2 and 28 now, the one about the end of the fight in 31 and 35. With the opponents' specializations off it was 23 and 39 of 100. No clear effect of this build; the test was not changed.
- **Android: NOT RUN.** None of 19.1, 19.2 and 19.3 has been on a phone.

## Known limits

- The simulator does not draw. The length of the texts in the list and the third entry of the menu need a look on the phone.
- The role sign as the way in is not obvious, and there is no red dot.
- The game has no pictures for the 13 toys. They use those of common toys, and each has the effect of an existing signature toy.
- Reforging into the crit form shows crit in points, as the game does everywhere.

## Rollback

Take `"Offline/Mastery"` out of the list in `Server.lua` only together with the "Reforge" entry in `Gear.lua`, which uses its list; or revert the commit. Saves stay readable by Build 19.2: it ignores `spec` and `reforge`, and the 13 toys stand apart in `S.signature`, where it leaves them alone. They are back with this build. This was tried with the 19.2 source and such a save.
