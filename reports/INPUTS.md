# Cloud setup and private input manifest

[Register](CHECKPOINTS.md) · [Build 7 verification](QA.md)

Use the owner's restricted Google Drive folder **Plague**. Ask the owner for private access or a private mount if unavailable. A GitHub checkout does not include these files. Keep all input and output files outside the repo. Do not commit generated game scripts, APKs, raw logs, keys or user data.

## Simulator

Two archives are at the root of Plague. Their Drive SHA-256 values matched [SHA256SUMS.txt](../SHA256SUMS.txt) at handoff. Set INPUTS to an absolute directory containing those two files. Use Linux with Bash, Python 3, venv, LuaJIT, GNU coreutils and xargs. The following standalone checks require no game files.

```bash
bash test/runner_check.sh
luajit test/save.lua
```

For a full run, start in the repository root on the source branch and use an isolated test directory. The runner clears its own case directories. Never point it at a shared work area. Use a workspace path without spaces.

```bash
set -euo pipefail
: "${INPUTS:?Set INPUTS to the absolute private archive directory}"
sums="$PWD/SHA256SUMS.txt"
export PI_WORK="$(mktemp -d)"
grep -E '\.7z$' "$sums" > "$PI_WORK/archive-checksums.txt"
test "$(wc -l < "$PI_WORK/archive-checksums.txt")" -eq 2
(cd "$INPUTS" && sha256sum -c "$PI_WORK/archive-checksums.txt")
python3 -m venv "$PI_WORK/venv"
source "$PI_WORK/venv/bin/activate"
python3 -m pip install py7zr UnityPy
python3 -I tools/extract.py "$INPUTS/plague-invader-survival-wars-1-0-38.7z" "$INPUTS/plague-invader-config.7z" "$PI_WORK"
python3 -I tools/add_hook.py "$PI_WORK" mod/lua
bash test/run_all.sh "$PI_WORK" "$PWD/test" | tee "$PI_WORK/suite.log"
```

Inspect case readiness, failures and unexpected errors. See [the reference run](SUITE.md). Check crawler diagnostics separately. If the private archives cannot be mounted, record BLOCKED for the full suite and proceed with available checks. These Linux commands are setup guidance. Build 7 was verified locally on Windows.

## Private packages

**Plague / Original Apps** contains the original Plague APK pair in one ZIP and Idle Survivors in a separate XAPK. The Plague ZIP is a backup of two build inputs, not a full XAPK. Extract into a private work area. Never use the loose legacy APKs in the Drive root as original build inputs.

| Artifact | SHA-256 |
| --- | --- |
| Plague Invader 1.0.38 - Original APKs (base + ARM64).zip | `3c0af34b4b89b7375dd5c54565e7440d15db15c1952969cad6e57f442f6a76a0` |
| Original com.anotherworld.android.apk | `fdec255254b0fc83cc27481ed2db59f8461e2f516339e31d37d565256408a785` |
| Original config.arm64_v8a.apk | `18729c52aedf048046e0b6724eb111339a148fca70682ec834938d33685f3623` |
| idle-survivors-last-stand-1-0-22.xapk | `5bb583c2dfa64186a23eaab6ab493186cbeb372660ef82631e0eb29dca8f5ba8` |
| Build 7 unsigned com.anotherworld.android.apk | `3c2f3c5e3262eb6ca5d067a2281cbf34c5d8a36729b55040ad8cde83626578f1` |
| Build 7 config.arm64_v8a.zip | `ee1d56823512f8bc060b53686b8ae14aeb116d14b8459aa7bf64eae784059b3d` |
| Build 7 unsigned config.arm64_v8a.apk after unpacking | `aecb206e72b4aecc688cfe08923919472346df390ea1e332800c0c49495c1619` |

**Plague / build 7** holds the two unsigned outputs and the owner's signing note. The APKs use package com.anotherworld.android and version code 56. The ARM64 split is compressed for transfer. The older Build 6 folder is separate. Use [the build script](../tools/build_apk.sh) and the [earlier toolchain notes](https://github.com/athenax23x/plague-invader-offline/blob/1678bed5011c250d74af8b3e904b673e238a4351/HANDOFF.md) only for an authorized build. The local Build 7 used JDK 17, smali/baksmali 2.5.2, android 4.1.1.4, dalvik-dx 11.0.0_r3 and Android Build Tools 34. Builds 8 and 9 used dalvik-dx 9.0.0_r3. Different packaging or DEX ordering can change hashes. Verify the actual delivered artifact.
