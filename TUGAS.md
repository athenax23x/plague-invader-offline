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

- [x] Periksa error `crawl_all` (`errors.txt`, sekarang 21 item di `835e375`): hasil triase di bawah
- [x] Event tugas yang hilang di `Progress.lua` & `Gear.lua` (`honorCore`/MainTask #8, `institute`/MainTask #28, `recast`/Achievement #170001) + `test/task_events.lua`
- [x] Wish recruit (`178`, `mod/lua/Offline/WishRecruit.lua`) + `test/wish_recruit.lua` (`WishSummonInfo` terjawab di `login_ui`)
- [x] Roda undian biasa & senior (`86, 87`, `mod/lua/Offline/Turnable.lua`) + `test/turnable.lua`
- [x] Invading Titan (`118`, `mod/lua/Offline/Giant.lua`) + `test/giant.lua` (membuka `MainTask #30`, `DailyTask #10008`, `type = 238`)
- [x] GodGun / Super Shot (`124`, `mod/lua/Offline/GodGun.lua`) + `test/godgun.lua`
- [x] Digital Storm (`138`, `mod/lua/Offline/DigitalStorm.lua`) + `test/digital_storm.lua`
- [x] Map Event (`151`, `mod/lua/Offline/MapEvent.lua`) + `test/map_event.lua`
- [x] Audit 12 sisa `PENDING` (`78, 99, 105, 107, 108, 119, 130, 131, 153, 155, 180, 185`): tabel status di bawah
- [x] Smoke test UI langsung (`test/new_modules_ui.lua`) untuk 6 modul baru: semua 5 jendela utama terbuka tanpa error
- [x] Hero Return (`180`, sudah di `Misc.lua`, guard `BaseItem` ditambah) + `test/hero_return.lua`
- [x] Titan Core / `CarrierNuclear` (`185`, `mod/lua/Offline/CarrierNuclear.lua`) + `test/carrier_nuclear.lua` (60 sel board/bag, draw, merge, move, destroy, putBag/putPlate, unlock, `WndCarrierNuclear` terbuka tanpa error)
- [x] Arcade `MiniGame` / Lucky Turn (`153`, `mod/lua/Offline/MiniGame.lua`) + `test/mini_game.lua` (diimplementasikan & lolos tes; sementara tetap di `PENDING` menunggu fix timer `interval` di `test/harness.lua` — lihat Catatan)

## Audit sisa `PENDING` (setelah `90be3b2`)

| ID | Sistem | Bukti di file game & repo | Status |
|---|---|---|---|
| `180` | `HeroReturn` | `Misc.lua:54-69` + `test/hero_return.lua` (skip ID `BaseItem` tidak valid) | **Selesai** |
| `185` | `CarrierNuclear` | `mod/lua/Offline/CarrierNuclear.lua` + `test/carrier_nuclear.lua` | **Selesai** |
| `153` | `MiniGame` | `mod/lua/Offline/MiniGame.lua` + `test/mini_game.lua` (menunggu fix `fgui.add_timer` di `test/harness.lua` sebelum dihapus dari `PENDING`) | **Selesai (tertahan `harness.lua`)** |
| `155` | `OnlineGifts` | `handleronlinegifts.lua.txt` ada, tapi bergantung jadwal event `ActivityData` (`ActivityModel.ActivityType.OnlineGifts`) | Tertahan jadwal live event (tetap `PENDING`) |
| `105` | `Artifact` | UI ada (`ui/artifact/*`), tetapi modul `HandlerArtifact` **tidak ada** di build klien ini | Handler hilang di build (tetap `PENDING`) |
| `107` | `Pet` | `handlerpet.lua.txt` ada, tetapi tabel config `BasePet` **tidak ada** di build klien ini | Config hilang di build (tetap `PENDING`) |
| `108` | `CatchEggShow` | Bergantung pada `107` (`Pet`), tanpa `BasePet` / handler khusus | Bergantung `107` (tetap `PENDING`) |
| `119` | `Tank` (Border Defense) | Config `BaseBorder*` ada, tetapi **tidak ada** handler maupun ProtoID | Handler hilang di build (tetap `PENDING`) |
| `130` | `ShootingRangeTest` | Hanya enum `happytownmodel.lua.txt:23`, tanpa handler/UI/ProtoID | Tidak ada di build (tetap `PENDING`) |
| `131` | `EliminateTheTrial` | Hanya enum `happytownmodel.lua.txt:24`, tanpa handler/UI/ProtoID | Tidak ada di build (tetap `PENDING`) |
| `78` | `Tournament` (Penalty) | Hanya 3 konstanta `ProtoID_Tournament*` di `eventidconst.lua.txt`, tanpa handler/UI | Tidak ada di build (tetap `PENDING`) |
| `99` | `LongDrive` | Tidak ada handler, UI, `BaseSystemType` ref, maupun ProtoID | Tidak ada di build (tetap `PENDING`) |

## Hasil triase `crawl_all` (`835e375`, 21 item)

| # | Window / Lokasi | Penyebab | Status |
|---|---|---|---|
| 1 | `jump:WndCampTower` (`handlerjumpto.lua.txt:345`) | `openCamp` dari `CampTowerModel.GetIsOpenByCamp(0)` bernilai `nil` saat hari tidak cocok | Cek `Tower.lua` / simulator (Claude) |
| 2 | `WndMainUI` `listMenu` (`rolesystemopenmodel.lua.txt:294`) | `systemId` berupa `table` (`Mock`) | Palsu (simulator) |
| 3 | `WndMainUI` `BtnRedPacket` (`activitymodel.lua.txt:491`) | `cfgActivity` nil saat klik tanpa data aktivitas | Palsu (simulator) |
| 4 | `WndBagMain` `Comlist` (`wndbagmain.lua.txt:197`) | `toyEntity` nil karena `item.iTag` dari `Mock("item")` | Palsu (simulator) |
| 5 | `WndCarrierSkinMain` `BtnActiviity` (`carriermodel.lua.txt:633`) | `tonumber(tCostId[i])` nil; semua 7 baris `BaseCarrierSkin` punya `costId`/`costNum` valid | Palsu (simulator) |
| 6 | `WndChampionMain` `btn_Fresh` (`wndchampionmain.lua.txt:953`) | `roleCampaign.nodeId` nil (mode online-only/`LOCKED`) | Mode terkunci / simulator |
| 7–10 | `WndHeroStarUpMain` (`:245, :408, :393, :628`) | `showData`/`baseHeroStar`/`heroEntity:Id()` nil tanpa hero terpilih | Palsu (simulator) |
| 11 | `WndRankListMain` (`rankdata.lua.txt:17`) | `Rank.lua:97` membalas `rankType = nil` saat request tanpa `rankType`; game membandingkan `rankType >= CampTowerOne` | **Bug/guard kurang** di `Rank.lua` (Claude) |
| 12 | `WndRankListMain` `checkMyHero` (`wndranklistmain.lua.txt:321`) | `self.rankInfo` nil akibat [11] | Ikutan [11] (Claude) |
| 13–14 | `WndVipMain` `ComAd` (`:242, :185`) | `info` nil & `aniIndex` berupa `table` (`Mock`) | Palsu (simulator) |
| 15–16 | `WndVipPrivileges` `btnLeft`/`btnRight` (`:155, :165`) | index `BaseVip` nil saat diklik tanpa state VIP lengkap | Palsu (simulator) |
| 17 | `WndHeroMain` `RefreshHeroPontential` (`:398`) | `cfg.quality1` berupa `table` (`Mock`); `BaseGameConfig` Awakening `param2` = `4` (number) | Palsu (simulator) |
| 18 | `WndHeroLineupShowMain` item click (`:106`) | `m_curSelectIdx` berupa `table` (`Mock`) | Palsu (simulator) |
| 19 | `WndCarrierSkinLiftingStage` (`carriermodel.lua.txt:574`) | `nSkinId` berupa `table` (`Mock`) | Palsu (simulator) |
| 20 | `WndResonanceAttrs` (`:39`) | `self.data.attrListData` nil karena dibuka tanpa parameter | Palsu (simulator) |
| 21 | `WndGiftProbability` (`:20, :27`) | `listReward` dikomentari di `DoInit()` game asli & `RewardList` nil dari `crawl.lua` | Bug UI asli game + parameter simulator |

## Aturan bersama

1. `git pull --ff-only` sebelum mulai, push setelah selesai. Jangan force push.
2. Fitur baru = file baru di `mod/lua/Offline/`. Di `Server.lua` cukup tambah nama modul dan hapus nomor fitur itu
   dari `PENDING`. Perubahan lain di file milik agen lain: tulis di bagian Catatan, jangan diubah langsung.
3. Tiap perbaikan bug punya tes di `test/` yang gagal dulu sebelum diperbaiki. Daftarkan tesnya di `test/run_all.sh`.
4. Sebelum push, `test/run_all.sh WORK_DIR "$PWD/test"` harus `fail=0` dan tidak ada `err` baru di luar daftar
   pengecualian di bagian Catatan, dan `tools/build_apk.sh` harus berhasil (library Android-nya versi 4.1.1.4,
   API 17+ seperti `Activity.isDestroyed()` tidak ada).
5. Field yang dibaca game dengan `pairs`, `ipairs` atau `[1]` harus dikirim sebagai daftar, bukan teks.
6. File game (APK, bundle, script, tabel config) tidak boleh masuk repo.
7. APK untuk HP hanya dibangun dari `main` terbaru bila diminta, dengan menyebut nomor commit-nya.

File mentah yang dibutuhkan untuk tes dan build ada di daftar README, bagian "File asli yang harus disimpan sendiri".

## Catatan

- Build 4 (`ab59f7d`): layar hitam setelah battle stage dan kartu faksi kosong diperbaiki, belum dites di HP. Catatan: `HEAD` sudah jauh melewati `ab59f7d` (basis sinkronisasi ini: `835e375`).
- `Shop.lua` (file Antigravity) disentuh Claude: tiap toko sekarang punya `sort`, dan ada `api.allShops()`. Tanpa itu
  tombol Shop membuka halaman yang salah dan toko event crash.
- **Untuk Claude (jangan diubah langsung oleh Antigravity):**
  - `Expedition.lua` belum memanggil `api.event("expedition")` (MainTask #51, DailyTask #10010, kondisi `type = 235`).
  - `Campaign.lua` belum memanggil `api.event("heroic")` (MainTask #42, kondisi `type = 74`).
  - `Rank.lua`: di `ProtoID_GetRankInfo`, guard `p.rankType` bila `nil`/tidak valid agar tidak memicu error [11] (`rankdata.lua.txt:17`).
  - `test/harness.lua`: `fgui.add_timer` mengabaikan `interval` dan menjalankan semua timer di tiap `frames()`. Ini membuat timer tengah malam `HappyTownData:SetHappyTownInfo` (`todayZeroTime + 1`, ~34000s) memanggil ulang `ProtoID_NotifyMiniGameOpen` (`1540`) tanpa henti. Setelah diperbaiki (mis. skip timer dengan `interval > 60` atau pakai jam simulasi), hapus `153` dari `Server.PENDING` — modul `MiniGame.lua` & `test/mini_game.lua` sudah siap.
  - `jump:WndCampTower` (`handlerjumpto.lua.txt:345`, error [1]): cek apakah `CampTowerModel.GetIsOpenByCamp(0)` perlu dukungan `openCamp` saat hari tertentu.
  - `BaseSystem` berstatus `OPEN` di luar `PENDING`/`LOCKED`/checklist: `52` (Gift/Integral Shop), `53` (Activity), `84` (Honor Trophy), `129` (Resonance Core), `132`, `143` (7-Day Login), `183`, `190` (Awakening), `191`, `192`. (`84`, `129`, `190` sudah ditangani `Progress.lua`; sisanya perlu diputuskan apakah masuk `PENDING` atau diimplementasikan.)
- Event `titan` (`type = 238`, MainTask #30, DailyTask #10008) kini dipicu oleh `Giant.lua` (`118`); `community` (`type = 274`, Achievement #9002–9007) bersifat sosial/offline.
- [x] Fix warning `mecha stats: carriermodel.lua.txt:1178` di `Carrier.lua` (fallback `bNot_AddHero=true` saat `HeroData` belum siap) + `test/carrier.lua`
- Kemampuan mecha, mode 2x/3x dan auto dites dengan fight sungguhan di simulator: `test/fights.lua` (semua mode) dan
  `test/mecha.lua`. Fight baru harus lewat `api.startBattle` supaya nomor fight-nya selalu baru; nomor yang sama
  membuat fight berikutnya layar hitam.
- `test/run_all.sh`: `err=1` di `arena`, `fights_expedition` dan `weak_expedition` adalah kelakuan asli game, tidak
  berpengaruh ke pemain (`chatplayerinfo:204`, `wndbattlefighting:1077`). Di `835e375`, `crawl_all` masih mencatat `err=3` dari error [11] (`rankdata.lua.txt:17`) dan [21] (`wndgiftprobability.lua.txt:20`).
