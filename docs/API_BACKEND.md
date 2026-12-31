# coolstuff: Kontrak API Backend

Versi 1.1, 29 Desember 2026

Dokumen ini adalah kontrak antara backend coolstuff dan aplikasi Flutter coolstuff. Aplikasi mobile saat ini berjalan dengan mock repository. Saat backend siap, aplikasi tinggal diarahkan ke base URL backend tanpa mengubah alur layar.

Jika backend perlu mengubah bentuk request, response, nama field, atau event WebSocket, ubah dokumen ini lebih dulu dan kabari pengembang mobile supaya kedua sisi tetap sinkron.

## 1. Ringkasan sistem

- Autentikasi memakai email dan password. Role diambil dari akun di server, bukan dari pilihan di halaman login.
- Ada dua role: `buyer` dan `seller`.
- Pembeli bisa mendaftar lalu langsung aktif.
- Penjual mendaftar lalu wajib aktivasi dengan kode OTP 6 digit sebelum boleh membuat barang.
- Barang thrift dikelola lewat REST API. Harga dikirim sebagai bilangan bulat Rupiah tanpa titik atau awalan `Rp`.
- Chat berjalan real-time lewat WebSocket. Riwayat chat disimpan di server dan bisa dihapus.
- Penyimpanan backend memakai PostgreSQL. Kontrak REST dan WebSocket tidak berubah karena pilihan database; rekomendasi skema ada di bagian 11.
- Wishlist tidak memakai backend. Wishlist disimpan di state aplikasi mobile.
- Backend dan WebSocket dilayani dari origin yang sama.

## 2. Konvensi API

### Base URL

| Lingkungan | REST | WebSocket |
|---|---|---|
| Mesin backend | `http://localhost:3000` | `ws://localhost:3000/ws` |
| Emulator Android | `http://10.0.2.2:3000` | `ws://10.0.2.2:3000/ws` |
| HP fisik di Wi-Fi yang sama | `http://<IP-laptop>:3000` | `ws://<IP-laptop>:3000/ws` |
| Produksi | `https://<domain>` | `wss://<domain>/ws` |

Tidak ada prefix `/api`. Semua endpoint berada langsung di root.

### Header

- Request dengan body wajib memakai `Content-Type: application/json`.
- Endpoint terproteksi wajib memakai `Authorization: Bearer <token>`.
- Endpoint publik hanya: `GET /health`, `POST /auth/register`, `POST /auth/login`, `POST /auth/resend-otp`, dan `POST /auth/verify-otp`.

### Format data

- Semua body request dan response berupa JSON UTF-8.
- Waktu memakai ISO 8601 UTC dengan milidetik, contoh `2026-12-29T09:15:00.000Z`.
- ID berupa string unik. Klien tidak boleh mengasumsikan pola tertentu di luar data seed.
- Harga dan stok berupa integer JSON, bukan string.
- Field yang belum punya nilai ditulis `null`, bukan dihilangkan.
- Field internal seperti `passwordHash`, `otpHash`, `otpExpiresAt`, dan `otpAttempts` tidak boleh pernah muncul di response.

### Format error REST

```json
{
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "Data barang tidak valid",
    "details": {
      "fields": {
        "price": "Harga thrift harus lebih dari 0",
        "originalPrice": "Harga asli tidak boleh kurang dari harga thrift"
      }
    }
  }
}
```

`details` opsional. `code` dan `message` wajib ada. Pesan error memakai bahasa Indonesia yang bisa langsung ditampilkan ke pengguna.

| Kode | HTTP | Kapan dipakai |
|---|---|---|
| `VALIDATION_ERROR` | 400 | Body atau query tidak valid |
| `INVALID_OTP` | 400 | Kode OTP salah |
| `OTP_EXPIRED` | 400 | OTP sudah kedaluwarsa atau belum pernah dibuat |
| `INVALID_CREDENTIALS` | 401 | Email atau password salah saat login |
| `UNAUTHORIZED` | 401 | Token tidak ada, rusak, atau kedaluwarsa |
| `FORBIDDEN` | 403 | Role tidak sesuai, bukan pemilik barang, bukan peserta percakapan, atau bukan pengirim pesan |
| `SELLER_NOT_ACTIVATED` | 403 | Penjual belum aktivasi OTP mencoba melakukan aksi yang butuh penjual aktif |
| `NOT_FOUND` | 404 | Resource tidak ditemukan |
| `EMAIL_TAKEN` | 409 | Email sudah terdaftar |
| `ALREADY_ACTIVATED` | 409 | Akun sudah aktif saat mencoba verifikasi OTP |
| `PRODUCT_OUT_OF_STOCK` | 409 | Pembeli membuat percakapan baru untuk barang dengan stok 0 |
| `OTP_COOLDOWN` | 429 | Minta OTP lagi sebelum jeda 60 detik selesai |
| `TOO_MANY_ATTEMPTS` | 429 | Salah OTP sudah 5 kali, kode lama hangus |
| `INTERNAL_ERROR` | 500 | Kesalahan server |

## 3. Aktor dan hak akses

| Aktor | Yang boleh dilakukan |
|---|---|
| Publik | Register, login, minta ulang OTP, verifikasi OTP, health check |
| Pembeli (`buyer`) | Baca barang dan kategori, mulai percakapan dari barang, kirim pesan, baca riwayat, tandai dibaca, hapus percakapan atau pesannya sendiri |
| Penjual aktif (`seller`, `isActivated: true`) | Semua akses baca pembeli, tambah barang, ubah dan hapus barang miliknya, membalas chat sebagai penjual |
| Penjual belum aktif (`seller`, `isActivated: false`) | `GET /auth/me`, minta ulang OTP, verifikasi OTP. Boleh membaca barang, tetapi ditolak dengan `SELLER_NOT_ACTIVATED` saat menulis barang dan ditolak saat konek WebSocket |

Aturan role dan status aktivasi selalu dibaca dari akun di penyimpanan server berdasarkan token. Nilai `role`, `sellerId`, `sellerName`, atau `isActivated` yang dikirim client harus diabaikan.

## 4. Model data

### User

```json
{
  "id": "u1",
  "name": "Budi Santoso",
  "email": "pembeli@coolstuff.com",
  "role": "buyer",
  "isActivated": true,
  "createdAt": "2026-12-01T08:00:00.000Z"
}
```

`role` hanya `"buyer"` atau `"seller"`.

### ThriftItem

