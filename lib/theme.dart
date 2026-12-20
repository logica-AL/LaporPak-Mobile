import 'package:flutter/material.dart';

import 'data.dart';
import 'brand_icon.dart';

const primary = Color(0xff800320);
const dark = Color(0xff640219);
const base = Color(0xfffcf7ef);
const soft = Color(0xfff1e5d5);
const border = Color(0xffe6d7c6);
const ink = Color(0xff2b1b1c);
const muted = Color(0xff594745);
Color statusColor(String status) => switch (status) {
  'proses' => const Color(0xffd97706),
  'diselesaikan' => const Color(0xff059669),
  _ => const Color(0xffdc2626),
};
ThemeData appTheme() => ThemeData(
  useMaterial3: true,
  fontFamily: 'Atkinson',
  scaffoldBackgroundColor: base,
  colorScheme: ColorScheme.fromSeed(
    seedColor: primary,
    primary: primary,
    surface: base,
    onSurface: ink,
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: base,
    foregroundColor: ink,
    centerTitle: true,
    surfaceTintColor: Colors.transparent,
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal:10.4,vertical:8.8),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: Color(0xffa98b80)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: Color(0xffa98b80)),
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: primary,
      foregroundColor: Colors.white,
      minimumSize: const Size(0, 44),
      shape: const StadiumBorder(),
      textStyle: const TextStyle(fontFamily:'Atkinson',fontWeight:FontWeight.w700,fontSize:14.4),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: dark,
      side: const BorderSide(color: border),
      minimumSize: const Size(0, 44),
      backgroundColor: base,
      shape: const StadiumBorder(),
    ),
  ),
);

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final double radius;
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius=12.8,
    this.color = Colors.white,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color,
      border: Border.all(color: border),
      borderRadius: BorderRadius.circular(radius),
    ),
    child: child,
  );
}

class StatusTag extends StatelessWidget {
  final String status;
  const StatusTag(this.status, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7.2, vertical: 2.56),
    decoration: BoxDecoration(
      color: switch(status){'proses'=>const Color(0xfffef3c7),'diselesaikan'=>const Color(0xffd1fae5),_=>const Color(0xfffee2e2)},
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      statuses[status] ?? status,
      style: TextStyle(
        fontSize: 11.68,
        fontWeight: FontWeight.w700,
        color: switch(status){'proses'=>const Color(0xff92400e),'diselesaikan'=>const Color(0xff065f46),_=>const Color(0xff991b1b)},
      ),
    ),
  );
}

Widget title(String s) => Text(
  s,
  style: const TextStyle(
    fontSize: 29.6,
    fontWeight: FontWeight.w700,
    letterSpacing: -.7,
  ),
);
void inform(BuildContext c, Object e) => ScaffoldMessenger.of(c).showSnackBar(
  SnackBar(content: Text(e.toString().replaceFirst('Bad state: ', ''))),
);
Future<T?> open<T>(BuildContext c, Widget w) =>
    Navigator.of(c).push<T>(MaterialPageRoute(builder: (_) => w));

