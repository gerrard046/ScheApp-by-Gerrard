# Laporan Pengujian Keamanan (SAST & DAST) — ScheApp

| | |
|---|---|
| **Aplikasi** | ScheApp (manajemen jadwal berbasis Laravel 12) |
| **Repository** | `gerrard046/scheapp-by-gerrard` |
| **Branch diuji** | `claude/loving-keller-tkzdf` |
| **Tanggal pengujian** | 12 Juli 2026 |
| **Lingkup** | Source code aplikasi (`app/`, `routes/`, `resources/views/`) & instance runtime lokal (`http://127.0.0.1:8000`) |
| **Izin** | Pengujian dilakukan oleh developer aplikasi sendiri dengan sepengetahuan dosen pembimbing, untuk keperluan tugas ujian akhir. |
| **Metodologi** | OWASP Top 10 (2021), CWE mapping |

---

## 1. Ringkasan Eksekutif

Pengujian keamanan dilakukan dalam dua tahap yang saling melengkapi:

- **SAST (Static Application Security Testing)** — menganalisis source code tanpa menjalankan aplikasi, memakai **PHPStan + Larastan** (type-safety & analisis Laravel-aware) dan **Semgrep** (pattern-matching kerentanan, ruleset custom offline).
- **DAST (Dynamic Application Security Testing)** — menyerang aplikasi yang sedang berjalan lewat HTTP, memakai harness bash kustom (`security/dast/pentest.sh`) yang mensimulasikan 10 skenario serangan nyata.

**Hasil akhir setelah remediasi:**

| Tahap | Temuan awal | Temuan akhir |
|---|---|---|
| SAST — Semgrep (security rules) | 1 (unrestricted file upload) | 0 real finding (1 residual INFO, sudah tervalidasi manual) |
| SAST — composer audit (dependency) | 21 advisory (3 HIGH, 13 MED, 4 LOW) | Tercatat, rekomendasi upgrade (lihat §4) |
| DAST | 1 HIGH, 1 MEDIUM | **0 HIGH, 0 MEDIUM, 17 PASS** |

Dua kerentanan nyata ditemukan dan **langsung diperbaiki** selama pengujian ini:
1. Tidak ada rate limiting pada endpoint login/register (brute force) — **HIGH**
2. Upload `proof_image` tanpa validasi mime/ukuran (unrestricted file upload) — **MEDIUM/HIGH potensial**

Detail lengkap ada di §3 dan §5.

---

## 2. Ruang Lingkup & Metodologi

### 2.1 SAST
| Tool | Fungsi | Command |
|---|---|---|
| PHPStan 2.2.5 + Larastan 3.10 | Analisis tipe statis Laravel-aware (level 5), deteksi relasi Eloquent yang salah, method/property tidak ditemukan | `composer sast` |
| Semgrep 1.168 | Pattern-matching kerentanan berbasis OWASP Top 10 (ruleset custom, offline — lihat §2.3) | `composer sast:semgrep` |
| `composer audit` | Cross-check versi dependency terhadap database advisory (Packagist/FriendsOfPHP) | `composer sast:deps` |

Ketiganya digabung lewat `composer sast:all`.

### 2.2 DAST
Script `security/dast/pentest.sh` menjalankan 10 kategori uji terhadap instance yang hidup:

1. Reachability
2. Security headers & information disclosure
3. Debug mode / stack trace leak
4. Exposed sensitive files (`.env`, `.git/config`, log files)
5. Access control — guest ke route terproteksi
6. Bootstrap 2 akun uji (user A & "attacker" B)
7. CSRF protection
8. Rate limiting login (brute force simulation, 12 percobaan)
9. Stored XSS (payload `<img src=x onerror=alert(1337)>` pada field `activity_name`)
10. IDOR / Broken Access Control (user B mencoba hapus & update jadwal milik user A)
11. Mass assignment (paksa `user_id`, `is_verified`, `role` lewat parameter tambahan)