```json
{
  "id": "p1",
  "title": "Jaket Denim Levi's 70507",
  "description": "Jaket denim Levi's seri 70507 dengan potongan boxy khas 90an. Denim tebal sudah melunak, semua kancing lengkap, tanpa sobek atau tambalan.",
  "price": 385000,
  "originalPrice": 950000,
  "imageUrl": "https://images.unsplash.com/photo-1551537482-f2075a1d41f2?auto=format&fit=crop&w=800&q=80",
  "imageAspectRatio": 1.0,
  "category": "Outerwear",
  "condition": "Bagus",
  "size": "L",
  "stock": 1,
  "sellerId": "u2",
  "sellerName": "Seller Cool",
  "createdAt": "2026-12-20T08:00:00.000Z",
  "updatedAt": "2026-12-20T08:00:00.000Z"
}
```

`price` dan `originalPrice` dalam Rupiah. `originalPrice` selalu lebih besar atau sama dengan `price`. Diskon tidak disimpan di backend, melainkan dihitung aplikasi mobile.

### Conversation

```json
{
  "id": "c1",
  "product": {
    "id": "p1",
    "title": "Jaket Denim Levi's 70507",
    "price": 385000,
    "imageUrl": "https://images.unsplash.com/photo-1551537482-f2075a1d41f2?auto=format&fit=crop&w=800&q=80",
    "imageAspectRatio": 1.0,
    "stock": 1
  },
  "buyer": {
    "id": "u1",
    "name": "Budi Santoso"
  },
  "seller": {
    "id": "u2",
    "name": "Seller Cool"
  },
  "lastMessage": "Masih ada kak?",
  "lastMessageAt": "2026-12-29T09:15:00.000Z",
  "unread": 1,
  "createdAt": "2026-12-29T09:10:00.000Z",
  "updatedAt": "2026-12-29T09:15:00.000Z"
}
```

- `product` adalah ringkasan barang saat ini, bukan salinan beku. Perubahan harga atau judul barang langsung terlihat di percakapan.
- `unread` adalah jumlah pesan belum dibaca untuk pengguna yang sedang meminta data, bukan untuk lawan bicaranya.
- Jika belum ada pesan, `lastMessage` dan `lastMessageAt` bernilai `null`.

### ChatMessage

```json
{
  "id": "m1",
  "conversationId": "c1",
  "senderId": "u1",
  "text": "Masih ada kak?",
  "isRead": false,
  "createdAt": "2026-12-29T09:15:00.000Z"
}
```

`isRead` menjadi `true` setelah lawan bicara menandai percakapan dibaca.

## 5. Autentikasi

### Token

- Token memakai JWT dengan payload minimal `sub` (ID user), `iat`, dan `exp`.
- Masa berlaku yang disarankan 7 hari untuk demo.
- Secret diambil dari environment variable `JWT_SECRET`.
- Setiap request terproteksi wajib memuat ulang user dari `sub`, lalu memakai `role` dan `isActivated` terbaru dari penyimpanan.
- Tidak perlu endpoint logout. Aplikasi menghapus token dari perangkat saat pengguna keluar.

### OTP aktivasi penjual

- Kode 6 digit, boleh diawali angka nol, jadi perlakukan sebagai string.
- Berlaku 10 menit.
- Jeda minta ulang 60 detik.
- Maksimal 5 percobaan salah. Setelah itu kode hangus dan pengguna harus minta kode baru.
- Minta kode baru menghanguskan kode lama.
- Kode tidak boleh dikembalikan di response API mana pun.
- Selama SMTP belum dikonfigurasi, kode wajib dicetak ke console server, contoh:

```text
[OTP] calon@coolstuff.com -> 048213 (berlaku 10 menit)
```

- Jika SMTP dikonfigurasi, kode dikirim ke email pengguna. Mencetak ke console hanya boleh dilakukan di mode development.

### 5.1 POST /auth/register

Auth: publik.

Request:

```json
{
  "name": "Calon Penjual",
  "email": "calon@coolstuff.com",
  "password": "password123",
  "role": "seller"
}
```

Aturan validasi:

- `name`: string, 2 sampai 60 karakter setelah trim.
- `email`: format email valid, diubah ke huruf kecil dan di-trim. Harus unik.
- `password`: 8 sampai 72 karakter, tidak di-trim.
- `role`: `"buyer"` atau `"seller"`.

Response `201 Created`:

```json
{
  "token": "<jwt>",
  "user": {
    "id": "u3",
    "name": "Calon Penjual",
    "email": "calon@coolstuff.com",
    "role": "seller",
    "isActivated": false,
    "createdAt": "2026-12-29T09:00:00.000Z"
  },
  "otpSent": true
}
```

- Untuk `buyer`: `isActivated` langsung `true` dan `otpSent` bernilai `false`.
- Untuk `seller`: `isActivated` bernilai `false`, server membuat OTP, `otpSent` bernilai `true`.
- Email duplikat menghasilkan `409 EMAIL_TAKEN`.

### 5.2 POST /auth/login

Auth: publik.

Request:

```json
{
  "email": "pembeli@coolstuff.com",
  "password": "password123"
}
```

Response `200 OK`:

```json
{
  "token": "<jwt>",
  "user": {
    "id": "u1",
    "name": "Budi Santoso",
    "email": "pembeli@coolstuff.com",
    "role": "buyer",
    "isActivated": true,
    "createdAt": "2026-12-01T08:00:00.000Z"
  }
}
```

- Penjual yang belum aktif tetap mendapat `200` dengan `user.isActivated: false`. Aplikasi memakai nilai itu untuk membuka halaman Aktivasi.
- Email atau password salah menghasilkan `401 INVALID_CREDENTIALS`.

### 5.3 POST /auth/resend-otp

Auth: publik.

Request:

```json
{
  "email": "calon@coolstuff.com"
}
```

Response `200 OK`:

```json
{
  "sent": true
}
```

Aturan:

- Hanya akun penjual yang belum aktif yang benar-benar dibuatkan OTP baru.
- Jika email tidak ditemukan, milik pembeli, atau penjual sudah aktif, response tetap `200 { "sent": true }` tanpa membuat atau mengirim OTP. Ini mencegah penebakan email terdaftar.
- Jika masih dalam jeda 60 detik, response `429 OTP_COOLDOWN` dengan `details.retryAfterSeconds`.

### 5.4 POST /auth/verify-otp

Auth: publik.

Request:

```json
{
  "email": "calon@coolstuff.com",
  "code": "048213"
}
```

Response `200 OK`:

```json
{
  "token": "<jwt-baru>",
  "user": {
    "id": "u3",
    "name": "Calon Penjual",
    "email": "calon@coolstuff.com",
    "role": "seller",
    "isActivated": true,
    "createdAt": "2026-12-29T09:00:00.000Z"
  }
}
```

Error:

