import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapor_pak/data.dart';
import 'package:lapor_pak/main.dart';
import 'package:lapor_pak/theme.dart';
import 'package:lapor_pak/account_pages.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<void> viewport(WidgetTester t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
  }
  testWidgets('Aduan: masthead, filter, featured card', (t) async {
    if (configured) return;
    await viewport(t);
    final data = await repo.publicData();
    await t.pumpWidget(MaterialApp(theme:appTheme(),home:Scaffold(body:PublicScreen(
      mode:1,reports:data.$1,entries:data.$2,onAccount:(){},onReport:(){},onDetail:(_){},onTab:(_){},onRefresh:()async{},
    ))));
    await t.pumpAndSettle();
    expect(find.text('Daftar aduan'),findsOneWidget);
    expect(find.text('Filter'),findsOneWidget);
    expect(find.text('Buka jurnal'),findsOneWidget);
    expect(t.takeException(),isNull);
  });
  testWidgets('Kabar: header and update layout', (t) async {
    if (configured) return;
    await viewport(t);
    final data=await repo.publicData();
    await t.pumpWidget(MaterialApp(theme:appTheme(),home:Scaffold(body:PublicScreen(
      mode:2,reports:data.$1,entries:data.$2,onAccount:(){},onReport:(){},onDetail:(_){},onTab:(_){},onRefresh:()async{},
    ))));
    await t.pumpAndSettle();
    expect(find.text('Kabar terbaru'),findsOneWidget);
    expect(find.text('9 pembaruan'),findsOneWidget);
    expect(t.takeException(),isNull);
  });
  testWidgets('Saya: guest identity and actions', (t) async {
    if(configured)return;
    await viewport(t);
    await t.pumpWidget(MaterialApp(theme:appTheme(),home:Scaffold(body:AccountHome(profile:null,onChanged:()async{},reports:const [],entries:const []))));
    await t.pumpAndSettle();
    expect(find.text('Selamat datang'),findsOneWidget);
    expect(find.text('Daftar akun warga'),findsOneWidget);
    expect(find.text('Bantuan & FAQ'),findsOneWidget);
    expect(t.takeException(),isNull);
  });
}