Setiap kategori mencatat verdict **PASS** / **MED** / **HIGH** / **INFO** dan diringkas di akhir run, exit code = jumlah temuan HIGH (dipakai untuk gate CI).

### 2.3 Kenapa ruleset Semgrep custom (bukan registry publik)?
Registry `semgrep.dev` (yang berisi ruleset komunitas `p/php`, `p/security-audit`, dll) tidak terjangkau dari lingkungan pengujian (kebijakan egress jaringan). Sebagai gantinya dibuat **ruleset offline mandiri** yang disimpan di repo:

- `.semgrep/laravel-security.yml` — 11 rule mencakup: SQL injection (`DB::raw`/`whereRaw`), command injection, `eval()`, insecure deserialization, mass assignment, weak hashing (md5/sha1), insecure randomness, debug leftover (`dd()`/`dump()`), hardcoded secret, open redirect, file inclusion, unrestricted file upload.
- `.semgrep/blade-xss.yml` — 2 rule mencakup: output Blade tidak di-escape (`{!! !!}`), data dinamis disuntik ke dalam handler JS inline (`onclick="...{{ }}..."`) yang berisiko DOM XSS.

Keuntungan pendekatan ini: **reproducible** (tidak bergantung koneksi eksternal saat CI/exam berjalan) dan **relevan langsung** dengan stack Laravel/Blade aplikasi ini (bukan ruleset generik yang banyak noise).

---

## 3. Temuan SAST

### 3.1 Semgrep — Security Rules

| # | Rule | Severity | File:Line | Status |
|---|---|---|---|---|
| 1 | `laravel-unvalidated-file-store` | INFO | `app/Http/Controllers/ScheduleController.php:320` | Sudah diperbaiki — lihat §5.2 |

Tidak ditemukan SQL injection, command injection, `eval()`, mass assignment lewat `$request->all()`, hardcoded secret, weak hashing, atau unescaped Blade output (`{!! !!}`) di seluruh codebase (46 file di-scan: `app/`, `resources/`, `routes/`).

**Catatan validasi manual:** finding #1 di atas menandai baris `$request->file('proof_image')->store(...)` — Semgrep men-flag pola ini secara generik (tanpa data-flow analysis lintas baris), sehingga tetap muncul meski validasi `'proof_image' => 'image|mimes:jpg,jpeg,png,webp|max:4096'` sudah ditambahkan tepat di atasnya. Verifikasi manual mengonfirmasi validasi tersebut sudah berjalan (fix di §5.2).

### 3.2 PHPStan + Larastan (Level 5)

94 error terdeteksi. Breakdown:

| Kategori | Jumlah | Root cause |
|---|---|---|
| `class.notFound` (Google Calendar API classes) | 49 | Package `google/apiclient` **tidak** ada di `composer.json` — fitur integrasi Google Calendar belum diaktifkan/opsional. Bukan bug keamanan. |
| `larastan.relationExistence` | 14 | Pola pemanggilan relasi Eloquent yang perlu diverifikasi tipe (mis. akses properti relasi tanpa null-check eksplisit) |
| `property.notFound` | 22 | Sebagian besar terkait dynamic property Eloquent yang belum di-anotasi PHPDoc — type-safety, bukan kerentanan langsung |
| `method.nonObject` / `method.notFound` | 7 | Turunan dari isu Google Calendar Service (lihat baris pertama) |
| `closure.unusedUse` | 1 | Code cleanliness minor |

**Kesimpulan SAST type-analysis:** tidak ada temuan yang mengindikasikan kerentanan keamanan langsung (seperti SQL injection via query builder yang salah tipe, atau null-pointer yang bisa dieksploitasi). Mayoritas noise berasal dari fitur Google Calendar yang belum sepenuhnya di-*wire* dependency-nya. File dengan proporsi error type-safety tertinggi (`ScheduleController.php`, 27 error) direkomendasikan untuk *hardening* PHPDoc di iterasi berikutnya (di luar prioritas keamanan langsung).

### 3.3 Dependency Audit (`composer audit`)