- `404 NOT_FOUND`: email tidak terdaftar.
- `409 ALREADY_ACTIVATED`: akun sudah aktif.
- `400 OTP_EXPIRED`: OTP tidak ada atau sudah lewat 10 menit.
- `400 INVALID_OTP`: kode salah, sisa percobaan masih ada.
- `429 TOO_MANY_ATTEMPTS`: sudah 5 kali salah. Kode hangus, pengguna harus minta OTP baru.
- Setelah berhasil, `isActivated` menjadi `true`, OTP dihapus, dan token baru dikembalikan.

### 5.5 GET /auth/me

Auth: token valid, termasuk penjual yang belum aktif.

Response `200 OK`:

```json
{
  "user": {
    "id": "u1",
    "name": "Budi Santoso",
    "email": "pembeli@coolstuff.com",
    "role": "buyer",
    "isActivated": true,
    "createdAt": "2026-12-01T08:00:00.000Z"
  }
}
```

## 6. Barang

### Aturan field

| Field | Tipe | Aturan |
|---|---|---|
| `title` | string | Wajib, trim, 3 sampai 80 karakter |
| `description` | string | Wajib, trim, 10 sampai 1000 karakter |
| `price` | integer | Wajib, lebih dari 0, Rupiah tanpa desimal |
| `originalPrice` | integer | Wajib, lebih dari 0, tidak boleh kurang dari `price` |
| `imageUrl` | string | Wajib, URL valid dengan skema `http` atau `https`, maksimal 500 karakter |
| `imageAspectRatio` | number | Wajib, 0.75 sampai 1.3 inklusif, dipakai untuk tinggi kartu masonry |
| `category` | string | Wajib, salah satu nilai dari `GET /categories` |
| `condition` | string | Wajib, salah satu dari `"Like New"`, `"Bagus"`, `"Minor"` |
| `size` | string | Wajib, trim, 1 sampai 16 karakter |
| `stock` | integer | Wajib, 0 sampai 999 |
| `id`, `sellerId`, `sellerName`, `createdAt`, `updatedAt` | - | Read-only, diisi server. Nilai dari client diabaikan |

Kategori yang diizinkan, berurutan:

```json
["Outerwear", "Atasan", "Bawahan", "Dress", "Aksesoris", "Lainnya"]
```

### 6.1 GET /products

Auth: token valid.

Query opsional, semuanya bisa dikombinasikan dengan logika AND:

- `search`: substring judul barang, tidak peka huruf besar kecil.
- `category`: harus sama persis dengan salah satu kategori.
- `condition`: harus sama persis dengan salah satu kondisi.
- `sellerId`: filter barang milik penjual tertentu.

Urutan default: `createdAt` terbaru lebih dulu.

Response `200 OK`:

```json
{
  "products": [
    {
      "id": "p6",
      "title": "Jaket Kulit Asli 90an",
      "description": "Jaket kulit asli warna hitam dengan lapisan dalam rapi. Kulit masih lentur, resleting dan jahitan lengkap, sudah dirawat rutin.",
      "price": 420000,
      "originalPrice": 1250000,
      "imageUrl": "https://images.unsplash.com/photo-1551028719-00167b16eac5?auto=format&fit=crop&w=800&q=80",
      "imageAspectRatio": 1.1,
      "category": "Outerwear",
      "condition": "Bagus",
      "size": "M",
      "stock": 3,
      "sellerId": "u2",
      "sellerName": "Seller Cool",
      "createdAt": "2026-12-25T08:00:00.000Z",
      "updatedAt": "2026-12-25T08:00:00.000Z"
    }
  ]
}
```

Jika tidak ada yang cocok, kembalikan `200` dengan `"products": []`, bukan `404`.

### 6.2 GET /products/:id

Auth: token valid.

Response `200 OK`:

```json
{
  "product": {
    "id": "p1",
    "title": "Jaket Denim Levi's 70507",
    "description": "Jaket denim Levi's seri 70507 dengan potongan boxy khas 90an. Denim tebal sudah melunak, semua kancing lengkap, tanpa sobek atau tambalan.",
    "price": 385000,
    "originalPrice": 950000,
    "imageUrl": "https://images.unsplash.com/photo-1551537482-f2075a1d41f2?auto=format&fit=crop&w=800&q=80",
    "imageAspectRatio": 1.0,
    "category": "Outerwear",
    "condition": "Bagus",
    "size": "L",
    "stock": 1,
    "sellerId": "u2",
    "sellerName": "Seller Cool",
    "createdAt": "2026-12-20T08:00:00.000Z",
    "updatedAt": "2026-12-20T08:00:00.000Z"
  }
}
```

Error: `404 NOT_FOUND`.

### 6.3 GET /categories

Auth: token valid.

Response `200 OK`:

```json
{
  "categories": ["Outerwear", "Atasan", "Bawahan", "Dress", "Aksesoris", "Lainnya"]
}
```

### 6.4 POST /products

Auth: penjual aktif. Pembeli mendapat `403 FORBIDDEN`, penjual belum aktif mendapat `403 SELLER_NOT_ACTIVATED`.

Request:

```json
{
  "title": "Jaket Denim Vintage",
  "description": "Denim tebal, kondisi like new, jarang dipakai.",
  "price": 175000,
  "originalPrice": 350000,
  "imageUrl": "https://images.unsplash.com/photo-1542272604-787c3835535d?auto=format&fit=crop&w=800&q=80",
  "imageAspectRatio": 0.8,
  "category": "Outerwear",
  "condition": "Like New",
  "size": "L",
  "stock": 1
}
```

Response `201 Created`:

```json
{
  "product": {
    "id": "p7",
    "title": "Jaket Denim Vintage",
    "description": "Denim tebal, kondisi like new, jarang dipakai.",
    "price": 175000,
    "originalPrice": 350000,
    "imageUrl": "https://images.unsplash.com/photo-1542272604-787c3835535d?auto=format&fit=crop&w=800&q=80",
    "imageAspectRatio": 0.8,
    "category": "Outerwear",
    "condition": "Like New",
    "size": "L",
    "stock": 1,
    "sellerId": "u2",
    "sellerName": "Seller Cool",
    "createdAt": "2026-12-29T10:00:00.000Z",
    "updatedAt": "2026-12-29T10:00:00.000Z"
  }
}
```

`id`, `sellerId`, dan `sellerName` diisi server dari akun yang login.

### 6.5 PUT /products/:id

Auth: penjual aktif pemilik barang.

`PUT` mengganti seluruh field yang dapat diedit. Kirim body yang sama lengkapnya seperti `POST /products`; field yang tidak dikirim dianggap tidak valid.

Response `200 OK`:

