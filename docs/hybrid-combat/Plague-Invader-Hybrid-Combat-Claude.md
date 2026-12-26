# Plague Invader Offline • Master prompt untuk Claude Code

Kerjakan Hybrid Tactical Combat di repo privat `athenax23x/plague-invader-offline` untuk permainan Android offline pribadi. Baca dokumen ini sebagai arahan kerja. Balas pemilik dalam bahasa Indonesia. Tulis laporan repo dalam bahasa Inggris sesuai konvensi proyek.

## Pengalaman yang dituju

Gue ingin menikmati interaksi antarhero, bahkan saat tim gue kalah. Saat healer diserang, gue ingin tahu siapa penyerangnya, memperlambat waktu, mengarahkan satu hero untuk membantu, lalu menonton respons lawan. Gue juga ingin bisa menikmati satu pertarungan penuh tanpa menyentuh layar.

Prioritas pertama adalah tempo dan keterbacaan PvP. Pertahankan Full Auto. Pemain bisa mengambil alih satu hero, memberi perintah tim, lalu kembali ke Auto dalam battle yang sama. Jangan mengubah statistik hero, bonus fraksi, aturan role, watch, awakening, mecha, Behemoth atau kekuatan bot demi membuat battle terasa lebih lama.

## Enam keputusan pemilik

| Pilihan | Aturan yang harus dipenuhi |
|---|---|
| A3 • Movement | Pemain boleh menunjuk posisi. Hero bergerak mengikuti kecepatan, jangkauan, collision, batas arena, animasi yang mengunci aksi dan crowd control. Dilarang teleport. |
| B2 • Biaya | Instruksi individual gratis. Perintah tim memakai Command Points (CP). Semua aksi tunduk pada syarat skill asli. |
| C3 • Waktu | Full pause dan slow motion 0,1× tersedia tanpa kuota. Pemain bisa memilih perilaku saat membuka kontrol dan mematikan perlambatan otomatis. |
| D3 • Equipment | Gear dan watch terkunci selama ronde. Dalam seri BO3 atau BO5, perubahan hanya di sela ronde. Jangan memberi kesempatan edit di tengah pertarungan tunggal. |
| E3 • AI | AI punya akses aksi, biaya, cooldown dan informasi publik yang sama. Difficulty serta personality mengatur keputusan, adaptasi, kesalahan dan waktu reaksi. |
| F3 • Kamera | Sediakan zoom, geser kamera manual, tracking hero, cinematic ultimate dan dynamic slow motion. Masing-masing opsional. Sediakan reset ke kamera asli. |

## Mulai dari source yang benar

