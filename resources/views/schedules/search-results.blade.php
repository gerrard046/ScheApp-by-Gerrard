{{--
    [LAB — SENGAJA RENTAN] VULN-05 (CWE-79 Reflected XSS)
    Query pencarian di-render pakai {!! !!} (unescaped) alih-alih {{ }}.
    Lihat security/LAB_NOTES.md.
--}}
<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <title>Hasil Pencarian — ScheApp</title>
</head>
<body style="font-family: sans-serif; padding: 24px;">
    <h2>Hasil pencarian untuk: {!! $q !!}</h2>

    <table border="1" cellpadding="8" cellspacing="0">
        <thead>
            <tr><th>ID</th><th>Aktivitas</th><th>Kategori</th><th>Tanggal</th><th>Jam</th></tr>
        </thead>
        <tbody>
            @forelse ($results as $row)
                <tr>
                    <td>{{ $row->id }}</td>
                    <td>{{ $row->activity_name }}</td>
                    <td>{{ $row->category }}</td>
                    <td>{{ $row->date }}</td>
                    <td>{{ $row->time }}</td>
                </tr>
            @empty
                <tr><td colspan="5">Tidak ada hasil.</td></tr>
            @endforelse
        </tbody>
    </table>

    <p><a href="/schedules">&larr; Kembali</a></p>
</body>
</html>
