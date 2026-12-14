# Model Kapasitas Data dan Batas Layanan

Dokumen ini adalah **model perkiraan**, bukan hasil pengukuran alat dan bukan
hasil uji lapangan. Semua angka diperoleh dari aritmetika atas asumsi di bawah.
Angka batas dan biaya layanan Firebase **sengaja tidak diisi** karena harus
diambil dari dokumentasi resmi (lihat bagian 5).

---

## 1. Asumsi

| No | Asumsi | Nilai yang dipakai | Sumber / catatan |
|---:|---|---|---|
| 1 | Satu "node" = satu perangkat pengirim | 1 node | asumsi |
| 2 | Interval kirim data | 6 detik, 60 detik, 600 detik | **asumsi skenario**; bukan setelan firmware |
| 3 | Satu hari | 86.400 detik | definisi |
| 4 | Satu bulan | 30 hari | **asumsi** (bulan kalender 28–31 hari) |
| 5 | Jumlah field sensor per kiriman node | 5 field | `lib/models/models.dart`: `SensorType` = soilMoisture, temperature, humidity, pressure, rain |
| 6 | Field pengukuran tanah per dokumen | 7 nilai | `lib/models/soil_measurement.dart`: n, p, k, moisture, temperature, ec, ph |
| 7 | Field metadata per dokumen | id, farm_id, plot/device id, timestamp, dll. | dihitung dari `toJson()` / asumsi nama field |
| 8 | Satu kiriman = satu dokumen | ya | asumsi model penyimpanan |
| 9 | Tidak ada retry / kiriman ganda / pembacaan ulang | ya | asumsi (di sistem nyata bisa terjadi) |

**Penting:** `lib/models/models.dart` **tidak** mendefinisikan kelas payload
kiriman node (tidak ada `toJson` untuk kiriman sensor). Yang ada hanya jenis
sensor (`SensorType`, 5 buah) dan struktur deret waktu (`TimePoint`,
`SensorMetric`). Jadi ukuran kiriman node di bawah adalah **perkiraan dari
daftar field**, bukan format resmi perangkat. Format kiriman yang sebenarnya
perlu dicek di firmware/kontrak backend (di luar lingkup tahap ini).

---

## 2. Rumus

### 2.1 Jumlah tulis per hari (satu dokumen per kiriman)

```
tulis_per_hari = jumlah_node × (86.400 / interval_detik)
```

Contoh: 1 node, interval 6 detik → `1 × (86.400 / 6) = 14.400` tulis/hari.

### 2.2 Per bulan

```
tulis_per_bulan = tulis_per_hari × 30
```

### 2.3 Variasi bila satu kiriman memuat beberapa field

Ada dua kemungkinan model penyimpanan, dan hasilnya berbeda:

- **Semua field dalam satu dokumen** (mis. 5 field sensor dalam 1 dokumen):
  ```
  tulis_per_hari = jumlah_node × (86.400 / interval_detik)        ← tetap
  ukuran_per_hari = tulis_per_hari × ukuran_dokumen
  ```
  Jumlah tulis **tidak** bertambah; yang bertambah hanya ukuran dokumen.

- **Setiap field disimpan sebagai dokumen terpisah** (mis. satu dokumen per
  sensor):
  ```
  tulis_per_hari = jumlah_node × (86.400 / interval_detik) × field_per_kiriman
  ```
  Contoh 5 field: 1 node @ 6 detik → `14.400 × 5 = 72.000` tulis/hari.

Satuan penagihan mana yang berlaku (per dokumen atau per field) **tidak
diasumsikan di sini**; lihat bagian 5.

---

## 3. Tabel skenario tulis (dokumen per hari)

Dasar: `86.400 / 6 = 14.400`, `86.400 / 60 = 1.440`,
`86.400 / 600 = 144` tulis per node per hari.

| Jumlah node | Interval 6 detik | Interval 60 detik | Interval 600 detik |
|---:|---:|---:|---:|
| 1 | 14.400 | 1.440 | 144 |
| 10 | 144.000 | 14.400 | 1.440 |
| 100 | 1.440.000 | 144.000 | 14.400 |
| 1.000 | 14.400.000 | 1.440.000 | 144.000 |