1. Baca instruksi proyek, status Git, handoff dan checkpoint terbaru. Jaga perubahan lokal yang sudah ada. Periksa apakah ada source gabungan yang lebih baru sebelum membuat branch kerja.
2. Acuan saat brief dibuat ialah [Build 17](https://github.com/athenax23x/plague-invader-offline/tree/be48682) di `fix/behemoth-collectible`, SHA `be4868297b5d95445b45ff8a3749c6c6e1731481`. Saat diperiksa, main masih Build 6. [Handoff](https://github.com/athenax23x/plague-invader-offline/blob/17aac27/HANDOFF.md) memuat laporan terpisah dari source. Verifikasi ulang SHA, catat selisih dan hindari kehilangan fitur Build 17.
3. [Laporan Build 17](https://github.com/athenax23x/plague-invader-offline/blob/17aac27/reports/BATTLE-FIXES-be48682.md) mencatat 124/126 kasus simulator lolos. Periksa ulang kegagalan bots dan tough pada baseline. Bedakan temuan lama, regresi baru, dan pengujian yang belum bisa dijalankan.
4. Periksa hanya sumber dan input proyek yang diperlukan. Server offline dan simulator tidak membuktikan bahwa input sentuh, kamera Unity atau navigasi bekerja di Android. Jika bundle klien tidak tersedia, lanjutkan bagian yang dapat diverifikasi dan tulis kebutuhan spesifik yang masih menghalangi bagian lain.

## Tahap 1 • Buat battle nyaman ditonton

Mulai dengan Arena biasa. Kerjakan audit dan prototipe lokal yang bisa dimatikan. Gunakan angka awal berikut untuk playtest. Angka ini masih bisa dituning.

- Coba **0,75× sebagai default PvP baru**. Pertahankan arti 1× original. Sediakan 0,25×, 0,5×, 0,75×, 1×, 1,5× dan 2×. Battle 48 detik pada 1× seharusnya sekitar 64 detik pada 0,75× tanpa pause atau efek lain. Pertahankan mekanisme Skip 4× yang sudah ada untuk pertarungan yang dipercepat.
- Simpan preferensi dasar per pemain. Pisahkan waktu simulasi dari waktu nyata untuk UI. Full pause membekukan kedua tim, AI, CP, energy, cooldown, buff, projectile dan batas waktu battle. UI tetap bisa menerima input. Jangan mengejar waktu yang berlalu selama pause saat resume.
- Saat memilih hero, pakai pengaturan C3. Tutup panel untuk kembali ke speed dasar. Efek cinematic tidak boleh membatalkan pause. Jangan mengalikan beberapa slow motion. Saat Skip dikonfirmasi, lepas kontrol sementara, batalkan antrean perintah manual yang belum dijalankan, dan ikuti alur Skip asli. Pulihkan kontrol saat battle berikutnya. Uji pindah ronde, keluar, aplikasi masuk background dan kembali dari background.
- Telusuri [Boot.lua](https://github.com/athenax23x/plague-invader-offline/blob/be48682/mod/lua/Offline/Boot.lua#L329-L382), khususnya SetSpeedScale, SetTimeScale, SetAuto, BattleDeltaTime dan skipUnsure. Cocokkan dengan kode engine dan [test/skip.lua](https://github.com/athenax23x/plague-invader-offline/blob/be48682/test/skip.lua). Jalur 4× belum membuktikan faktor pecahan atau pause aman.
- [Audit sebelumnya](https://github.com/athenax23x/plague-invader-offline/blob/17aac27/reports/PVP-AUDIT-8ca4c74.md) menemukan pemenang berbeda pada 12 dari 24 percobaan saat FPS berubah. Ulangi di baseline sekarang. Rekam tim, equipment, seed, input per tick, urutan cast, kematian, HP akhir dan pemenang. Bandingkan 30 dan 60 FPS, lalu variasikan speed satu per satu. Bila hasil berubah, cari tick pertama yang menyimpang. Uji langkah simulasi tetap dengan akumulator waktu pada mode eksperimen jika diperlukan. Ukur juga dampaknya terhadap 1× asli.
- Tampilkan siapa menargetkan siapa hanya saat hero dipilih. Gunakan ikon berbeda untuk serangan, heal dan proteksi. Tampilkan HP, energy, status CC dan efek watch yang benar-benar aktif jika event tersedia. Bedakan target saat ini dari serangan yang sudah mengenai sasaran. Sembunyikan informasi yang tidak bisa diukur.

**Kriteria lulus tahap 1** — Dalam uji tanpa perintah, perubahan kecepatan tampilan tidak mengubah hasil atau urutan kejadian penting untuk input dan seed yang sama. Full pause tidak memajukan simulasi. Setelah Skip, mode lain dan ronde berikutnya berjalan normal. Jika belum konsisten, pertahankan opsi eksperimen terpisah dan laporkan hasil aktual. Jangan mengaktifkannya sebagai default stabil.

## Tahap 2 • Kendali individual dan kamera

- Tap portrait atau hero untuk memilih. Tap target untuk memberi perintah. Sediakan tombol Pindah lalu tap lokasi sebagai alternatif drag. Drag dari hero yang sudah dipilih memberi perintah gerak. Drag dari area kosong menggeser kamera. Pinch untuk zoom membatalkan calon perintah gerak. Beri tombol batal dan kembali ke Auto.
- Saat pause, tampilkan pratinjau order. Validasi ulang saat dijalankan. Satu hero menyimpan satu order manual terbaru. Jika target mati, unit terkena stun atau lokasi tidak valid, tampilkan alasan singkat. Jangan membelanjakan CP untuk aksi yang ditolak. Selesai menjalankan order satu kali, hero kembali ke perilaku otomatis kecuali pemain mengunci stance atau menahan ultimate.
- Uji terlebih dahulu satu hero, satu perintah serang, dan satu perpindahan legal. Telusuri pathfinding, pemilihan target, forced auto dan penguncian cast. Jika movement asli belum bisa dikendalikan, dokumentasikan batasnya. Jangan menggeser sprite sebagai pengganti pergerakan fisik.
- Tambahkan Hold/Release Ultimate dan pemanggilan Behemoth hanya jika benar-benar siap. Kemudian uji prioritas target, stance Guardian, aturan kondisional dan sinkronisasi ultimate. Skill tetap dapat gagal atau diinterupsi sesuai engine.
- Buat tracking berhenti ketika pemain menggeser kamera atau target mati. Cinematic tidak boleh mengambil alih saat pemain sedang membidik. Slow motion otomatis memiliki jeda antarpemicu dan bisa dinonaktifkan terpisah. Uji tap setelah zoom, batas kamera, layar kecil dan area tombol Android.

## Tahap 3 • Command tim, AI dan seri

Mulai dari satu perintah tim, Focus Fire. Usulan tuning awal ialah 3 CP saat mulai, maksimum 5, regenerasi 1 setiap 20 detik simulasi. Focus Fire seharga 1 CP memberi prioritas target bersama selama 4 detik simulasi. Perintah individual tetap gratis dan mengalahkan prioritas tim pada hero itu. Uji apakah lima perintah gratis saat pause membuat Focus Fire jarang dipakai. Nilai manfaatnya dari koordinasi yang bertahan saat AI memilih ulang target. Jangan mengenakan CP pada instruksi individual.

Gunakan validator perintah yang sama untuk kedua pihak. AI hanya bereaksi terhadap informasi yang terlihat dan riwayat pertandingan yang sudah selesai. Hitung waktu reaksi dalam waktu simulasi. AI tidak membaca order yang masih berupa pratinjau. Berikan perbedaan nyata antara AI agresif, protektif dan sabar. Setelah itu uji Protect dan Coordinated Strike dengan skill legal.

Untuk D3, pisahkan seri yang mengizinkan edit di sela ronde dari mode tiga tim yang saat ini menyiapkan beberapa ronde sekaligus. Verifikasi kapan roster dibentuk di Arena3.lua dan Battle.lua. Kunci snapshot gear tiap ronde, validasi kepemilikan dan cegah duplikasi item. Kedua pihak mengunci perubahan sebelum melihat pilihan terbaru lawan. Uji resume setelah aplikasi ditutup dan pastikan hadiah hanya diberikan sekali.

## Skenario demonstrasi di HP

1. Jalankan Arena di 0,75×. Biarkan kedua pihak Auto. Tap healer saat ia diserang dan identifikasi penyerang lewat indikator.
2. Aktifkan full pause. Arahkan tank ke lokasi legal di dekat healer. Pastikan CP tetap sama. Lepas pause dan perhatikan gerak tank. Tank tidak otomatis memperoleh kemampuan taunt atau shield.
3. Pilih hero lain pada 0,1×, tahan ultimate sampai shield lawan habis lalu lepaskan jika legal. Gunakan Focus Fire dan cek CP berkurang sekali.
4. Matikan tracking, kembalikan kamera dan aktifkan Full Auto. Coba Skip. Mulai battle kedua dan pastikan speed dasar kembali serta order lama hilang.
5. Ulangi tanpa intervensi. Pastikan tampilan tetap nyaman ditonton dan tidak ada panel yang wajib dibuka.

## Urutan pekerjaan dan pelaporan

Fokuskan perubahan pertama pada tahap 1. Jangan mencampur refactor AI, aturan seri dan kamera ke patch kecepatan. Setelah fondasi terbukti, lanjutkan per tahap dengan pengujian terpisah. Perluas ke Pinnacle, 3v3, Championship dan Polar March setelah alur Arena stabil. Jaga PvE, data simpan, gear, reward dan hasil pertandingan lama.

Untuk tiap tahap, laporkan SHA dasar, file yang berubah, hasil sebelum dan sesudah, fitur yang sudah berfungsi, kendala beserta bukti, serta langkah uji HP singkat. Bedakan pemeriksaan source, simulator dan perangkat fisik. Jangan klaim keberhasilan Android dari hasil simulator. Jangan merge, push, menerbitkan atau membagikan APK tanpa arahan pemilik.

Simpan roadmap berikut untuk pekerjaan lanjutan. Prioritas terdekat adalah AI Personality, Nemesis dan Fearless Draft, kemudian World League, King of the Hill dan Guild War. Shadow Arena dikeluarkan dari prioritas. Gunakan hasil observasi battle sebagai fondasi laporan pertandingan dan adaptasi rival.