```json
{
  "product": {
    "id": "p7",
    "title": "Jaket Denim Vintage",
    "description": "Denim tebal, kondisi like new, jarang dipakai.",
    "price": 150000,
    "originalPrice": 350000,
    "imageUrl": "https://images.unsplash.com/photo-1542272604-787c3835535d?auto=format&fit=crop&w=800&q=80",
    "imageAspectRatio": 0.8,
    "category": "Outerwear",
    "condition": "Like New",
    "size": "L",
    "stock": 1,
    "sellerId": "u2",
    "sellerName": "Seller Cool",
    "createdAt": "2026-12-29T10:00:00.000Z",
    "updatedAt": "2026-12-29T10:05:00.000Z"
  }
}
```

Error:

- `403 SELLER_NOT_ACTIVATED` untuk penjual belum aktif.
- `403 FORBIDDEN` untuk pembeli atau penjual yang bukan pemilik barang.
- `404 NOT_FOUND` jika barang tidak ada.
- `sellerId`, `sellerName`, `createdAt` tidak berubah. `updatedAt` diperbarui server.

### 6.6 DELETE /products/:id

Auth: penjual aktif pemilik barang.

Response `200 OK`:

```json
{
  "deleted": true,
  "id": "p7"
}
```

Aturan cascade:

- Semua percakapan yang memakai `productId` tersebut ikut dihapus beserta seluruh pesannya, untuk kedua peserta.
- Untuk setiap percakapan yang terhapus, server mengirim event WebSocket `conversation:deleted` ke semua socket kedua peserta yang sedang online.
- Error sama seperti `PUT /products/:id`.

## 7. Percakapan dan pesan

Aturan umum:

- Percakapan hanya dibuat oleh pembeli dari halaman detail barang.
- Satu pembeli hanya punya satu percakapan per barang. Pembuatan berulang mengembalikan percakapan yang sama.
- Penjual melihat semua percakapan yang `sellerId`-nya dia. Pembeli melihat semua percakapan yang `buyerId`-nya dia.
- Mengirim pesan baru hanya lewat WebSocket. REST dipakai untuk membaca riwayat, menandai dibaca, dan menghapus.
- Menghapus percakapan atau pesan berlaku untuk kedua peserta, bukan hanya di perangkat yang menghapus.
- Semua akses percakapan dan pesan wajib lolos cek peserta. Pengguna yang bukan peserta mendapat `403 FORBIDDEN`.

### 7.1 GET /conversations

Auth: token valid.

Response `200 OK`:

```json
{
  "conversations": [
    {
      "id": "c1",
      "product": {
        "id": "p1",
        "title": "Jaket Denim Levi's 70507",
        "price": 385000,
        "imageUrl": "https://images.unsplash.com/photo-1551537482-f2075a1d41f2?auto=format&fit=crop&w=800&q=80",
        "imageAspectRatio": 1.0,
        "stock": 1
      },
      "buyer": {
        "id": "u1",
        "name": "Budi Santoso"
      },
      "seller": {
        "id": "u2",
        "name": "Seller Cool"
      },
      "lastMessage": "Masih ada kak?",
      "lastMessageAt": "2026-12-29T09:15:00.000Z",
      "unread": 1,
      "createdAt": "2026-12-29T09:10:00.000Z",
      "updatedAt": "2026-12-29T09:15:00.000Z"
    }
  ]
}
```

- Isi `unread` dihitung untuk pengguna yang meminta.
- Urutan: aktivitas terakhir terbaru lebih dulu. Aktivitas terakhir memakai `lastMessageAt`, atau `createdAt` jika percakapan belum punya pesan.

### 7.2 POST /conversations

Auth: pembeli. Penjual yang mencoba mendapat `403 FORBIDDEN`.

Request:

```json
{
  "productId": "p1"
}
```

Response `201 Created` jika percakapan baru dibuat, `200 OK` jika percakapan untuk pasangan pembeli dan barang itu sudah ada:

```json
{
  "conversation": {
    "id": "c1",
    "product": {
      "id": "p1",
      "title": "Jaket Denim Levi's 70507",
      "price": 385000,
      "imageUrl": "https://images.unsplash.com/photo-1551537482-f2075a1d41f2?auto=format&fit=crop&w=800&q=80",
      "imageAspectRatio": 1.0,
      "stock": 1
    },
    "buyer": {
      "id": "u1",
      "name": "Budi Santoso"
    },
    "seller": {
      "id": "u2",
      "name": "Seller Cool"
    },
    "lastMessage": null,
    "lastMessageAt": null,
    "unread": 0,
    "createdAt": "2026-12-29T09:10:00.000Z",
    "updatedAt": "2026-12-29T09:10:00.000Z"
  }
}
```

Aturan:

- Jika percakapan untuk pasangan pembeli dan barang itu sudah ada, kembalikan percakapan tersebut dengan `200`, walaupun stok barang sekarang 0.
- Jika belum ada dan stok barang 0, kembalikan `409 PRODUCT_OUT_OF_STOCK`.
- Jika barang tidak ada, kembalikan `404 NOT_FOUND`.
- Penjual tidak bisa memulai percakapan. Pembeli tidak bisa memulai percakapan untuk barang miliknya sendiri.

### 7.3 GET /conversations/:id/messages

Auth: peserta percakapan.

Response `200 OK`, pesan diurutkan dari paling lama ke paling baru:

```json
{
  "messages": [
    {
      "id": "m1",
      "conversationId": "c1",
      "senderId": "u1",
      "text": "Masih ada kak?",
      "isRead": true,
      "createdAt": "2026-12-29T09:15:00.000Z"
    },
    {
      "id": "m2",
      "conversationId": "c1",
      "senderId": "u2",
      "text": "Masih ada, kak. Mau nego?",
      "isRead": false,
      "createdAt": "2026-12-29T09:16:00.000Z"
    }
  ]
}
```

Error: `404 NOT_FOUND` jika percakapan tidak ada, `403 FORBIDDEN` jika bukan peserta.

### 7.4 POST /conversations/:id/read

Auth: peserta percakapan. Body tidak wajib.

Menandai semua pesan dari lawan bicara di percakapan itu sebagai sudah dibaca dan mengatur `unread` pengguna yang meminta menjadi 0.

Response `200 OK`:

```json
{
  "ok": true,
  "upToMessageId": "m2"
}
```

`upToMessageId` adalah ID pesan terakhir dari lawan bicara yang ditandai dibaca, atau `null` jika tidak ada pesan dari lawan bicara.

Server juga mengirim event WebSocket `message:read` ke semua socket kedua peserta.

### 7.5 DELETE /conversations/:id

Auth: peserta percakapan.

Menghapus percakapan beserta seluruh pesannya untuk kedua peserta.

Response `200 OK`:

