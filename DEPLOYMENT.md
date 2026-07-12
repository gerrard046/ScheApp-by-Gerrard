# 🚀 Panduan Deploy ScheApp — 100% GRATIS (Render + Neon)

Meng-online-kan ScheApp 24 jam dengan alamat `https://...` **tanpa kartu
kredit sama sekali**:

- **Render** (render.com) — menjalankan aplikasi. Gratis, cukup login GitHub.
- **Neon** (neon.tech) — database Postgres. Gratis permanen, cukup login GitHub.

> Kenapa dua layanan? Database gratis bawaan Render kedaluwarsa setelah
> 30 hari, sedangkan Neon gratis selamanya. Kombinasi keduanya =
> hosting gratis yang datanya awet.

Semua file yang dibutuhkan sudah ada di repo: `Dockerfile`,
`render.yaml` (blueprint), dan `.dockerignore`.

---

## Langkah 1 — Buat Database di Neon (±3 menit)

1. Buka **https://neon.tech** → **Sign up** → pilih **Continue with GitHub**
2. Buat project baru, nama bebas (mis. `scheapp`), region **Singapore** kalau ada
3. Setelah jadi, cari **Connection string** (tombol "Connect")
4. Salin string yang formatnya:
   ```
   postgresql://user:password@ep-xxxx.ap-southeast-1.aws.neon.tech/neondb?sslmode=require
   ```
   Simpan — akan dipakai di Langkah 3.

## Langkah 2 — Siapkan APP_KEY

Di laptop (CMD, folder ScheApp-by-Gerrard):
```cmd
php artisan key:generate --show
```
Salin hasilnya (diawali `base64:`). Simpan — dipakai di Langkah 3.

## Langkah 3 — Deploy di Render (±5 menit)

1. Buka **https://render.com** → **Sign up** → **GitHub** (tanpa kartu kredit)
2. Dashboard → tombol **New +** → **Blueprint**
3. Pilih repository **ScheApp-by-Gerrard** → Render otomatis membaca `render.yaml`
4. Render akan meminta 2 nilai:
   - **APP_KEY** → tempel hasil Langkah 2
   - **DB_URL** → tempel connection string Neon dari Langkah 1
5. Klik **Apply / Deploy** → tunggu build (5-10 menit pertama kali)
6. Setelah hijau, buka URL-nya, mis. `https://scheapp.onrender.com`
7. **Daftar akun pertamamu** — akun pertama otomatis jadi **admin**! 👑

## Langkah 4 — Arahkan Aplikasi Android ke Cloud

1. Edit `android/local.properties`:
   ```
   scheapp.baseUrl=https://scheapp.onrender.com
   ```
2. Android Studio → **Sync Project with Gradle Files** → **Run**
3. Aplikasi jalan **tanpa laptop nyala**, dari jaringan mana pun 🎉

---

## Batasan Paket Gratis (wajar untuk tugas kuliah)

| Batasan | Dampak | Siasat |
|---|---|---|
| App "tidur" setelah 15 menit sepi | Akses pertama lambat 30-60 detik | Buka URL-nya 1-2 menit **sebelum demo** biar sudah bangun |
| Jam compute 750 jam/bulan | Cukup untuk 1 app nyala terus | — |
| File upload tidak permanen | Foto bukti/lampiran hilang saat redeploy | Data teks aman di Neon; upload permanen butuh S3/R2 (opsional) |
| Neon free: 0.5 GB | Ribuan jadwal masih jauh dari penuh | — |

## Troubleshooting

| Gejala | Penyebab | Solusi |
|---|---|---|
| Build gagal di Render | — | Buka tab **Logs**, screenshot, kirim ke Claude |
| 419 di production | Proxy tidak dipercaya | Sudah ditangani (`trustProxies` di `bootstrap/app.php`) |
| 500 setelah deploy | Migrasi/DB_URL salah | Cek Logs; pastikan DB_URL persis dari Neon (ada `?sslmode=require`) |
| Notifikasi tidak jalan | Queue tanpa worker | Sudah ditangani (`QUEUE_CONNECTION=sync` di render.yaml) |
| App lambat saat pertama dibuka | Baru bangun dari tidur | Normal di paket gratis |

## Alternatif Lain

| Hosting | Gratis? | Catatan |
|---|---|---|
| **Laravel Cloud** | Berbayar (sandbox terbatas) | Paling mulus kalau suatu saat mau bayar |
| **Railway** | Trial, lalu minta kartu | Auto-detect Laravel |
| **InfinityFree** | Gratis selamanya | Upload manual via FTP, tanpa composer — ribet tapi jalan |
