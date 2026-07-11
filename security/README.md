# ScheApp — SAST & DAST

Alat keamanan otomatis untuk ScheApp. Dipakai untuk audit internal dan
sebagai baseline sebelum pentest manual (Burp/ZAP/manual testing).

## SAST (Static Analysis) — scan kode tanpa menjalankan aplikasi

```bash
composer sast          # PHPStan + Larastan (level 5, app/routes/config/database)
composer sast:semgrep  # Semgrep, rules custom Laravel (.semgrep/) — OWASP Top 10
composer sast:deps     # composer audit — cek dependency dengan CVE diketahui
composer sast:all       # ketiganya sekaligus
```

Ruleset Semgrep (`.semgrep/`) offline & self-contained (tidak bergantung
registry semgrep.dev), mencakup:
- SQL injection (`DB::raw`, `whereRaw`, dst tanpa binding)
- Command injection, eval(), file inclusion (LFI/RFI)
- Insecure deserialization (`unserialize()` dari input user)
- Mass assignment (`Model::create($request->all())`)
- Weak crypto (md5/sha1 untuk password, rand/mt_rand untuk token)
- Hardcoded secrets, debug leftovers (dd/dump/var_dump)
- Open redirect, unrestricted file upload
- Blade XSS (`{!! !!}` unescaped, data dinamis di handler inline JS)

## DAST (Dynamic Analysis) — uji aplikasi yang sedang berjalan

```bash
php artisan serve                          # jalankan aplikasi dulu
composer dast                               # atau: bash security/dast/pentest.sh
bash security/dast/pentest.sh https://scheapp.onrender.com   # target lain
```

`security/dast/pentest.sh` membuat 2 akun uji (User A & "attacker" User B) lalu
menguji 10 kategori:

1. Reachability
2. Security headers (X-Frame-Options, CSP, dst) & info disclosure
3. Debug mode / stack trace leak
4. Exposed sensitive files (`.env`, `.git/config`, log)
5. Access control — guest ke route terproteksi
6. Registrasi akun uji
7. CSRF protection
8. Rate limiting login (brute force)
9. Stored XSS (`activity_name`)
10. IDOR / broken access control (user B coba hapus/ubah data user A)
11. Mass assignment (paksa `user_id`/`role` dari luar)

Exit code = jumlah temuan **HIGH** (0 = bersih). Cocok dipakai di CI sebagai
gate, atau dijalankan manual sebelum sesi pentest.

## Riwayat Temuan & Perbaikan

| # | Sumber | Temuan | Severity | Status |
|---|---|---|---|---|
| 1 | Semgrep (`laravel-unvalidated-file-store`) | `ScheduleController::toggleComplete()` menyimpan `proof_image` tanpa validasi mime/size (CWE-434) | INFO→ditindaklanjuti | ✅ Fixed — tambah `image\|mimes:jpg,jpeg,png,webp\|max:4096` |
| 2 | DAST (§7) | Tidak ada rate limiting di `/login` & `/register` — brute force mungkin | HIGH | ✅ Fixed — `throttle:6,1` |
| 3 | DAST (§1) | Header `X-Powered-By: PHP/x.x.x` bocor (expose_php=On di level PHP SAPI, di luar jangkauan header bag Symfony) | MEDIUM | ✅ Fixed — `header_remove()` native di `SecurityHeaders` middleware |

Setelah perbaikan: `composer sast:all` bersih (kecuali 1 INFO yang sudah
diverifikasi aman) dan `bash security/dast/pentest.sh` → **HIGH: 0, MED: 0**.

## Catatan untuk sesi pentest manual

- Aplikasi sudah diuji otomatis (SAST+DAST) sebagai baseline — pentest manual
  sebaiknya fokus pada: business-logic abuse (gamifikasi/XP), race condition,
  WebView Android (jika target APK), dan skenario yang butuh penilaian manusia.
- Jalankan `bash security/dast/pentest.sh <URL>` dulu terhadap target sebelum
  sesi manual untuk baseline cepat.