```json
{
  "deleted": true,
  "id": "c1"
}
```

Server mengirim event WebSocket `conversation:deleted` ke semua socket kedua peserta. Setelah dihapus, `message:send` ke percakapan itu menghasilkan error `NOT_FOUND`.

### 7.6 DELETE /conversations/:id/messages/:messageId

Auth: pengirim pesan. Peserta lain, termasuk lawan bicara, tidak boleh menghapus pesan yang bukan miliknya dan mendapat `403 FORBIDDEN`.

Menghapus satu pesan untuk kedua peserta.

Response `200 OK`:

```json
{
  "deleted": true,
  "messageId": "m1"
}
```

- Jika pesan yang dihapus adalah pesan terakhir, `lastMessage` dan `lastMessageAt` percakapan dihitung ulang dari pesan terbaru yang tersisa, atau menjadi `null` jika tidak ada pesan lagi.
- Server mengirim event WebSocket `message:deleted` ke semua socket kedua peserta.

## 8. WebSocket

### 8.1 Koneksi

```text
ws://localhost:3000/ws?token=<jwt>
```

- Token diverifikasi saat handshake.
- Token tidak valid atau tidak ada: tutup koneksi dengan kode `4401`.
- Akun penjual belum aktif: tutup koneksi dengan kode `4403`.
- Satu akun boleh punya lebih dari satu socket aktif. Pengguna dianggap online selama minimal satu socket terbuka.
- Penutupan normal dari client memakai kode `1000`.
- Server sebaiknya mengirim ping keepalive tiap 30 detik dan menutup socket yang tidak merespons.

Semua event berupa JSON dengan field `type`.

### 8.2 Event presence

Presence berlaku global, bukan hanya untuk lawan bicara satu percakapan. Ini membuat status online penjual langsung benar saat pembeli baru memulai percakapan.

Segera setelah handshake berhasil, server mengirim snapshot ke socket yang baru terhubung:

```json
{
  "type": "presence:init",
  "onlineUserIds": ["u2", "u3"]
}
```

`onlineUserIds` berisi semua ID pengguna yang sedang online. ID pengguna yang baru terhubung boleh tidak disertakan.

Saat pengguna berubah dari offline menjadi online (socket pertama tersambung), atau dari online menjadi offline (socket terakhir tertutup), server mengirim ke semua socket lain yang sedang terhubung:

```json
{
  "type": "presence",
  "userId": "u2",
  "isOnline": false
}
```

### 8.3 Client ke server

#### message:send

```json
{
  "type": "message:send",
  "conversationId": "c1",
  "text": "Masih ada kak?",
  "tempId": "tmp-1720000000000"
}
```

- `tempId` wajib, string unik dari client untuk pesan sementara.
- `text` wajib, string, setelah trim panjangnya 1 sampai 2000 karakter.
- Pengirim wajib peserta percakapan.

#### typing

```json
{
  "type": "typing",
  "conversationId": "c1",
  "isTyping": true
}
```

- Tidak disimpan.
- Diteruskan ke semua socket lawan bicara. Jika lawan bicara sedang offline, event dibuang.

#### message:read

```json
{
  "type": "message:read",
  "conversationId": "c1"
}
```

- Efeknya sama dengan `POST /conversations/:id/read`.

### 8.4 Server ke client

#### message:ack

Dikirim hanya ke socket pengirim yang mengirim `message:send`.

```json
{
  "type": "message:ack",
  "tempId": "tmp-1720000000000",
  "message": {
    "id": "m1",
    "conversationId": "c1",
    "senderId": "u1",
    "text": "Masih ada kak?",
    "isRead": false,
    "createdAt": "2026-12-29T09:15:00.000Z"
  }
}
```

#### message:new

Dikirim ke semua socket lawan bicara setelah pesan tersimpan.

```json
{
  "type": "message:new",
  "message": {
    "id": "m1",
    "conversationId": "c1",
    "senderId": "u1",
    "text": "Masih ada kak?",
    "isRead": false,
    "createdAt": "2026-12-29T09:15:00.000Z"
  }
}
```

`message:new` tidak dikirim balik ke socket pengirim. Pengirim memakai `message:ack`.

#### typing

```json
{
  "type": "typing",
  "conversationId": "c1",
  "userId": "u1",
  "isTyping": true
}
```

#### message:read

Dikirim ke semua socket kedua peserta setelah status baca berubah.

```json
{
  "type": "message:read",
  "conversationId": "c1",
  "readerId": "u2",
  "upToMessageId": "m1"
}
```

`upToMessageId` adalah pesan terakhir milik lawan bicara yang ditandai dibaca oleh `readerId`, atau `null` jika tidak ada. Klien pengirim pesan menandai pesannya sampai ID tersebut sebagai sudah dibaca.

#### conversation:deleted

```json
{
  "type": "conversation:deleted",
  "conversationId": "c1"
}
```

Dikirim ke semua socket kedua peserta saat percakapan dihapus lewat REST atau saat barangnya dihapus.

#### message:deleted

```json
{
  "type": "message:deleted",
  "conversationId": "c1",
  "messageId": "m1"
}
```

Dikirim ke semua socket kedua peserta saat satu pesan dihapus.

#### error

```json
{
  "type": "error",
  "code": "VALIDATION_ERROR",
  "message": "Pesan tidak boleh kosong",
  "requestType": "message:send",
  "tempId": "tmp-1720000000000"
}
```

`requestType` dan `tempId` opsional, diisi jika error berasal dari perintah client tertentu. Kode error memakai daftar yang sama dengan REST. Koneksi tetap terbuka setelah error validasi.

### 8.5 Alur kirim pesan

1. Client mengirim `message:send` dengan `tempId`.
2. Server memvalidasi koneksi, percakapan, keanggotaan, dan teks.
3. Server menyimpan pesan, memperbarui `lastMessage`, `lastMessageAt`, `updatedAt`, dan menambah `unread` lawan bicara.
4. Jika penyimpanan gagal, server mengirim `error` dengan `code: "INTERNAL_ERROR"` ke pengirim dan tidak mengirim `message:ack` maupun `message:new`.
5. Jika berhasil, server mengirim `message:ack` ke socket pengirim, lalu `message:new` ke semua socket lawan bicara.
6. Aplikasi pengirim mengganti pesan sementara ber-`tempId` dengan `message` dari `message:ack`. Aplikasi penerima menambah pesan dari `message:new`.

Setelah koneksi WebSocket putus dan tersambung lagi, aplikasi mengambil ulang riwayat lewat `GET /conversations/:id/messages` dan daftar percakapan lewat `GET /conversations`. Server tidak perlu menyimpan `tempId` di riwayat.

## 9. Data seed

### Akun demo