Pemeriksaan aritmetika:

- `1.000 × 14.400 = 14.400.000` ✔
- `100 × 14.400 = 1.440.000` ✔
- `10 × 1.440 = 14.400` ✔
- `1.000 × 144 = 144.000` ✔
- `600 detik = 10 menit` → 6 kiriman/jam × 24 jam = 144 tulis/hari ✔
- `60 detik = 1 menit` → 60 × 24 = 1.440 tulis/hari ✔
- `6 detik` → 600 kiriman/jam × 24 jam = 14.400 tulis/hari ✔

Perkiraan bulanan (× 30 hari) untuk sel terbesar:
`14.400.000 × 30 = 432.000.000` tulis/bulan (1.000 node, interval 6 detik).

---

## 4. Perkiraan ukuran data per pembacaan

Perkiraan dihitung sebagai **teks JSON** (ukuran byte ≈ jumlah karakter).
Ini **bukan** ukuran penyimpanan Firestore yang sebenarnya; format internal
Firestore menambah overhead yang tidak dirinci di sini.

Asumsi ukuran nilai:

- Angka desimal: 5 karakter, mis. `45.20`
- Angka bulat: 1–4 karakter
- UUID: 36 karakter
- Timestamp ISO-8601: 24 karakter (`2026-12-14T09:45:00.000Z`)
- Setiap field menambah 2 karakter tanda kutip pada nama field + 1 titik dua
  dan 1 koma.

### 4.1 Kiriman node sensor (5 field) — perkiraan

| Bagian | Perkiraan karakter |
|---|---:|
| nama field (`"device_id"`, `"timestamp"`, `"soil_moisture"`, `"temperature"`, `"humidity"`, `"pressure"`, `"rain"`) | 76 |
| nilai (`esp32-node-001`, timestamp, 5 angka) | 64 |
| titik dua + koma antar-field | 13 |
| kurung kurawal `{ }` | 2 |
| **Total** | **≈ 155 byte** |

Jadi **≈ 0,15 KB** per kiriman (asumsi di atas).

Bila kelima sensor dikirim sebagai 5 dokumen terpisah, tiap dokumen lebih
kecil (≈ 40–50 byte) tetapi jumlah tulisnya 5× lebih banyak (lihat 2.3).

### 4.2 Dokumen `SoilMeasurement` (7 nilai) — perkiraan dari `toJson()`

Field diambil dari `toJson()` di `lib/models/soil_measurement.dart`.
Perkiraan panjang `notes`: ±117 karakter (teks bawaan `fromHardware`).

| Kelompok field | Perkiraan karakter |
|---|---:|
| `measurement_id` (36) + `farm_id` (20) + `plot_id` (12) + `point_id` (11) | 79 |
| `timestamp` + `received_at` (2 × 24) | 48 |
| 7 nilai ukur: moisture, temperature, ph, ec, n, p, k | 26 |
| nama field 7 nilai + `protocol_version`, `mode`, `quality`, `source`, `device_id`, `plot_name` | ±150 |
| `notes` | 117 |
| peta `raw` (7 kunci + 7 angka bulat, termasuk kurung kurawal) | 77 |
| titik dua, koma, tanda kutip, kurung kurawal dokumen | ±165 |
| **Total** | **≈ 660 byte** |

Jadi **≈ 0,66 KB** per dokumen pengukuran tanah (asumsi di atas).

Catatan: dokumen pengukuran tanah berasal dari alat portabel (bukan kiriman
berkala), jadi jumlahnya tidak mengikuti tabel interval di bagian 3. Tabel itu
berlaku untuk kiriman sensor node.

### 4.3 Konsekuensi ukuran

Contoh: 1 node @ 6 detik dengan dokumen ±155 byte →
`14.400 × 155 = 2.232.000 byte/hari ≈ 2,2 MB/hari ≈ 67 MB/bulan`.
Angka ini hanya ilustrasi aritmetika; ukuran sebenarnya harus diukur dari
payload nyata (belum tersedia), dan overhead penyimpanan Firestore belum
termasuk.

