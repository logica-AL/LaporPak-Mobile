import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapor_pak/theme.dart';

void main(){
  testWidgets('Navigasi memiliki empat tujuan dan merespons tap',(tester)async{
    var selected=0;
    await tester.pumpWidget(MaterialApp(theme:appTheme(),home:Scaffold(bottomNavigationBar:LaporNav(selected:0,floating:true,onTap:(v)=>selected=v))));
    await tester.pumpAndSettle();
    expect(find.text('Peta'),findsOneWidget);
    expect(find.text('Aduan'),findsOneWidget);
    expect(find.text('Kabar'),findsOneWidget);
    expect(find.text('Saya'),findsOneWidget);
    await tester.tap(find.text('Kabar'));
    expect(selected,2);
  });
}