Semua akun memakai password `password123`. Simpan sebagai hash (bcrypt atau argon2), bukan teks biasa.

| ID | Nama | Email | Role | `isActivated` | Kegunaan demo |
|---|---|---|---|---|---|
| `u1` | Budi Santoso | `pembeli@coolstuff.com` | `buyer` | `true` | Login pembeli, mulai chat, kirim pesan |
| `u2` | Seller Cool | `penjual@coolstuff.com` | `seller` | `true` | Pemilik 6 barang awal, membalas chat |
| `u3` | Calon Penjual | `calon@coolstuff.com` | `seller` | `false` | Demo aktivasi OTP penjual |

### Barang awal

Semua barang dimiliki `u2`. Stok, harga, dan kondisi boleh disesuaikan selama mengikuti aturan field.

```json
[
  {
    "id": "p1",
    "title": "Jaket Denim Levi's 70507",
    "description": "Jaket denim Levi's seri 70507 dengan potongan boxy khas 90an. Denim tebal sudah melunak, semua kancing lengkap, tanpa sobek atau tambalan.",
    "price": 385000,
    "originalPrice": 950000,
    "imageUrl": "https://images.unsplash.com/photo-1551537482-f2075a1d41f2?auto=format&fit=crop&w=800&q=80",
    "imageAspectRatio": 1.0,
    "category": "Outerwear",
    "condition": "Bagus",
    "size": "L",
    "stock": 1,
    "sellerId": "u2",
    "sellerName": "Seller Cool",
    "createdAt": "2026-12-20T08:00:00.000Z",
    "updatedAt": "2026-12-20T08:00:00.000Z"
  },
  {
    "id": "p2",
    "title": "Kemeja Chambray 90an",
    "description": "Kemeja chambray biru muda dengan potongan santai khas 90an. Bahan adem, warna belum pudar, cocok dipakai tunggal atau dilapis.",
    "price": 165000,
    "originalPrice": 450000,
    "imageUrl": "https://images.unsplash.com/photo-1596755094514-f87e34085b2c?auto=format&fit=crop&w=800&q=80",
    "imageAspectRatio": 1.05,
    "category": "Atasan",
    "condition": "Like New",
    "size": "M",
    "stock": 1,
    "sellerId": "u2",
    "sellerName": "Seller Cool",
    "createdAt": "2026-12-21T08:00:00.000Z",
    "updatedAt": "2026-12-21T08:00:00.000Z"
  },
  {
    "id": "p3",
    "title": "Sweater Rajut Klasik Oat",
    "description": "Sweater rajut krem dengan detail rumbai di bagian bawah. Rajutan tebal dan lembut, tidak ada benang yang tertarik, nyaman untuk cuaca sejuk.",
    "price": 175000,
    "originalPrice": 480000,
    "imageUrl": "https://images.unsplash.com/photo-1434389677669-e08b4cac3105?auto=format&fit=crop&w=800&q=80",
    "imageAspectRatio": 0.9,
    "category": "Atasan",
    "condition": "Like New",
    "size": "All Size",
    "stock": 2,
    "sellerId": "u2",
    "sellerName": "Seller Cool",
    "createdAt": "2026-12-22T08:00:00.000Z",
    "updatedAt": "2026-12-22T08:00:00.000Z"
  },
  {
    "id": "p4",
    "title": "Celana Jeans Hitam 501",
    "description": "Celana jeans hitam potongan lurus dengan ukuran pinggang 32. Jahitan kuat, warna masih pekat, ada tanda pemakaian wajar di bagian bawah.",
    "price": 210000,
    "originalPrice": 550000,
    "imageUrl": "https://images.unsplash.com/photo-1624378439575-d8705ad7ae80?auto=format&fit=crop&w=800&q=80",
    "imageAspectRatio": 1.0,
    "category": "Bawahan",
    "condition": "Minor",
    "size": "32",
    "stock": 1,
    "sellerId": "u2",
    "sellerName": "Seller Cool",
    "createdAt": "2026-12-23T08:00:00.000Z",
    "updatedAt": "2026-12-23T08:00:00.000Z"
  },
  {
    "id": "p5",
    "title": "Dress Bunga Midi Seventies",
    "description": "Dress midi merah bermotif bunga dengan ikat pinggang senada. Potongan A-line, resleting belakang berfungsi baik, bahan ringan dan tidak menerawang.",
    "price": 195000,
    "originalPrice": 520000,
    "imageUrl": "https://images.unsplash.com/photo-1572804013309-59a88b7e92f1?auto=format&fit=crop&w=800&q=80",
    "imageAspectRatio": 0.8,
    "category": "Dress",
    "condition": "Like New",
    "size": "S",
    "stock": 1,
    "sellerId": "u2",
    "sellerName": "Seller Cool",
    "createdAt": "2026-12-24T08:00:00.000Z",
    "updatedAt": "2026-12-24T08:00:00.000Z"
  },
  {
    "id": "p6",
    "title": "Jaket Kulit Asli 90an",
    "description": "Jaket kulit asli warna hitam dengan lapisan dalam rapi. Kulit masih lentur, resleting dan jahitan lengkap, sudah dirawat rutin.",
    "price": 420000,
    "originalPrice": 1250000,
    "imageUrl": "https://images.unsplash.com/photo-1551028719-00167b16eac5?auto=format&fit=crop&w=800&q=80",
    "imageAspectRatio": 1.1,
    "category": "Outerwear",
    "condition": "Bagus",
    "size": "M",
    "stock": 3,
    "sellerId": "u2",
    "sellerName": "Seller Cool",
    "createdAt": "2026-12-25T08:00:00.000Z",
    "updatedAt": "2026-12-25T08:00:00.000Z"
  }
]
```

Semua URL gambar di atas memakai Unsplash dan sudah bisa diakses.

## 10. Kasus tepi yang wajib ditangani

