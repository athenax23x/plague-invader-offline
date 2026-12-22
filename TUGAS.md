# Pembagian tugas

Dua agen mengerjakan repo ini bergantian: **Claude** dan **Antigravity**. Dibagi per file supaya tidak bentrok.

## Claude: inti dan mode battle

File: `Server.lua`, `Boot.lua`, `Save.lua`, `Diag.lua`, `Battle.lua`, `Tower.lua`, `android/`, `tools/`, `test/harness.lua`, `test/crawl.lua`

- [x] Bug dari log HP (battle, menu, layar hitam)
- [x] Event kota (30)
- [x] Ekspedisi dan tokonya (122, 160)
- [x] Hero campaign dan cerita hero (89, 90)
- [x] Polar march (24)
- [x] Arena lawan bot (26)
- [ ] Bangun APK untuk dites di HP

## Antigravity: koleksi, gacha tambahan, mini game

File: `Gear.lua`, `Progress.lua`, `Carrier.lua`, `Misc.lua`, `Shop.lua`, `Tasks.lua`, `Welfare.lua`, ditambah file baru per fitur

- [ ] Periksa 16 error `crawl_all` (`errors.txt`): bug asli atau cuma data palsu simulator? Tulis hasilnya di bawah
- [ ] Artefak, pet, wish recruit, hero return, titan core (105, 107, 108, 178, 180, 185)
- [ ] Roda undian dan mini game (86, 87, 99, 78, 118, 119, 124, 130, 131, 138, 151, 153, 155)

## Aturan bersama

1. `git pull` sebelum mulai, push setelah selesai. Jangan force push.
2. Fitur baru = file baru di `mod/lua/Offline/`. Di `Server.lua` cukup tambah nama modul dan hapus nomor fitur itu
   dari `PENDING`. Perubahan lain di file milik agen lain: tulis di bagian Catatan, jangan diubah langsung.
3. Tiap perbaikan bug punya tes di `test/` yang gagal dulu sebelum diperbaiki. Daftarkan tesnya di `test/run_all.sh`.
4. Sebelum push, `test/run_all.sh WORK_DIR "$PWD/test"` harus `fail=0 err=0` di semua baris, dan
   `tools/build_apk.sh` harus berhasil (library Android-nya versi 4.1.1.4, API yang lebih baru tidak ada).
5. Field yang dibaca game dengan `pairs`, `ipairs` atau `[1]` harus dikirim sebagai daftar, bukan teks.
6. File game (APK, bundle, script, tabel config) tidak boleh masuk repo.
7. APK untuk HP hanya dibangun dari `main` terbaru. Sebut nomor commit-nya.

File mentah yang dibutuhkan untuk tes dan build ada di daftar README, bagian "File asli yang harus disimpan sendiri".

## Catatan

- Build 4 (`ab59f7d`): layar hitam setelah battle stage dan kartu faksi kosong diperbaiki, belum dites di HP.
- `Shop.lua` (file Antigravity) disentuh Claude: tiap toko sekarang punya `sort`, dan ada `api.allShops()`. Tanpa itu
  tombol Shop membuka halaman yang salah dan toko event crash.
- Kemampuan mecha, mode 2x/3x dan auto dites dengan fight sungguhan di simulator: `test/fights.lua` (semua mode) dan
  `test/mecha.lua`. Fight baru harus lewat `api.startBattle` supaya nomor fight-nya selalu baru; nomor yang sama
  membuat fight berikutnya layar hitam.
- `test/run_all.sh`: `err=1` di `arena`, `fights_expedition` dan `weak_expedition` adalah kelakuan asli game, tidak
  berpengaruh ke pemain (`chatplayerinfo:204`, `wndbattlefighting:1077`).