21 advisory ditemukan pada dependency transitif (bukan kode ScheApp sendiri):

| Severity | Jumlah | Contoh |
|---|---|---|
| HIGH | 3 | `laravel/framework` (CRLF injection di default mailer), `symfony/http-kernel` (CVE-2026-45075), `symfony/mime` (CVE-2026-45067) |
| MEDIUM | 13 | `guzzlehttp/guzzle` ×2, `guzzlehttp/psr7` ×3, `laravel/framework` (temporary signed URL path confusion), `league/commonmark` ×2, `symfony/http-foundation`, `symfony/mailer`, `symfony/mime`, `symfony/routing` ×2 |
| LOW | 4 | `symfony/polyfill-intl-idn`, `symfony/yaml` ×3 (ReDoS/billion-laughs pada parser YAML) |

**Analisis dampak:** seluruh advisory berasal dari versi minor/patch framework Laravel & dependency Symfony/Guzzle-nya, bukan dari kode aplikasi ScheApp. Sebagian besar (mailer CRLF, YAML ReDoS, signed-URL confusion) memerlukan kondisi spesifik yang **tidak dieksploitasi lewat alur fitur ScheApp saat ini** (aplikasi tidak memproses YAML dari user, tidak memakai signed URL untuk fitur sensitif). Tetap direkomendasikan menjalankan `composer update` berkala untuk menutup celah ini sebagai *defense in depth*.

---

## 4. Temuan DAST

### 4.1 Hasil Sebelum Remediasi (baseline run pertama)

| # | Kategori | Verdict | Detail |
|---|---|---|---|
| 1–6 | Headers, debug mode, exposed files, access control, bootstrap, CSRF | ✅ PASS (semua) | — |
| 7 | Rate limiting login | 🔴 **HIGH** | 12 percobaan login gagal berturut-turut **tanpa** respons `429` — endpoint `/login` & `/register` tidak memiliki *throttle middleware*, membuka celah brute-force credential terhadap akun manapun. |
| 8 | Stored XSS | ✅ PASS | Payload ter-escape |
| 9 | IDOR | ✅ PASS | `canManage()` di `ScheduleController`/`CalendarController` memvalidasi kepemilikan dengan benar |
| 10 | Mass assignment | ✅ PASS | `$fillable` di model `Schedule` mencegah override `user_id` dari request |
| Header check | Info disclosure | 🟡 **MEDIUM** | Header `X-Powered-By: PHP/8.4.19` bocor — mengekspos versi PHP tepat ke penyerang, mempermudah pemetaan CVE yang relevan untuk versi tersebut. |

### 4.2 Hasil Setelah Remediasi (run final)

```
══ RINGKASAN DAST
HIGH: 0   MED: 0   PASS: 17
→ Tidak ada temuan HIGH. (MED tetap layak ditinjau.)
```

Seluruh 17 pemeriksaan **PASS**, termasuk kedua fix yang diverifikasi ulang:
- Rate limiting login: percobaan ke-N kini menerima `HTTP 429` (throttle 6 percobaan/menit per IP)
- Header `X-Powered-By` tidak lagi muncul di response

### 4.3 Verifikasi Manual Tambahan (di luar output otomatis skrip)

Kategori Stored XSS pada run final tercatat **INFO** (bukan PASS eksplisit) karena skrip otomatis kehilangan jejak sesi login setelah beberapa langkah berantai. Untuk memastikan tidak ada regresi, dilakukan **verifikasi manual** dengan akun bersih:

1. Payload `<img src=x onerror=alert(1337)>XSSPROBEFINAL` disimpan ke `activity_name` (tersimpan mentah di database — perilaku yang benar, karena sanitasi harus terjadi di titik *output*, bukan input).
2. Payload tersebut muncul di **3 titik render** pada halaman `/schedules`:
   - Variabel JavaScript inline (`urgentTask: '...'`)
   - Elemen `<h4>` (nama kartu jadwal)
   - Elemen `<option>` (dropdown pemilihan tugas)