- Email dinormalisasi dengan trim dan huruf kecil saat register, login, dan verifikasi OTP.
- Token penjual belum aktif tetap boleh dipakai untuk `GET /auth/me`, tetapi tidak untuk menulis barang atau konek WebSocket.
- Pembeli tidak bisa mengubah atau menghapus barang siapa pun, termasuk barang yang sedang dia chat.
- Penjual tidak bisa memulai percakapan lewat `POST /conversations`.
- `POST /conversations` untuk barang yang sama mengembalikan percakapan lama dengan `200`.
- Barang dengan stok 0 tetap tampil di daftar barang. Hanya pembuatan percakapan baru yang ditolak.
- Percakapan tanpa pesan tetap muncul di daftar dengan `lastMessage: null` dan `unread: 0`.
- Pesan kosong atau hanya spasi ditolak, tidak disimpan, dan tidak menambah `unread`.
- Setelah pengguna menandai dibaca, `unread` untuk pengguna itu menjadi 0 dan `isRead` pesan lawan bicara menjadi `true`.
- Menghapus pesan terakhir mengubah `lastMessage` dan `lastMessageAt` menjadi `null`.
- Menghapus barang menghapus semua percakapan dan pesannya, lalu mengirim `conversation:deleted`.
- Dua request `POST /conversations` bersamaan untuk pasangan pembeli dan barang yang sama tetap menghasilkan satu percakapan. Request yang kalah mengembalikan percakapan yang sudah ada dengan `200`.
- Nilai `lastMessage`, `lastMessageAt`, dan `unread` di response harus selalu sesuai dengan isi tabel pesan, termasuk setelah pesan dihapus atau ditandai dibaca.
- Semua data (akun, barang, percakapan, pesan, status baca, status aktivasi) harus tetap ada setelah server direstart.

## 11. Catatan implementasi dan deploy

Stack yang direncanakan: Node.js, Express, `ws`, `cors`, dan PostgreSQL 14 atau lebih baru. Driver yang disarankan `pg` dengan connection pool. ORM seperti Prisma atau Drizzle boleh dipakai selama kontrak ini terpenuhi.

Environment variable yang disarankan:

