# coolstuff

Aplikasi mobile Flutter untuk jual beli pakaian vintage preloved. Pembeli bisa
menjelajah barang, menyimpan wishlist, dan bertransaksi lewat chat dengan
penjual. Penjual mengaktifkan lapaknya dengan OTP lalu mengelola barang
dagangannya.

Kategori barang: Outerwear, Atasan, Bawahan, Dress, Aksesoris, dan Lainnya.

## Fitur

- **Dua peran dalam satu aplikasi**: pembeli dan penjual memakai form masuk yang
  sama, peran diambil dari akun.
- **Pendaftaran**: pembeli langsung aktif, penjual wajib aktivasi dengan kode
  OTP 6 digit.
- **Beranda dan Jelajah**: grid masonry bergaya Pinterest, pencarian, filter
  kategori dan kondisi, serta pengurutan harga.
- **Detail barang**: harga, diskon, kondisi, ukuran, stok, info penjual, cara
  beli, dan tombol chat ke penjual.
- **Wishlist**: disimpan lokal per akun di perangkat.
- **Chat realtime**: gelembung pesan, indikator mengetik, status online, tanda
  baca, kirim ulang pesan gagal, hapus pesan, dan hapus percakapan.
- **Kelola barang**: tambah, ubah, dan hapus barang dengan validasi form serta
  rasio foto per barang.
- **Profil**: identitas akun dan keluar. Tanpa tombol kontak eksternal.

## Akun demo

Aplikasi berjalan dengan repository mock sampai backend tersedia. Semua akun
memakai password `password123`.

| Peran | Email |
| --- | --- |
| Pembeli | `pembeli@coolstuff.com` |
| Penjual aktif | `penjual@coolstuff.com` |
| Penjual belum aktif | `calon@coolstuff.com` |

Kode OTP mode demo: `048213`. Data demo bisa dikembalikan lewat tombol
**Reset data demo** di layar Profil.

## Menjalankan

```bash
flutter pub get
flutter run
```

Build dengan data demo (default):

```bash
flutter build apk --dart-define=USE_MOCK=true
```

Saat backend asli sudah tersedia, kontraknya ada di
[`docs/API_BACKEND.md`](docs/API_BACKEND.md). Implementasi `ApiRepository`
mengikuti kontrak tersebut lalu build dengan:

```bash
flutter build apk --dart-define=USE_MOCK=false --dart-define=API_BASE_URL=https://domain-backend
```

## Pengujian

```bash
flutter analyze
flutter test
```

## Struktur

```
lib/
  main.dart                    # Entry point, provider, AuthGate
  config.dart                  # Switch USE_MOCK dan API_BASE_URL
  models/                      # Model data dan error API
  repositories/
    app_repository.dart        # Kontrak repository
    mock_repository.dart       # Repository mock (SharedPreferences)
    chat_event.dart            # Event realtime chat
  state/                       # Provider: auth, items, wishlist, chat
  screens/                     # 12 layar + splash + main shell
  widgets/                     # Komponen UI yang dipakai ulang
  theme/                       # Warna dan tema
  utils/                       # Formatter dan validator
assets/fonts/                  # Plus Jakarta Sans dan DM Serif Display
docs/API_BACKEND.md            # Kontrak backend REST + WebSocket
test/widget_test.dart          # Widget test alur utama
```

## Teknologi

Flutter, Provider, `http`, `web_socket_channel`, `shared_preferences`,
`flutter_staggered_grid_view`. Tanpa backend lokal: data demo disimpan di
perangkat lewat `SharedPreferences`.