3. **Ketiganya ter-escape dengan benar** menjadi `&lt;img src=x onerror=alert(1337)&gt;XSSPROBEFINAL` — termasuk saat disisipkan ke dalam string literal JavaScript, yang merupakan titik paling rawan untuk *context-breaking* XSS.

**Kesimpulan:** Stored XSS **tidak dapat dieksploitasi** pada field `activity_name`. Blade escaping (`{{ }}`) Laravel bekerja konsisten di semua konteks render yang diuji.

---

## 5. Kerentanan yang Ditemukan & Remediasi

### 5.1 [HIGH] Tidak Ada Rate Limiting pada Login/Register

- **CWE:** CWE-307 — Improper Restriction of Excessive Authentication Attempts
- **OWASP:** A07:2021 — Identification and Authentication Failures
- **Lokasi:** `routes/web.php` (route `POST /login`, `POST /register`)
- **Deskripsi:** Endpoint autentikasi tidak memiliki pembatasan jumlah percobaan, memungkinkan serangan *credential stuffing* / *brute force* password tanpa hambatan.
- **Proof of Concept:** 12 request `POST /login` berturut-turut dengan password salah semuanya direspons `HTTP 302` (redirect balik ke form, bukan diblokir) — tidak ada `HTTP 429` sepanjang percobaan.
- **Remediasi:**
  ```php
  // routes/web.php
  Route::post('/login', [AuthController::class, 'login'])->middleware(['guest', 'throttle:6,1']);
  Route::post('/register', [AuthController::class, 'register'])->middleware(['guest', 'throttle:6,1']);
  ```
  Membatasi 6 percobaan per menit per kombinasi IP+sesi (default Laravel `ThrottleRequests`).
- **Verifikasi:** Re-run DAST menunjukkan `HTTP 429` muncul pada percobaan berikutnya. **Status: FIXED.**

### 5.2 [MEDIUM→dicegah jadi HIGH] Upload File Bukti Tugas Tanpa Validasi

- **CWE:** CWE-434 — Unrestricted Upload of File with Dangerous Type
- **OWASP:** A04:2021 — Insecure Design
- **Lokasi:** `app/Http/Controllers/ScheduleController.php`, method `toggleComplete()` (upload `proof_image`)
- **Deskripsi:** File yang diunggah sebagai "bukti selesai tugas" langsung disimpan ke disk publik (`store('proofs', 'public')`) **tanpa validasi mime-type atau ukuran**. Tanpa pembatasan, penyerang bisa mengunggah file `.svg` (berisi script — stored XSS saat file dibuka langsung) atau file besar (DoS storage).
- **Ditemukan oleh:** Semgrep rule `laravel-unvalidated-file-store`.
- **Remediasi:**
  ```php
  if ($request->hasFile('proof_image')) {
      $request->validate([
          'proof_image' => 'image|mimes:jpg,jpeg,png,webp|max:4096',
      ]);
      $path = $request->file('proof_image')->store('proofs', 'public');
      ...
  }
  ```
- **Verifikasi:** Validasi dikonfirmasi aktif tepat sebelum pemanggilan `store()`. **Status: FIXED.**

### 5.3 [INFO] Header `X-Powered-By` Membocorkan Versi PHP

- **CWE:** CWE-200 — Exposure of Sensitive Information
- **OWASP:** A05:2021 — Security Misconfiguration
- **Lokasi:** Level PHP SAPI (`expose_php=On`), bukan kode aplikasi
- **Deskripsi:** Middleware `SecurityHeaders` sudah memanggil `$response->headers->remove('X-Powered-By')`, namun PHP built-in server tetap menyuntikkan header ini di level SAPI (di luar jangkauan header bag Symfony/Laravel), sehingga tidak benar-benar terhapus dari response.
- **Remediasi:** Tambah `header_remove('X-Powered-By')` native PHP di middleware yang sama, dipanggil setelah header bag Symfony diproses:
  ```php
  $response->headers->remove('X-Powered-By');
  if (! headers_sent()) {
      @header_remove('X-Powered-By');
  }
  ```