| Variabel | Default | Keterangan |
|---|---|---|
| `PORT` | `3000` | Port HTTP dan WebSocket |
| `DATABASE_URL` | wajib diisi | Connection string PostgreSQL, contoh `postgresql://user:password@host:5432/coolstuff?sslmode=require` |
| `DATABASE_SSL` | `false` | Set `true` untuk PostgreSQL terkelola yang mewajibkan SSL |
| `JWT_SECRET` | wajib diisi | Secret penandatangan JWT |
| `JWT_EXPIRES_IN` | `7d` | Masa berlaku token |
| `CORS_ORIGIN` | `*` | Origin yang diizinkan saat development |
| `OTP_TTL_MINUTES` | `10` | Masa berlaku OTP |
| `OTP_RESEND_COOLDOWN_SECONDS` | `60` | Jeda minta ulang OTP |
| `OTP_MAX_ATTEMPTS` | `5` | Batas salah OTP |
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASS`, `SMTP_FROM` | kosong | Opsional, untuk kirim OTP ke email |

### 11.1 PostgreSQL

- Buat tabel lewat migration, lalu isi data seed lewat script terpisah. Jangan menyimpan password database atau `DATABASE_URL` asli di repo dan jangan menaruh password user dalam bentuk teks biasa. Gunakan bcrypt atau argon2.
- Gunakan `pg.Pool` dan satu pool untuk seluruh proses. Di lingkungan serverless, pakai connection pooler dari penyedia database.
- Semua timestamp memakai `timestamptz` dan dikirim ke client dalam ISO 8601 UTC.
- `sellerName` pada barang dan nama `buyer` atau `seller` pada percakapan diambil dari tabel `users` lewat join. Ringkasan `product` pada percakapan diambil dari tabel `products`. Dengan begitu perubahan barang langsung tercermin di chat.
- `lastMessage`, `lastMessageAt`, dan `unread` sebaiknya dihitung dari tabel `messages`, bukan disimpan sebagai kolom terpisah, supaya tidak berbeda dengan isi pesan setelah hapus atau tandai dibaca.
- Penyimpanan pesan lewat WebSocket: masukkan pesan ke database lebih dulu, baru kirim `message:ack` dan `message:new`. Jika query gagal, kirim event `error` dan jangan kirim dua event tersebut.
- `POST /conversations` sebaiknya memakai `INSERT ... ON CONFLICT (buyer_id, product_id) DO NOTHING RETURNING ...`. Jika tidak ada baris baru, ambil percakapan yang sudah ada dan kembalikan dengan `200`. Ini menangani dua request bersamaan.
- Sebelum menghapus barang, ambil daftar percakapan yang memakai barang itu beserta peserta dan socket yang sedang online. Hapus barang, biarkan foreign key `ON DELETE CASCADE` menghapus percakapan dan pesannya, lalu kirim `conversation:deleted` untuk tiap percakapan.
- Jangan mencatat token lengkap dari query string WebSocket ke log produksi.

Rekomendasi skema. Ini panduan implementasi, bukan bagian dari kontrak response. Nama kolom dan tipe boleh disesuaikan selama perilaku API tetap sama.

```sql
CREATE TABLE users (
  id text PRIMARY KEY,
  name text NOT NULL,
  email text NOT NULL,
  password_hash text NOT NULL,
  role text NOT NULL CHECK (role IN ('buyer', 'seller')),
  is_activated boolean NOT NULL DEFAULT false,
  otp_hash text,
  otp_expires_at timestamptz,
  otp_attempts integer NOT NULL DEFAULT 0 CHECK (otp_attempts >= 0),
  otp_last_sent_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX users_email_lower_unique ON users (lower(email));

CREATE TABLE products (
  id text PRIMARY KEY,
  title text NOT NULL CHECK (char_length(btrim(title)) BETWEEN 3 AND 80),
  description text NOT NULL CHECK (char_length(btrim(description)) BETWEEN 10 AND 1000),
  price integer NOT NULL CHECK (price > 0),
  original_price integer NOT NULL CHECK (original_price > 0 AND original_price >= price),
  image_url text NOT NULL CHECK (char_length(image_url) <= 500),
  image_aspect_ratio double precision NOT NULL CHECK (image_aspect_ratio BETWEEN 0.75 AND 1.3),
  category text NOT NULL CHECK (category IN ('Outerwear', 'Atasan', 'Bawahan', 'Dress', 'Aksesoris', 'Lainnya')),
  condition text NOT NULL CHECK (condition IN ('Like New', 'Bagus', 'Minor')),
  size text NOT NULL CHECK (char_length(btrim(size)) BETWEEN 1 AND 16),
  stock integer NOT NULL DEFAULT 0 CHECK (stock BETWEEN 0 AND 999),
  seller_id text NOT NULL REFERENCES users (id),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX products_created_at_idx ON products (created_at DESC);
CREATE INDEX products_seller_id_idx ON products (seller_id);
CREATE INDEX products_category_idx ON products (category);
CREATE INDEX products_condition_idx ON products (condition);

CREATE TABLE conversations (
  id text PRIMARY KEY,
  product_id text NOT NULL REFERENCES products (id) ON DELETE CASCADE,
  buyer_id text NOT NULL REFERENCES users (id),
  seller_id text NOT NULL REFERENCES users (id),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT conversations_buyer_product_unique UNIQUE (buyer_id, product_id),
  CONSTRAINT conversations_not_self CHECK (buyer_id <> seller_id)
);

CREATE INDEX conversations_buyer_id_idx ON conversations (buyer_id);
CREATE INDEX conversations_seller_id_idx ON conversations (seller_id);

CREATE TABLE messages (
  id text PRIMARY KEY,
  conversation_id text NOT NULL REFERENCES conversations (id) ON DELETE CASCADE,
  sender_id text NOT NULL REFERENCES users (id),
  text text NOT NULL CHECK (char_length(btrim(text)) BETWEEN 1 AND 2000),
  is_read boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX messages_conversation_created_idx ON messages (conversation_id, created_at);
CREATE INDEX messages_conversation_unread_idx ON messages (conversation_id, is_read) WHERE is_read = false;
```

Catatan skema:

- ID berupa `text` supaya ID seed seperti `u1`, `p1`, dan `c1` bisa langsung dipakai. Untuk data baru, server boleh memakai UUID atau format unik lain.
- `users_email_lower_unique` memastikan email yang beda huruf besar kecil tetap dianggap duplikat.
- `conversations_buyer_product_unique` menjamin satu pembeli hanya punya satu percakapan per barang.
- `ON DELETE CASCADE` dari `conversations.product_id` ke `products.id` dan dari `messages.conversation_id` ke `conversations.id` menangani hapus barang dan hapus percakapan.
- Tabel `messages` tidak menyimpan `tempId`. `tempId` hanya dipakai untuk `message:ack`.

Health check publik:

```text
GET /health -> 200 {"status":"ok"}
```

### 11.2 Hosting

- Dengan PostgreSQL, data tidak lagi bergantung pada filesystem server. Namun WebSocket tetap butuh proses yang hidup dan koneksi TCP yang dipertahankan. Vercel serverless tidak bisa menjadi host `/ws` yang persisten.
- Pilihan paling sederhana: satu proses Node (Express + `ws`) di Render, Railway, Fly.io, atau VPS, terhubung ke PostgreSQL terkelola seperti Neon, Supabase, Railway, atau Render Postgres. Dengan cara ini REST dan WebSocket tetap satu origin.
- Jika REST tetap ingin dijalankan di Vercel, gunakan PostgreSQL terkelola dengan connection pooler. WebSocket harus dipindahkan ke host Node lain atau layanan realtime terpisah, dan aplikasi mobile perlu alamat WebSocket terpisah. Event serta payload WebSocket tetap mengikuti bagian 8.
- Saat backend sudah online, aplikasi mobile diarahkan lewat base URL (`--dart-define=API_BASE_URL=https://<domain>`), bukan mengubah kode layar. Jika WebSocket berada di host berbeda, alamatnya juga perlu bisa diatur lewat konfigurasi build.

## 12. Checklist verifikasi backend

- [ ] `GET /health` mengembalikan `200 {"status":"ok"}` tanpa token. Jika memungkinkan, health check juga memastikan koneksi `SELECT 1` ke PostgreSQL berhasil.
- [ ] Register pembeli menghasilkan `user.isActivated: true` dan `otpSent: false`.
- [ ] Register penjual menghasilkan `user.isActivated: false` dan `otpSent: true`. Kode OTP muncul di console server dan tidak ada di response.
- [ ] Email yang sudah terdaftar tidak bisa didaftarkan lagi dengan huruf besar atau spasi di awal dan akhir.
- [ ] Login penjual belum aktif mengembalikan `200` dengan `isActivated: false`.
- [ ] Token penjual belum aktif ditolak `403 SELLER_NOT_ACTIVATED` saat `POST /products` dan ditolak saat konek WebSocket.
- [ ] OTP salah menghasilkan `400 INVALID_OTP`. OTP benar mengubah `isActivated` menjadi `true` dan mengembalikan token baru.
- [ ] Minta OTP lagi sebelum 60 detik menghasilkan `429 OTP_COOLDOWN`. Lima kali salah menghasilkan `429 TOO_MANY_ATTEMPTS`.
- [ ] Pembeli mendapat `403 FORBIDDEN` saat `POST`, `PUT`, atau `DELETE /products`.
- [ ] Penjual bisa menambah, mengubah, dan menghapus barangnya sendiri. Penjual lain tidak bisa mengubah barang yang bukan miliknya.
- [ ] Field tidak valid menghasilkan `400 VALIDATION_ERROR` dengan pesan yang bisa ditampilkan.
- [ ] `POST /conversations` dua kali untuk barang yang sama mengembalikan percakapan yang sama (`201` lalu `200`).
- [ ] Dua `POST /conversations` bersamaan untuk pasangan pembeli dan barang yang sama tetap menghasilkan satu baris percakapan di PostgreSQL.
- [ ] Pengguna yang bukan peserta mendapat `403 FORBIDDEN` saat membaca pesan, menandai dibaca, atau menghapus percakapan.
- [ ] Pembeli mengirim pesan lewat WebSocket: pengirim menerima `message:ack` dengan `tempId` yang sama, penjual menerima `message:new`.
- [ ] Saat penjual offline, pesan tetap tersimpan. Setelah penjual online dan membuka riwayat, pesan muncul dan `unread` bertambah.
- [ ] Event `typing`, `message:read`, `presence:init`, dan `presence` terkirim sesuai format.
- [ ] `POST /conversations/:id/read` mengubah `isRead` pesan lawan bicara menjadi `true` dan `unread` menjadi 0.
- [ ] Hapus pesan hanya bisa dilakukan pengirimnya. `lastMessage` percakapan ikut diperbarui.
- [ ] Hapus percakapan menghapus semua pesan dan mengirim `conversation:deleted`.
- [ ] Hapus barang menghapus baris barang, percakapan, dan pesannya di PostgreSQL, lalu mengirim `conversation:deleted` untuk tiap percakapan.
- [ ] Restart server dan buat ulang koneksi database tidak menghilangkan akun, barang, percakapan, pesan, status baca, atau status aktivasi.

## 13. Perubahan kontrak

Kontrak ini milik bersama backend dan mobile. Jika ada perubahan yang memengaruhi bentuk data, status code, atau event WebSocket:

1. Perbarui dokumen ini beserta versinya.
2. Catat perubahan di bagian bawah dokumen.
3. Kabari pengembang mobile sebelum perubahan dipakai di server.

| Versi | Tanggal | Perubahan |
|---|---|---|
| 1.0 | 29 Desember 2026 | Versi awal kontrak backend coolstuff |
| 1.1 | 29 Desember 2026 | Penyimpanan ditetapkan memakai PostgreSQL. Tambah environment variable database, rekomendasi skema, catatan transaksi dan cascade, serta penyesuaian catatan hosting |
