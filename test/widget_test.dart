import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ta_mobile/main.dart';
import 'package:ta_mobile/repositories/mock_repository.dart';
import 'package:ta_mobile/state/chat_provider.dart';
import 'package:ta_mobile/state/items_provider.dart';

/// Pumps frames at a fixed 25 ms step. Avoids pumpAndSettle because some
/// screens keep a spinner or a 60 second OTP countdown alive on purpose.
Future<void> pumpMs(WidgetTester tester, int ms, {int step = 25}) async {
  var elapsed = 0;
  while (elapsed < ms) {
    await tester.pump(Duration(milliseconds: step));
    elapsed += step;
  }
}

/// Lets any floating SnackBar time out so no timer outlives the test.
Future<void> drainSnackBars(WidgetTester tester) async {
  await pumpMs(tester, 4800, step: 100);
  await pumpMs(tester, 400, step: 100);
}

Future<MockRepository> pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(430, 932);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final repository = await MockRepository.create();
  await tester.pumpWidget(CoolstuffApp(repository: repository));
  await pumpMs(tester, 300);
  return repository;
}

Future<void> fillField(WidgetTester tester, Finder finder, String text) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.enterText(finder, text);
  await tester.pump();
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

Future<void> tapTextButton(WidgetTester tester, String label) async {
  final finder = find.widgetWithText(TextButton, label);
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

Future<void> login(WidgetTester tester, String email, {String password = 'password123'}) async {
  await tester.enterText(find.byKey(const ValueKey('login-email')), email);
  await tester.enterText(find.byKey(const ValueKey('login-password')), password);
  await tester.pump();
  await tapVisible(tester, find.byKey(const ValueKey('login-submit')));
  await pumpMs(tester, 600);
}

Future<void> openRegister(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(TextButton, 'Daftar'));
  await pumpMs(tester, 500);
}

