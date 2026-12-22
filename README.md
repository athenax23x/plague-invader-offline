# Plague Invader: mode offline (proyek pribadi)

Server game ini sudah tutup. Proyek ini server palsu yang jalan di dalam game, supaya bisa dimainkan
sendirian di HP. Untuk dipakai pribadi: biarkan repo ini private dan jangan dibagikan.

Isinya **hanya kode buatan sendiri**. File game (APK, bundle, script, tabel config) tidak disimpan di sini.

## File asli yang harus disimpan sendiri

Tanpa file ini APK tidak bisa dibangun dan simulator tidak bisa jalan:

- `AyuGram.7z` (base APK + `config.arm64_v8a.apk`)
- `plague-invader-survival-wars-1-0-38.7z` (bundle Lua)
- `plague-invader-config.7z` (bundle config)
- `List_Bundle.7z`

## Isi

| Folder | Isi |
|---|---|
| `mod/lua/Offline/` | `Boot` (pintu masuk), `Server` (server palsu), `Save`, lalu per fitur: `Battle`, `Carrier` (mecha), `Gear` (equip, rune, mainan), `Progress` (resonansi, inti energi, elemen, potensi), `Tasks`, `Shop`, `Welfare` (email, sign-in), `Tower`, `Misc` (fitur kecil) |
| `test/` | simulator: menjalankan script asli game dengan LuaJIT, UI dan engine dipalsukan |
| `tools/` | bongkar arsip game, baca tabel config, analisis APK |

## Status

Sudah jalan **di simulator**: game baru, gacha, diamond dan koin unlimited, battle boss stage, tower,
tugas (utama, harian, pencapaian), toko, AFK, email, sign-in, mecha, equip, rune, mainan, naik bintang,
resonansi, inti energi, elemen, potensi, koleksi, ikatan hero, buku hero, tukar gold, ganti nama, kunci hero.

Dikunci dengan pesan "belum tersedia" (daftar `PENDING` di `Server.lua`): event kota, ekspedisi, hero campaign,
cerita hero, polar march, arena, artefak, pet, wish recruit, titan core, roda undian dan mini game.

Dikunci karena butuh pemain lain atau uang asli: guild, chat, teman, lintas server, ranking, top-up.

Sisa error `crawl_all` (16) muncul saat tombol ditekan dengan data palsu simulator; belum dipastikan satu per satu.

Build 3 sudah dicoba di HP: menu utama, gacha dan hero tampil. Dua bug ditemukan: layar hitam setelah battle
stage (jendela battle error karena pemimpin tanpa mecha dianggap ikut bertarung) dan kartu faksi kosong
(`openCampList` harus daftar, bukan teks). Build 4 memperbaiki keduanya, belum dites di HP. Tesnya:
`test/phone_bugs.lua`. Log dibuat oleh `mod/lua/Offline/Diag.lua` dan tombol LOG.

## Menjalankan simulator

```bash
pip install py7zr UnityPy
```
```bash
python3 -I tools/extract.py LUA.7z CONFIG.7z work
```
```bash
python3 -I tools/add_hook.py work mod/lua
```
```bash
cd test && luajit battle.lua
```

Tes lain: `gear`, `progress`, `misc`, `starup`, `tasks`, `shop`, `mail`, `tower`, `hero_screen`, dan `crawl_all` (buka semua menu,
`luajit crawl_all.lua 2000 0`).

## APK

`tools/build_apk.sh WORK_DIR OUT_DIR` menghasilkan dua file **belum ditandatangani**. Yang diubah:

- `assets/gameconfig.json`: versi `kayou`, supaya cek update ke server mati dilewati.
- `classes.dex` + `classes3.dex`: saat game dibuka, `android/offline/ModInstaller.java` menyalin mod ke
  `Android/data/com.anotherworld.android/files/code/luaframework/lua/` dan menulis log ke `Download/PlagueOffline/`.
- `libil2cpp.so` (`tools/patch_loader.py`, 8 instruksi). Aslinya script biasa **selalu** diambil dari bundle dan
  folder override baru didaftarkan saat restart. Setelah patch, folder itu dicek dulu, lalu balik ke bundle.

Yang dibutuhkan di `WORK_DIR`: `apk/` (dua APK asli), `jars/` (smali 2.5.2 + library), `build/m2/`
(`com.google.android:android:4.1.1.4`, `com.jakewharton.android.repackaged:dalvik-dx:9.0.0_r3`), ditambah paket
`zipalign`.

Pasang: tandatangani semua split dengan satu kunci yang sama (MT Manager), hapus game asli, pasang bareng (SAI).
Save ada di `offline_save.lua` di folder data game, jadi ikut hilang kalau game dihapus.

Semua tes simulator sekaligus: `test/run_all.sh WORK_DIR "$PWD/test"`.
