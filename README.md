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

Belum pernah dicoba di HP sama sekali.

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

## Rencana APK

Game: `com.anotherworld.android` 1.0.38 (56), Unity 2021.3.28f1 IL2CPP arm64, script ToLua.

1. `assets/gameconfig.json`: `"version":"kayou"` supaya cek update (servernya mati) dilewati.
2. Script di `Android/data/com.anotherworld.android/files/code/luaframework/lua/` menimpa script bawaan.
3. Tambah class `offline/ModInstaller` (Java ke smali), dipanggil di `com.base.GameApplication.onCreate`
   setelah `ApplicationHolder.onCreate`. Tiap launch menyalin `assets/offline_mod/**` ke folder di atas,
   tanpa menghapus file lain (save ada di `offline_save.lua`).
4. `ModInstaller` juga menyalin log ke `Download/PlagueOffline/` (MediaStore) untuk lapor bug.
5. Semua split (base, abi, density) ditandatangani ulang dengan kunci yang sama (MT Manager),
   game asli di-uninstall dulu, lalu install sekaligus pakai SAI.
