#!/bin/sh
# Builds the two changed APK files and the manifest that joins the asset pack of Idle Survivors to them.
# All three APK files are unsigned: sign them together, one key.
# usage: tools/build_apk.sh WORK_DIR IDLE_PACK.apk OUT_DIR
# WORK_DIR needs apk/*.apk, lua/ and cfg/ (see extract.py), jars/ (smali 2.5.2 and its libraries) and
# build/m2/{android,dalvik-dx}*.jar; IDLE_PACK.apk is install_time_pack.apk of Idle Survivors 1.0.22.
# OUT_DIR/pack/AndroidManifest.xml replaces the one in a copy of IDLE_PACK.apk; on a computer with room for it:
#   python3 -I tools/repack.py IDLE_PACK.apk OUT_DIR/pack install_time_pack.apk
set -eu
here=$(cd "$(dirname "$0")/.." && pwd); work=$(cd "$1" && pwd)
pack=$(cd "$(dirname "$2")" && pwd)/$(basename "$2"); mkdir -p "$3"; out=$(cd "$3" && pwd)
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
base=$work/apk/com.anotherworld.android.apk; arm=$work/apk/config.arm64_v8a.apk
mkdir "$t/base" "$t/arm" "$t/cls"

echo "== client"
python3 -I "$here/tools/asset_pack.py" extract "$pack" "$t/idle"
luajit "$here/tools/merge_client.lua" "$work" "$t/idle" "$t/client"
python3 -I "$here/tools/add_hook.py" "$t/client" "$here/mod/lua"
echo "== dex"
unzip -q "$base" classes.dex -d "$t/orig"
java -Xmx2g -cp "$work/jars/*" org.jf.baksmali.Main d "$t/orig/classes.dex" -o "$t/smali"
python3 -I "$here/tools/hook_app.py" "$t/smali/com/base/GameApplication.smali"
java -Xmx2g -cp "$work/jars/*" org.jf.smali.Main a "$t/smali" -a 21 -o "$t/base/classes.dex"
android=$(ls "$work"/build/m2/android-4*.jar); dx=$(ls "$work"/build/m2/dalvik-dx*.jar)
javac -nowarn --release 8 -classpath "$android" -d "$t/cls" "$here"/android/offline/*.java
java -cp "$dx" com.android.dx.command.Main --dex --min-sdk-version=21 --output="$t/base/classes3.dex" "$t/cls"

echo "== assets"
mkdir -p "$t/base/assets/offline_mod"
python3 -I "$here/tools/asset_pack.py" override "$t/client" "$t/idle" "$pack" "$t/base/assets/offline_mod"
cp -R "$here/mod/lua/." "$t/base/assets/offline_mod/"
python3 -I "$here/tools/asset_pack.py" list "$pack" "$base" "$t/base"
python3 -I "$here/tools/asset_pack.py" manifest "$pack" "$base" "$out/pack"
(cd "$t/base/assets/offline_mod" && find . -type f -name '*.lua' | sed 's|^\./||' | sort > index.txt)
unzip -p "$base" assets/gameconfig.json | sed 's/"version"[[:space:]]*:[[:space:]]*"[^"]*"/"version":"kayou"/' > "$t/base/assets/gameconfig.json"
grep -q '"version":"kayou"' "$t/base/assets/gameconfig.json"

echo "== loader"
mkdir -p "$t/arm/lib/arm64-v8a"; unzip -p "$arm" lib/arm64-v8a/libil2cpp.so > "$t/il2cpp.so"
python3 -I "$here/tools/patch_loader.py" "$t/il2cpp.so" "$t/arm/lib/arm64-v8a/libil2cpp.so"

echo "== pack"
python3 -I "$here/tools/repack.py" "$base" "$t/base" "$t/base.apk"
python3 -I "$here/tools/repack.py" "$arm" "$t/arm" "$t/arm.apk"
zipalign -f -p 4 "$t/base.apk" "$out/com.anotherworld.android.apk"
zipalign -f -p 4 "$t/arm.apk" "$out/config.arm64_v8a.apk"
zipalign -c -p 4 "$out/com.anotherworld.android.apk"; zipalign -c -p 4 "$out/config.arm64_v8a.apk"
ls -l "$out" "$out/pack"