- **Verifikasi:** Header tidak lagi muncul di response `curl -D -`. **Status: FIXED.**

---

## 6. Aspek Keamanan yang Sudah Terbukti Kuat

Pengujian juga mengonfirmasi kontrol keamanan yang **sudah berjalan dengan benar** sejak awal (tidak perlu remediasi):

| Kontrol | Bukti |
|---|---|
| **CSRF Protection** | POST tanpa token `_token` valid ditolak dengan `HTTP 419` |
| **Broken Access Control (IDOR)** | User B tidak bisa menghapus (`HTTP 403`) atau mengubah (`HTTP 419`/`403`) jadwal milik User A, baik lewat route web maupun API `/calendar/events/{id}` |
| **Mass Assignment** | Field `user_id`, `is_verified`, `role` yang disisipkan paksa ke body request diabaikan — `$fillable` di model `Schedule` bekerja sesuai desain |
| **Stored XSS** | Payload HTML/JS ter-escape di semua titik render (HTML attribute, teks, dan string literal JavaScript) |
| **Session Guard** | Guest yang mengakses `/schedules` diarahkan ke `/login` (`HTTP 302`) |
| **Information Disclosure** | `.env`, `.git/config`, `storage/logs/laravel.log`, `composer.json` semua tidak dapat diakses langsung via HTTP |
| **Debug Mode** | Halaman 404 tidak membocorkan stack trace / path server (APP_DEBUG=false efektif) |
| **Security Headers** | `X-Frame-Options`, `X-Content-Type-Options`, `Content-Security-Policy` semua terpasang di setiap response |

---

## 7. Rekomendasi Lanjutan (Di Luar Lingkup Otomatis)

Pengujian SAST/DAST otomatis ini **tidak menggantikan** pentest manual penuh. Area yang direkomendasikan untuk diuji manual (mis. dengan Burp Suite/OWASP ZAP) sebagai kelanjutan:

1. **Business logic abuse** — potensi manipulasi sistem gamifikasi (XP/level/badge) lewat manipulasi timestamp atau request duplikat.
2. **Race condition** — dua request simultan pada `toggleComplete()`/`destroy()` untuk jadwal yang sama.
3. **Rate limiting di endpoint API** (`/api/login`, `/api/schedules`) — belum diuji spesifik oleh harness ini, DAST saat ini fokus ke rute web session-based.
4. **Android WebView** (jika target ujian mencakup APK) — pengujian sertifikat TLS custom, JavaScript bridge, deep-link handling.
5. **Dependency upgrade** — jadwalkan `composer update` untuk menutup 21 advisory di §3.3, prioritaskan 3 yang HIGH severity terlebih dahulu.

---

## 8. Cara Reproduksi

```bash
# SAST — tidak perlu server menyala
composer sast:all              # PHPStan/Larastan + Semgrep + composer audit

# DAST — server harus menyala dulu
php artisan serve
composer dast                  # atau: bash security/dast/pentest.sh http://127.0.0.1:8000
```

Exit code `security/dast/pentest.sh` sama dengan jumlah temuan **HIGH** (0 = bersih), sehingga dapat digunakan sebagai *quality gate* di pipeline CI/CD.

---

## 9. Lampiran — File Terkait

| File | Deskripsi |
|---|---|
| `phpstan.neon` | Konfigurasi PHPStan + Larastan |
| `.semgrep/laravel-security.yml` | Ruleset Semgrep — kerentanan umum Laravel/PHP |
| `.semgrep/blade-xss.yml` | Ruleset Semgrep — deteksi XSS pada template Blade |
| `security/dast/pentest.sh` | Harness DAST — 10 kategori uji otomatis |
| `app/Http/Middleware/SecurityHeaders.php` | Middleware security header (termasuk fix §5.3) |
| `routes/web.php` | Route dengan throttle middleware (fix §5.1) |
| `app/Http/Controllers/ScheduleController.php` | Validasi upload (fix §5.2) |
