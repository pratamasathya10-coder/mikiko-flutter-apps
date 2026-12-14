# Hasil Uji Waktu — Statistik, ML Ringan, dan Mesin Pakar

Dokumen ini dibuat otomatis oleh `tool/benchmark_scale.dart`.

## Lingkungan

- Tanggal pengukuran: 2026-12-14 09:44:30 (waktu lokal), selesai 2026-12-14 09:44:31
- Durasi total skrip: 1026 ms
- Sistem operasi: windows ("Windows 11 Home Single Language" 10.0 (Build 26300))
- Prosesor: Intel64 Family 6 Model 154 Stepping 4, GenuineIntel
- Prosesor logis: 8
- Versi Dart: 3.13.5 (stable) (Tue Sep 29 01:00:52 2026 -0700) on "windows_x64"
- Mode eksekusi: `dart run` (JIT, bukan AOT)

## Metode

- Timer: `Stopwatch` Dart, satuan dilaporkan dalam milidetik (presisi mikrodetik).
- Setiap pengukuran: 1 percobaan pemanasan dibuang, lalu 5 pengulangan; angka yang dilaporkan adalah **median**.
- Deret sintetis dibangkitkan sekali per ukuran dan dipakai ulang, sehingga waktu pembuatan data tidak ikut dihitung.
- Aturan sintetis dibangun sebagai JSON oleh program lalu di-parse dengan `parseRules`, sehingga jalur pemuatan aturan sama dengan aturan asli. Waktu parse tidak ikut dihitung.
- Hanya fungsi `SeriesStats.of`, `evaluateForecast`, `detectAnomalies`, dan `InferenceEngine.run` yang diukur.

## (a) Deret sintetis

| Jumlah nilai | SeriesStats.of (ms) | evaluateForecast (ms) | detectAnomalies (ms) |
|---:|---:|---:|---:|
| 1000 | 0.227 | 0.152 | 0.104 |
| 10000 | 1.312 | 0.443 | 0.084 |
| 100000 | 0.492 | 2.628 | 0.886 |
| 1000000 | 6.258 | 47.383 | 25.066 |

## (b) Mesin inferensi

Fakta sensor tetap: `soil_moisture=22.0, moisture_threshold=30.0, temperature=31.0, humidity=58.0, light=720.0`. Sebagian aturan membentuk rantai turunan sepanjang 6 langkah.

| Jumlah aturan | InferenceEngine.run (ms) | Fakta turunan | Aturan aktif | Rantai selesai |
|---:|---:|---:|---:|:---:|
| 11 | 0.238 | 8 | 8 | ya |
| 110 | 0.945 | 61 | 61 | ya |
| 1100 | 2.735 | 587 | 587 | ya |
| 11000 | 12.234 | 5867 | 5867 | ya |

## Catatan

- **Seluruh data di sini sintetis** (dibuat program), bukan data kebun sungguhan. Hasil ini hanya **uji metode dan skalabilitas**, bukan temuan agronomis.
- Angka waktu **bergantung pada komputer** yang dipakai (CPU, RAM, beban sistem, mode JIT). Jangan membandingkan angka antar mesin; bandingkan angka dari mesin yang sama.
- Mode JIT bisa lebih lambat pada putaran awal; karena itu pemanasan dibuang dan median 5 pengulangan dipakai.
- Pengukuran ukuran kecil (1.000–10.000 nilai) sangat bising karena JIT dan pengumpul sampah. Selisih di bawah ±1 ms tidak bisa ditafsirkan, sehingga baris kecil kadang tampak lebih lambat daripada baris besar. Pola yang bermakna adalah pertumbuhan pada ukuran besar.
- Ukuran deret 1.000.000 nilai butuh memori tambahan puluhan MB di dalam fungsi yang diukur, karena beberapa salinan daftar dibuat (data asli + bagian latih + bagian uji + daftar prediksi).
