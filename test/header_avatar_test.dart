import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapor_pak/brand_icon.dart';
import 'package:lapor_pak/main.dart';

void main() {
  testWidgets('Header avatar menampilkan ikon untuk tamu', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Center(child: HeaderProfileAvatar())),
    );
    expect(find.byType(BrandIcon), findsOneWidget);
  });

  testWidgets('Header avatar menampilkan inisial bila foto belum tersedia',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: HeaderProfileAvatar(name: 'Logica Fikru')),
    ));
    expect(find.text('LF'), findsOneWidget);
  });

  testWidgets('Header avatar memakai foto akun dalam lingkaran',
      (tester) async {
    final asset = await rootBundle.load('assets/lapor-pak-logo.webp');
    final bytes = asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: HeaderProfileAvatar(photo: bytes, name: 'Logica Fikru'),
      ),
    ));
    expect(find.byType(ClipOval), findsOneWidget);
    final photo = tester.widget<Image>(find.byType(Image));
    expect(photo.fit, BoxFit.cover);
    expect(photo.width, 42);
    expect(photo.height, 42);
    expect(find.text('LF'), findsNothing);
  });
}
