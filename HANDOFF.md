# Handoff for a new workspace

Written on 23 December 2026 (GMT+7). Read [AGENTS.md](AGENTS.md) first. The open pull requests are the live record; if they say something newer, trust them and delete this file.

## Where things stand

- `main` is `f005ea9`. The Owner plays Build 5, made from it.
- Nine pull requests are open, each on its own branch, none merged. Antigravity passed 9 to 16 in the simulator on 23 December. Nothing has been checked on a phone.
- `claude/build-6-candidate` holds all nine merged (code `19dcce5`). Simulator: 67 cases, 0 failed. Antigravity's combined run had one failure by chance in `test/resonance.lua`, also present on `main`; PR 17 fixes it. An unsigned APK pair was built from the first eight without errors. Not run on a phone.
- The Owner chose QA first. Open: repeat the combined run, then ask the Owner about merging and building. **Do not merge or hand out a build without the Owner's word.**

| PR | ID | Branch | What the phone has to show |
| --- | --- | --- | --- |
| [9](https://github.com/athenax23x/plague-invader-offline/pull/9) | PI-18, critical | `claude/campaign-not-held` | After one visit to a feature quest the bar goes on with the campaign |
| [10](https://github.com/athenax23x/plague-invader-offline/pull/10) | PI-14 | `claude/game-machine` | The Game Machine is not empty; its three games can be played |
| [11](https://github.com/athenax23x/plague-invader-offline/pull/11) | PI-19 | `claude/second-watch` | Two watches stay on after a restart |
| [12](https://github.com/athenax23x/plague-invader-offline/pull/12) | PI-12 | `claude/honor-core-activate` | The Honor Core can be activated |
| [13](https://github.com/athenax23x/plague-invader-offline/pull/13) | PI-13 | `claude/unreleased-heroes` | No red hero turns yellow; an owned one becomes the red original |
| [14](https://github.com/athenax23x/plague-invader-offline/pull/14) | PI-16 | `claude/starred-hero-items` | Starred hero items give their stars |
| [15](https://github.com/athenax23x/plague-invader-offline/pull/15) | PI-15 | `claude/phone-log` | The log still has entries late in a session |
| [16](https://github.com/athenax23x/plague-invader-offline/pull/16) | PI-17, feature | `claude/hero-trash` | Place and look of the "Buang Hero" button and the tier row |
| [17](https://github.com/athenax23x/plague-invader-offline/pull/17) | PI-20, test only | `claude/resonance-test-two-pieces` | Nothing |

Merging them one after another conflicts in the case list of `test/run_all.sh`. Keep every case, as the candidate branch does.

## Not in Git, needed again

Keep these outside the checkout.

1. `plague-invader-survival-wars-1-0-38.7z` and `plague-invader-config.7z` for the simulator. Hashes are in `SHA256SUMS.txt`, the setup is in [README.md](README.md#private-inputs).
2. For a build, the two original splits from the XAPK of version 1.0.38, in `WORK_DIR/apk/`. They are not the APKs listed in `SHA256SUMS.txt`:
   - `com.anotherworld.android.apk` 27,420,425 bytes, SHA-256 `fdec255254b0fc83cc27481ed2db59f8461e2f516339e31d37d565256408a785`
   - `config.arm64_v8a.apk` 117,359,380 bytes, SHA-256 `18729c52aedf048046e0b6724eb111339a148fca70682ec834938d33685f3623`
3. From Maven Central. `WORK_DIR/jars/`: smali, baksmali, dexlib2 and util 2.5.2, antlr-runtime 3.5.2, ST4 4.0.8, guava 27.1-android, failureaccess 1.0.1, jcommander 1.64, jsr305 1.3.9. `WORK_DIR/build/m2/`: android 4.1.1.4, dalvik-dx 9.0.0_r3. Also a JDK and zipalign.

`mod/lua/GuildBattle/` is made by `tools/add_hook.py`; run it before the suite. Never run two suites with the same `PI_WORK` at the same time.

## Phone installation

The Owner has a phone only (POCO X5 5G, Android 16, no root). Replace `com.anotherworld.android.apk`, sign every split with the same key in MT Manager, and install them together over the old build with SAI. Never uninstall: that deletes the save.

## Known and left alone

- From the log of 23 December: `ComMoneyMain:55` (a closed window still listens to money changes) and `WndHeroMain:1128` (no unlock animation for Potential when a hero has 13 stars and the Star tab is gone). Both come from the game's own scripts and lose no data.
- The same log shows the client's vehicle power far above the server's (2123697 against 12630). Not investigated.
- PI-04A, PI-04B and PI-04C still need a reproduction. `claude/crawl-findings` is unfinished work, not a candidate.