---

## 5. Batas dan biaya layanan Firebase

> **Jangan diisi dari ingatan.** Semua sel di bawah harus diisi dengan angka
> dari dokumentasi resmi Firebase, lalu tulis sumber + tanggal aksesnya.

| Item | Nilai | Keterangan |
|---|---|---|
| Kuota tulis dokumen gratis per hari | [ISI DARI DOKUMENTASI RESMI FIREBASE] | |
| Kuota baca dokumen gratis per hari | [ISI DARI DOKUMENTASI RESMI FIREBASE] | |
| Kuota hapus dokumen gratis per hari | [ISI DARI DOKUMENTASI RESMI FIREBASE] | |
| Kuota penyimpanan gratis | [ISI DARI DOKUMENTASI RESMI FIREBASE] | |
| Batas ukuran satu dokumen | [ISI DARI DOKUMENTASI RESMI FIREBASE] | |
| Batas jumlah field per dokumen | [ISI DARI DOKUMENTASI RESMI FIREBASE] | |
| Harga per 100.000 tulis dokumen | [ISI DARI DOKUMENTASI RESMI FIREBASE] | |
| Harga per 100.000 baca dokumen | [ISI DARI DOKUMENTASI RESMI FIREBASE] | |
| Harga penyimpanan per GB/bulan | [ISI DARI DOKUMENTASI RESMI FIREBASE] | |
| Harga transfer data keluar | [ISI DARI DOKUMENTASI RESMI FIREBASE] | |
| Satuan penagihan: per dokumen atau per field | [ISI DARI DOKUMENTASI RESMI FIREBASE] | menentukan rumus mana di bagian 2.3 yang dipakai |

### Halaman dokumentasi resmi yang harus dicek pengguna

1. **Cloud Firestore — Usage and limits** (kuota gratis harian, batas ukuran
   dokumen, batas jumlah field, batas indeks).
2. **Cloud Firestore — Pricing** (harga tulis, baca, hapus, penyimpanan,
   transfer keluar).
3. **Firebase — Pricing plans** / **Firebase Pricing** (ringkasan paket
   gratis vs berbayar dan definisi "operasi").
4. **Cloud Firestore — dokumentasi tentang tulis/transaksi** (memastikan
   apakah satu kiriman dihitung satu tulis atau lebih).

Isi tabel di atas **setelah** membuka halaman-halaman tersebut, dan catat
tanggal akses karena kuota/harga bisa berubah.

---

## 6. Batasan dokumen ini

- Semua angka tulis adalah **aritmetika dari asumsi**, bukan hasil pengukuran
  perangkat. Firmware belum tersedia, jadi interval dan isi payload belum
  terverifikasi.
- Data di aplikasi mode demo adalah **simulasi**; dokumen ini tidak
  menyimpulkan apa pun tentang kondisi kebun nyata.
- Belum memperhitungkan retry, duplikasi, pembacaan ulang, cache, atau
  aktifnya banyak pengguna (listener real-time) yang dapat menambah operasi.
- Tidak ada angka batas atau harga Firebase yang diisi dari ingatan.
- Tabel di atas menghitung jumlah penulisan. Jalur penghubung ESP32 yang ada saat ini menulis dengan PATCH ke satu node, sehingga nilai lama ditimpa dan penyimpanan tidak bertambah. Perkiraan ukuran per bulan hanya berlaku bila nanti riwayat disimpan sebagai data baru.
- Jumlah field per kiriman (5) adalah asumsi dari jenis sensor di aplikasi. Skrip penghubung yang ada mengirim 4 field (temperature, soilMoisture, device_id, nomor). Format resmi perangkat belum dikonfirmasi.
- Cara penagihan berbeda antara Cloud Firestore dan Realtime Database, dan basis data yang menjadi acuan untuk kedua modul belum dikonfirmasi pembimbing. Kolom batas dan biaya dibiarkan kosong sampai itu jelas.