// Navigation from nested pages to the existing home route; no second home stack.
final rootTabRequest=ValueNotifier<int>(-1);
void returnToRoot(BuildContext c,int tab){
 rootTabRequest.value=tab;
 Navigator.of(c).popUntil((route)=>route.isFirst);
}
class LaporNav extends StatelessWidget{
 final int selected;
 final bool floating;
 final ValueChanged<int> onTap;
 const LaporNav({super.key,required this.selected,required this.onTap,this.floating=false});
 @override Widget build(BuildContext c)=>SafeArea(top:false,child:Padding(
  padding:floating?const EdgeInsets.fromLTRB(8.8,4,8.8,7.2):EdgeInsets.zero,
  child:Container(padding:EdgeInsets.all(floating?4.32:5.6),
    decoration:BoxDecoration(color:floating?const Color(0xff451523):base,border:Border.all(color:floating?const Color(0xff5e1d31):border),
      borderRadius:BorderRadius.circular(floating?999:0),boxShadow:floating?const [BoxShadow(color:Color(0x322f1421),blurRadius:18,offset:Offset(0,4))]:null),
    child:Row(children:List.generate(4,(i)=>Expanded(child:Padding(padding:EdgeInsets.symmetric(horizontal:floating?2.56:4),
      child:InkWell(onTap:()=>onTap(i),borderRadius:BorderRadius.circular(floating?99:13.6),
        child:Container(height:floating?48:52,decoration:BoxDecoration(color:selected==i?(floating?const Color(0xfff8e8dd):soft):Colors.transparent,borderRadius:BorderRadius.circular(floating?99:13.6)),
          child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
            BrandIcon(['map','list','news','account'][i],size:22,color:selected==i?dark:floating?const Color(0xfffff5ed):muted),
            const SizedBox(height:2),Text(['Peta','Aduan','Kabar','Saya'][i],style:TextStyle(fontSize:13.12,fontWeight:FontWeight.w600,color:selected==i?dark:floating?const Color(0xfffff5ed):muted))
          ])))))))
  )
 ));
}
class PageFrame extends StatelessWidget {
 final String heading;final Widget child;
 const PageFrame(this.heading,this.child,{super.key});
 @override Widget build(BuildContext c)=>Scaffold(
   appBar:AppBar(toolbarHeight:57,centerTitle:false,titleSpacing:0,title:Row(children:[Image.asset('assets/lapor-pak-logo.webp',width:40,height:40),const SizedBox(width:8),const Text('Lapor Pak',style:TextStyle(fontSize:20,fontWeight:FontWeight.w700))])),
   body:SafeArea(child:ListView(padding:const EdgeInsets.fromLTRB(10,16,10,24),children:[
     Text(heading,style:const TextStyle(fontSize:29.6,fontWeight:FontWeight.w700,height:1.12,letterSpacing:-1.18)),gap(16),child
   ])),
   bottomNavigationBar:LaporNav(selected:3,onTap:(i)=>returnToRoot(c,i))
 );
}
Widget gap([double h=12])=>SizedBox(height:h);
Widget field(TextEditingController c,String label,{bool secret=false,int lines=1,TextInputType? type})=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
 Text(label,style:const TextStyle(fontSize:14.72,fontWeight:FontWeight.w600)),gap(6.4),
 TextField(controller:c,obscureText:secret,maxLines:lines,keyboardType:type,decoration:const InputDecoration())
]);

String statusIcon(String status)=>switch(status){'proses'=>'progress','diselesaikan'=>'check',_=>'clock'};

class CodeChip extends StatelessWidget {
 final String code;
 const CodeChip(this.code,{super.key});
 @override Widget build(BuildContext context)=>Container(
  padding:const EdgeInsets.symmetric(horizontal:8.8,vertical:4),
  decoration:BoxDecoration(color:primary,borderRadius:BorderRadius.circular(99)),
  child:Text(code,style:const TextStyle(color:base,fontSize:13.12,fontWeight:FontWeight.w600)));
}

class ProgressStrip extends StatelessWidget{
 final String status;
 const ProgressStrip({super.key,required this.status});
 @override Widget build(BuildContext context){
  final active=statuses.keys.toList().indexOf(status);
  return Padding(padding:const EdgeInsets.symmetric(vertical:10),child:LayoutBuilder(builder:(c,limits){
   final step=limits.maxWidth/3;
   return SizedBox(height:35,child:Stack(children:[
    for(int i=1;i<3;i++) Positioned(left:(i-.5)*step,top:4,width:step,child:Container(height:2,color:i<=active?primary:const Color(0xffcfb5aa))),
    Row(children:List.generate(3,(i)=>Expanded(child:Column(children:[
      Container(width:10,height:10,decoration:BoxDecoration(color:i<=active?primary:base,shape:BoxShape.circle,border:Border.all(color:i<=active?primary:const Color(0xff96766b),width:2))),
      gap(6),Text(['Dilaporkan','Ditangani','Selesai'][i],style:TextStyle(fontSize:12.16,color:i==active?dark:muted,fontWeight:i==active?FontWeight.w700:FontWeight.w400))
    ]))))
   ]));
  }));
 }
}

class JournalAction extends StatelessWidget{
 final String label; final VoidCallback onTap;
 const JournalAction(this.label,{super.key,required this.onTap});
 @override Widget build(BuildContext c)=>FilledButton(onPressed:onTap,style:FilledButton.styleFrom(shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(10)),padding:const EdgeInsets.symmetric(horizontal:13.6,vertical:9.28)),child:Row(children:[Expanded(child:Text(label)),const BrandIcon('arrow',size:19,color:base)]));
}