Future<void> fillRegisterForm(
  WidgetTester tester, {
  required String name,
  required String email,
  required String password,
}) async {
  await fillField(tester, find.byKey(const ValueKey('register-name')), name);
  await fillField(tester, find.byKey(const ValueKey('register-email')), email);
  await fillField(tester, find.byKey(const ValueKey('register-password')), password);
  await fillField(tester, find.byType(TextFormField).at(3), password);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('login memvalidasi isian dan menolak kredensial salah', (tester) async {
    await pumpApp(tester);
    expect(find.text('Masuk'), findsWidgets);

    await tapVisible(tester, find.byKey(const ValueKey('login-submit')));
    await pumpMs(tester, 200);
    expect(find.text('Email wajib diisi'), findsOneWidget);
    expect(find.text('Password wajib diisi'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('login-email')), 'bukan-email');
    await tester.enterText(find.byKey(const ValueKey('login-password')), 'apapun');
    await tester.pump();
    await tapVisible(tester, find.byKey(const ValueKey('login-submit')));
    await pumpMs(tester, 200);
    expect(find.text('Format email belum benar'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('login-email')), 'pembeli@coolstuff.com');
    await tester.enterText(find.byKey(const ValueKey('login-password')), 'salahbanget');
    await tester.pump();
    await tapVisible(tester, find.byKey(const ValueKey('login-submit')));
    await pumpMs(tester, 400);
    expect(find.text('Email atau password salah.'), findsOneWidget);
    expect(find.byKey(const ValueKey('login-email')), findsOneWidget);
  });

  testWidgets('pembeli masuk lewat akun demo dan mengelola wishlist lokal', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('pembeli@coolstuff.com'));
    await tester.pump();
    await tapVisible(tester, find.byKey(const ValueKey('login-submit')));
    await pumpMs(tester, 600);

    expect(find.text('Halo, Budi'), findsOneWidget);
    expect(find.text('Barang preloved, dipilih satu per satu.'), findsOneWidget);
    expect(find.text('Baru masuk'), findsOneWidget);
    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Jelajah'), findsOneWidget);
    expect(find.text('Chat'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);
    expect(find.text('Kelola'), findsNothing);

    expect(find.byTooltip('Simpan ke wishlist'), findsWidgets);
    await tester.tap(find.byTooltip('Simpan ke wishlist').first);
    await pumpMs(tester, 600);
    expect(find.text('Disimpan ke wishlist.'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('coolstuff_wishlist_u1'), ['p6']);
    expect(find.byTooltip('Hapus dari wishlist'), findsWidgets);

    await tester.tap(find.byTooltip('Wishlist'));
    await pumpMs(tester, 600);
    expect(find.text('1 barang disimpan'), findsOneWidget);
    expect(find.text('Kacamata Hitam Voyager'), findsOneWidget);

    await tester.tap(find.byTooltip('Hapus dari wishlist'));
    await pumpMs(tester, 600);
    expect(find.text('Dihapus dari wishlist.'), findsOneWidget);
    expect(find.text('Wishlist masih kosong'), findsOneWidget);
    expect(prefs.getStringList('coolstuff_wishlist_u1'), isEmpty);

    await tester.tap(find.text('Cari barang'));
    await pumpMs(tester, 600);
    expect(find.text('Cari barang preloved'), findsOneWidget);
    expect(find.text('6 barang'), findsOneWidget);
    await drainSnackBars(tester);
  });

  testWidgets('pembeli memulai chat dari detail, mengirim pesan, lalu menghapus pesan', (tester) async {
    await pumpApp(tester);
    await login(tester, 'pembeli@coolstuff.com');

    await tester.tap(find.text('Jelajah'));
    await pumpMs(tester, 300);
    expect(find.text('6 barang'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'aurora');
    await pumpMs(tester, 150);
    expect(find.text('1 barang'), findsOneWidget);

    await tester.tap(find.text('Headphone Nirkabel Aurora'));
    await pumpMs(tester, 600);
    expect(find.text('Detail barang'), findsOneWidget);
    expect(find.text('Rp 550.000'), findsWidgets);
    expect(find.byTooltip('Simpan ke wishlist'), findsOneWidget);

    await tester.tap(find.text('Chat penjual'));
    await pumpMs(tester, 700);
    expect(find.text('Seller Cool'), findsOneWidget);
    expect(find.text('Halo, headphone Aurora ini masih ada?'), findsOneWidget);
    expect(find.text('Boleh nego sedikit, kak?'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('chat-composer')), 'Masih bisa nego ke 500 ribu?');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('chat-send')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    // Optimistic bubble shows up before the 450 ms mock ack.
    expect(find.text('Masih bisa nego ke 500 ribu?'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text('Masih bisa nego ke 500 ribu?'), findsOneWidget);

    // Deleting is only offered on delivered own messages, so this also proves
    // the ack replaced the optimistic message with a server message.
    await tester.longPress(find.text('Masih bisa nego ke 500 ribu?'));
    await pumpMs(tester, 250);
    expect(find.text('Hapus pesan?'), findsOneWidget);
    await tapTextButton(tester, 'Hapus');
    await pumpMs(tester, 400);
    expect(find.text('Hapus pesan?'), findsNothing);
    expect(find.text('Masih bisa nego ke 500 ribu?'), findsNothing);
    expect(find.text('Boleh nego sedikit, kak?'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await pumpMs(tester, 600);
    await tester.tap(find.byType(BackButton));
    await pumpMs(tester, 600);

    await tester.tap(find.text('Chat'));
    await pumpMs(tester, 300);
    expect(find.text('Headphone Nirkabel Aurora'), findsOneWidget);
    expect(find.text('Seller Cool'), findsOneWidget);
    expect(find.text('Boleh nego sedikit, kak?'), findsOneWidget);
    await drainSnackBars(tester);
  });

  testWidgets('pembeli menghapus percakapan dari daftar chat', (tester) async {
    await pumpApp(tester);
    await login(tester, 'pembeli@coolstuff.com');

    await tester.tap(find.text('Chat'));
    await pumpMs(tester, 300);
    expect(find.text('Tanya stok dan tawar harga langsung ke penjual.'), findsOneWidget);
    expect(find.text('Headphone Nirkabel Aurora'), findsOneWidget);
    expect(find.text('Seller Cool'), findsOneWidget);
    expect(find.text('Boleh nego sedikit, kak?'), findsOneWidget);

    await tester.tap(find.byTooltip('Opsi percakapan'));
    await pumpMs(tester, 350);
    await tester.tap(find.text('Hapus percakapan'));
    await pumpMs(tester, 350);
    expect(find.text('Hapus percakapan?'), findsOneWidget);
    expect(find.textContaining('Semua pesan dengan Seller Cool'), findsOneWidget);
    await tapTextButton(tester, 'Hapus');
    await pumpMs(tester, 500);
    expect(find.text('Percakapan dihapus.'), findsOneWidget);
    expect(find.text('Belum ada percakapan'), findsOneWidget);
    await drainSnackBars(tester);
  });

  testWidgets('penjual belum aktif wajib aktivasi OTP sebelum masuk', (tester) async {
    await pumpApp(tester);
    await login(tester, 'calon@coolstuff.com');

    expect(find.text('Aktivasi penjual.'), findsOneWidget);
    expect(find.text('048213'), findsNothing);
    expect(find.widgetWithText(TextButton, 'Kirim kode OTP'), findsOneWidget);
    expect(find.text('Lapak kamu.'), findsNothing);

    await tapTextButton(tester, 'Kirim kode OTP');
    await pumpMs(tester, 300);
    expect(find.text('Kode OTP mode demo'), findsOneWidget);
    expect(find.text('048213'), findsOneWidget);
    expect(find.textContaining('Kirim ulang dalam'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Kirim kode OTP'), findsNothing);

    await tester.enterText(find.byKey(const ValueKey('otp-code')), '111111');
    await tester.pump();
    await tapVisible(tester, find.byKey(const ValueKey('otp-submit')));
    await pumpMs(tester, 300);
    expect(find.text('Kode OTP salah. Sisa percobaan 4.'), findsOneWidget);
    expect(find.text('Lapak kamu.'), findsNothing);

    await tester.enterText(find.byKey(const ValueKey('otp-code')), '048213');
    await tester.pump();
    await tapVisible(tester, find.byKey(const ValueKey('otp-submit')));
    await pumpMs(tester, 800);
    expect(find.text('Lapak kamu.'), findsOneWidget);
    expect(find.text('Barang aktif'), findsOneWidget);
    expect(find.text('Total stok'), findsOneWidget);
    expect(find.text('Chat baru'), findsOneWidget);
    expect(find.text('Tambah barang'), findsWidgets);
    expect(find.text('Kelola'), findsOneWidget);
    expect(find.text('Profil'), findsNothing);
    expect(find.text('Aktivasi penjual.'), findsNothing);
    await drainSnackBars(tester);
  });

  testWidgets('daftar penjual mengarah ke aktivasi OTP', (tester) async {
    await pumpApp(tester);
    await openRegister(tester);
    expect(find.text('Buat akun.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('role-seller')));
    await pumpMs(tester, 150);
    expect(find.textContaining('Akun penjual perlu aktivasi'), findsOneWidget);

    await fillRegisterForm(
      tester,
      name: 'Rina Penjual',
      email: 'rina@coolstuff.com',
      password: 'rahasia123',
    );
    await tapVisible(tester, find.byKey(const ValueKey('register-submit')));
    await pumpMs(tester, 900);

    expect(find.text('Aktivasi penjual.'), findsOneWidget);
    expect(find.text('048213'), findsOneWidget);
    expect(find.textContaining('Kirim ulang dalam'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('otp-code')), '123456');
    await tester.pump();
    await tapVisible(tester, find.byKey(const ValueKey('otp-submit')));
    await pumpMs(tester, 300);
    expect(find.text('Kode OTP salah. Sisa percobaan 4.'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('otp-code')), '048213');
    await tester.pump();
    await tapVisible(tester, find.byKey(const ValueKey('otp-submit')));
    await pumpMs(tester, 800);
    expect(find.text('Lapak kamu.'), findsOneWidget);
    expect(find.text('Lapak kamu masih kosong'), findsOneWidget);

    await tester.tap(find.text('Kelola'));
    await pumpMs(tester, 350);
    expect(find.text('Kelola barang'), findsOneWidget);
    expect(find.text('0 barang · Total stok 0'), findsOneWidget);
    expect(find.text('Lapak kamu masih kosong'), findsOneWidget);
    await drainSnackBars(tester);
  });

  testWidgets('daftar pembeli langsung aktif dan email ganda ditolak', (tester) async {
    await pumpApp(tester);
    await openRegister(tester);

    await fillRegisterForm(
      tester,
      name: 'Sari Pembeli',
      email: 'pembeli@coolstuff.com',
      password: 'rahasia123',
    );
    await tapVisible(tester, find.byKey(const ValueKey('register-submit')));
    await pumpMs(tester, 400);
    expect(
      find.text('Email sudah terdaftar. Gunakan email lain atau langsung masuk.'),
      findsOneWidget,
    );
    expect(find.text('Buat akun.'), findsOneWidget);

    await fillField(tester, find.byKey(const ValueKey('register-email')), 'sari@coolstuff.com');
    await tapVisible(tester, find.byKey(const ValueKey('register-submit')));
    await pumpMs(tester, 900);

    expect(find.text('Halo, Sari'), findsOneWidget);
    expect(find.text('Barang preloved, dipilih satu per satu.'), findsOneWidget);
    expect(find.text('Akun pembeli dibuat. Selamat datang di coolstuff.'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);
    expect(find.text('Kelola'), findsNothing);
    await drainSnackBars(tester);
  });

  testWidgets('penjual aktif menambah, mengubah, dan menghapus barang', (tester) async {
    await pumpApp(tester);
    await login(tester, 'penjual@coolstuff.com');
    expect(find.text('Lapak kamu.'), findsOneWidget);

    await tester.tap(find.text('Tambah barang'));
    await pumpMs(tester, 700);
    expect(find.text('Ubah barang'), findsNothing);
    expect(find.byKey(const ValueKey('product-submit')), findsOneWidget);

    // Empty submit shows every required field error.
    await tapVisible(tester, find.byKey(const ValueKey('product-submit')));
    await pumpMs(tester, 300);
    expect(find.text('URL gambar wajib diisi'), findsOneWidget);
    expect(find.text('Judul barang wajib diisi'), findsOneWidget);
    expect(find.text('Deskripsi wajib diisi'), findsOneWidget);
    expect(find.text('Harga thrift wajib diisi'), findsOneWidget);
    expect(find.text('Harga asli wajib diisi'), findsOneWidget);
    expect(find.text('Ukuran wajib diisi'), findsOneWidget);

    await fillField(
      tester,
      find.byKey(const ValueKey('product-image-url')),
      'https://images.unsplash.com/photo-1521572163474-6864f9cf17ab?auto=format&fit=crop&w=800&q=80',
    );
    await pumpMs(tester, 150);
    expect(find.textContaining('Preview · 1.00 · Persegi'), findsOneWidget);

    await fillField(
      tester,
      find.byKey(const ValueKey('product-title')),
      'Kemeja Flanel Vintage',
    );
    await fillField(
      tester,
      find.byKey(const ValueKey('product-description')),
      'Kemeja flanel motif kotak, kondisi bagus, jarang dipakai.',
    );
    await fillField(tester, find.byKey(const ValueKey('product-price')), '125000');
    await fillField(
      tester,
      find.widgetWithText(TextFormField, 'Harga asli'),
      '100000',
    );
    await fillField(tester, find.byKey(const ValueKey('product-size')), 'L');
    await fillField(tester, find.byKey(const ValueKey('product-stock')), '2');

    await tapVisible(tester, find.byKey(const ValueKey('product-submit')));
    await pumpMs(tester, 300);
    expect(find.text('Harga asli tidak boleh kurang dari harga thrift'), findsOneWidget);

    await fillField(
      tester,
      find.widgetWithText(TextFormField, 'Harga asli'),
      '350000',
    );
    await tapVisible(tester, find.byKey(const ValueKey('product-submit')));
    await pumpMs(tester, 800);

    expect(find.text('Barang ditambahkan.'), findsOneWidget);
    expect(find.text('Kemeja Flanel Vintage'), findsOneWidget);

    final shellContext = tester.element(find.byType(MaterialApp));
    final items = shellContext.read<ItemsProvider>();
    expect(items.items.first.title, 'Kemeja Flanel Vintage');
    expect(items.items.first.price, 125000);
    expect(items.items.first.stock, 2);
    expect(items.items.first.imageAspectRatio, 1.0);
    expect(items.items.length, 7);
    // Let the floating SnackBar time out so it does not cover the submit
    // button near the bottom of the form while we edit.
    await drainSnackBars(tester);

    await tester.tap(find.text('Kelola'));
    await pumpMs(tester, 350);
    expect(find.text('Kelola barang'), findsOneWidget);
    expect(find.text('7 barang · Total stok 11'), findsOneWidget);
    expect(find.text('Kemeja Flanel Vintage'), findsOneWidget);
    expect(find.text('Stok 2 · Bagus · Ukuran L'), findsOneWidget);

    // Edit the new item.
    await tester.tap(find.text('Ubah').first);
    await pumpMs(tester, 700);
    expect(find.byKey(const ValueKey('product-submit')), findsOneWidget);
    expect(find.text('Simpan perubahan'), findsOneWidget);
    await fillField(
      tester,
      find.byKey(const ValueKey('product-title')),
      'Kemeja Flanel Kotak',
    );
    await fillField(tester, find.byKey(const ValueKey('product-price')), '99000');
    await tapVisible(tester, find.byKey(const ValueKey('product-submit')));
    await pumpMs(tester, 800);

    expect(find.text('Perubahan barang disimpan.'), findsOneWidget);
    expect(find.text('Kemeja Flanel Kotak'), findsOneWidget);
    expect(find.text('Rp 99.000'), findsOneWidget);
    expect(tester.element(find.byType(MaterialApp)).read<ItemsProvider>().items.first.price, 99000);

    // Delete the new item.
    await tester.tap(find.text('Hapus').first);
    await pumpMs(tester, 350);
    expect(find.text('Hapus barang?'), findsOneWidget);
    expect(
      find.textContaining('Semua percakapan dan pesan tentang barang ini juga ikut terhapus.'),
      findsOneWidget,
    );
    await tapTextButton(tester, 'Hapus');
    await pumpMs(tester, 600);

    expect(find.text('Barang dihapus.'), findsOneWidget);
    expect(find.text('Kemeja Flanel Kotak'), findsNothing);
    expect(find.text('6 barang · Total stok 9'), findsOneWidget);
    expect(tester.element(find.byType(MaterialApp)).read<ItemsProvider>().items.length, 6);
    await drainSnackBars(tester);
  });

  testWidgets('penjual membalas chat lalu menghapus percakapan', (tester) async {
    await pumpApp(tester);
    await login(tester, 'penjual@coolstuff.com');

    await tester.tap(find.text('Chat'));
    await pumpMs(tester, 350);
    expect(find.text('Pesan pembeli soal barang kamu.'), findsOneWidget);
    expect(find.text('Headphone Nirkabel Aurora'), findsOneWidget);
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.text('Boleh nego sedikit, kak?'), findsOneWidget);
    expect(tester.element(find.byType(MaterialApp)).read<ChatProvider>().totalUnread, 1);

    await tester.tap(find.text('Headphone Nirkabel Aurora'));
    await pumpMs(tester, 700);
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.text('Halo, headphone Aurora ini masih ada?'), findsOneWidget);
    expect(
      find.text('Masih ada, kak. Kondisi mulus, lengkap dengan kotak.'),
      findsOneWidget,
    );
    expect(tester.element(find.byType(MaterialApp)).read<ChatProvider>().totalUnread, 0);

    await tester.enterText(find.byKey(const ValueKey('chat-composer')), 'Bisa, nego ke 525 ribu ya.');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('chat-send')));
    await tester.pump();
    await pumpMs(tester, 600);
    expect(find.text('Bisa, nego ke 525 ribu ya.'), findsOneWidget);

    await tester.tap(find.byTooltip('Opsi percakapan'));
    await pumpMs(tester, 350);
    await tester.tap(find.text('Hapus percakapan'));
    await pumpMs(tester, 350);
    expect(find.text('Hapus percakapan?'), findsOneWidget);
    await tapTextButton(tester, 'Hapus');
    await pumpMs(tester, 700);

    expect(find.text('Percakapan dihapus.'), findsOneWidget);
    expect(find.text('Belum ada percakapan'), findsOneWidget);
    final chat = tester.element(find.byType(MaterialApp)).read<ChatProvider>();
    expect(chat.conversations, isEmpty);
    expect(chat.totalUnread, 0);
    await drainSnackBars(tester);
  });

  testWidgets('profil: keluar dari akun dan reset data demo', (tester) async {
    await pumpApp(tester);
    await login(tester, 'pembeli@coolstuff.com');

    await tester.tap(find.text('Profil'));
    await pumpMs(tester, 350);
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.text('Pembeli'), findsOneWidget);
    expect(find.text('pembeli@coolstuff.com'), findsNWidgets(2));
    expect(find.text('Aktif'), findsOneWidget);
    expect(find.text('WhatsApp'), findsNothing);
    expect(find.text('Reset data demo'), findsOneWidget);

    await tapVisible(tester, find.text('Keluar'));
    await pumpMs(tester, 350);
    expect(find.text('Keluar dari akun?'), findsOneWidget);
    await tapTextButton(tester, 'Keluar');
    await pumpMs(tester, 700);
    expect(find.byKey(const ValueKey('login-email')), findsOneWidget);
    expect(find.text('Barang preloved, dipilih satu per satu.'), findsNothing);

    // Sign in again, save a wishlist item, then reset the demo data.
    await tester.tap(find.text('pembeli@coolstuff.com'));
    await tester.pump();
    await tapVisible(tester, find.byKey(const ValueKey('login-submit')));
    await pumpMs(tester, 600);
    await tester.tap(find.byTooltip('Simpan ke wishlist').first);
    await pumpMs(tester, 600);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('coolstuff_wishlist_u1'), isNotEmpty);

    await tester.tap(find.text('Profil'));
    await pumpMs(tester, 350);
    await tapVisible(tester, find.text('Reset data demo'));
    await pumpMs(tester, 350);
    expect(find.text('Reset data demo?'), findsOneWidget);
    await tapTextButton(tester, 'Reset');
    await pumpMs(tester, 800);

    expect(find.byKey(const ValueKey('login-email')), findsOneWidget);
    expect(find.text('Data demo dikembalikan ke awal.'), findsOneWidget);
    expect(prefs.getStringList('coolstuff_wishlist_u1'), isNull);
    await drainSnackBars(tester);
  });
}
