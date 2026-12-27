# Two-client discovery protocol

Use the owner's restricted Drive folder Plague / Original Apps and the existing authorized private workspace. Consult [the input manifest](https://github.com/athenax23x/plague-invader-offline/blob/17aac27172c8a359e959991b5400e0d99b1ac881/reports/INPUTS.md). Verify names, version, completeness and SHA-256 before attributing findings.

| Original | Expected SHA-256 |
| --- | --- |
| Plague Invader 1.0.38 - Original APKs (base + ARM64).zip | 3c0af34b4b89b7375dd5c54565e7440d15db15c1952969cad6e57f442f6a76a0 |
| idle-survivors-last-stand-1-0-22.xapk | 5bb583c2dfa64186a23eaab6ab493186cbeb372660ef82631e0eb29dca8f5ba8 |

The Plague ZIP is an APK pair. Check matching private configuration and asset archives where needed. Keep separate inventories before comparing with merged data. Identify absent splits or remote-only content. Do not substitute a modded build for either original. Treat names shared across versions as leads until IDs and dependencies agree.

## Inventory

- Heroes, alternate forms, models, rigs, animations, skill IDs, icons, unlock paths, awakening and Light/Dark.
- Armor above or beside Rainbow, sets, watches, rolls, toys, signature gear, upgrades and caps. Check materials, item use, grants, inventory visibility, equipment eligibility, save/load and actual combat contributions.
- Mecha, Behemoths, summons, collectibles, bonds, potential, resonance and account bonuses.
- Unused or gated systems, modes, UI packages, event and progression entries. Trace configuration to reachable code. Check Super Vampirism and Super Bloodthirst triggered effects noted in Battle.lua as leads. Distinguish intentional exclusions from unimplemented effects.
- Cross-check the Build 19 roster, item handlers, stat calculations and tests. Deduplicate aliases, skins and variants. A matching icon or string alone never proves playability. Flag incompatible client schemas, missing resources, online-only dependencies and unknowns.

## Report in Indonesian

List actual versions and checksum matches, coverage per category and client, counts of unique candidates, duplicates and unresolved items. For each candidate provide a decision ID, name, client and data ID, evidence location, difference from Build 19, current accessibility, assets and dependencies, verification level, expected impact on power, risks and recommendation. Report unknown impact honestly.

Use separate labels for already active, complete but gated, partial, asset only, incompatible and unknown. Distinguish static inspection, isolated simulation and actual device evidence. End with a short numbered choice list. A clean zero requires full coverage of both inputs with no unresolved gaps. Apply the stopping rule in MASTER-PROMPT.md.
