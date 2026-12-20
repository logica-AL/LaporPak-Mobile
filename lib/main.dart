import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';

import 'data.dart';
import 'brand_icon.dart';
import 'theme.dart';
import 'report_pages.dart';
import 'account_pages.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (configured) await Supabase.initialize(url: url, publishableKey: key);
  runApp(const LaporPak());
}

class LaporPak extends StatelessWidget {
  const LaporPak({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Lapor Pak',
    debugShowCheckedModeBanner: false,
    theme: appTheme(),
    home: const Splash(),
  );
}

class Splash extends StatefulWidget {
  const Splash({super.key});
  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> {
  static const splashBackground = Color(0xff541114);
  VideoPlayerController? video;
  Timer? timer;
  bool done = false;

  @override
  void initState() {
    super.initState();
    // Fall back to the app if a device cannot load the video.
    timer = Timer(const Duration(seconds: 15), finish);
    play();
  }

  Future<void> play() async {
    try {
      final controller = VideoPlayerController.asset(
        'assets/lapor-pak-splash.mp4',
      );
      video = controller;
      await controller.initialize();
      if (!mounted || done) return;
      await controller.setVolume(0);
      if (!mounted || done) return;
      controller.addListener(() {
        final value = controller.value;
        if (value.isInitialized &&
            value.duration > Duration.zero &&
            value.position >= value.duration) {
          finish();
        }
      });
      timer?.cancel();
      timer = Timer(controller.value.duration + const Duration(seconds: 3), finish);
      setState(() {});
      await controller.play();
    } catch (_) {
      if (mounted) finish();
    }
  }

  void finish() {
    if (!mounted || done) return;
    done = true;
    timer?.cancel();
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (_, animation, secondaryAnimation) => const Home(),
        transitionDuration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 550),
        transitionsBuilder: (_, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: animation.drive(CurveTween(curve: Curves.easeInOutCubic)),
            child: child,
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    timer?.cancel();
    video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = video;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: splashBackground,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: splashBackground,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (controller != null && controller.value.isInitialized)
              ClipRect(
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: controller.value.size.width,
                    height: controller.value.size.height,
                    child: VideoPlayer(controller),
                  ),
                ),
              )
            else
              Center(
                child: Image.asset(
                  'assets/lapor-pak-logo.webp',
                  width: 150,
                  fit: BoxFit.contain,
                ),
              ),
            SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Align(
                alignment: Alignment.bottomRight,
                child: TextButton(
                  onPressed: finish,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: const Color(0x55000000),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  ),
                  child: const Text('Lewati'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;
  List<RowData> reports = [], entries = [];
  RowData? profile;
  Uint8List? avatarBytes;
  int profileRevision = 0;
  bool loading = true;
  String? error;
  StreamSubscription? auth;
  @override
  void initState() {
    super.initState();
    rootTabRequest.addListener(handleRootTab);
    refresh();
    if (configured) {
      auth = repo.db.auth.onAuthStateChange.listen((_) => refreshProfile());
    }
  }

  @override
  void dispose() {
    auth?.cancel();
    rootTabRequest.removeListener(handleRootTab);
    super.dispose();
  }

  void handleRootTab(){
    final requested=rootTabRequest.value;
    if(requested>=0&&requested<4&&mounted){setState(()=>tab=requested);rootTabRequest.value=-1;}
  }

  Future<void> refreshProfile() async {
    if (!mounted) return;
    final revision = ++profileRevision;
    final userId = repo.user?.id;
    if (userId == null || profile?['id'] != userId) {
      setState(() {
        profile = null;
        avatarBytes = null;
      });
    }
    if (userId == null) return;

    bool isCurrent() =>
        mounted && revision == profileRevision && repo.user?.id == userId;

    try {
      final p = await repo.profile();
      if (!isCurrent()) return;
      final active = p?['account_state'] == 'active';
      setState(() {
        profile = p;
        if (!active) avatarBytes = null;
      });
      if (!active) return;
      final photo = await repo.avatar();
      if (!isCurrent()) return;
      setState(() => avatarBytes = photo);
    } catch (_) {
      if (!isCurrent()) return;
      setState(() {
        profile = null;
        avatarBytes = null;
      });
    }
  }

  Future<void> refresh() async {
    final profileRefresh = refreshProfile();
    try {
      final data = await repo.publicData();
      if (mounted) {
        setState(() {
          reports = data.$1;
          entries = data.$2;
          loading = false;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = e.toString();
          loading = false;
        });
      }
    }
    await profileRefresh;
  }

  Future<void> startReport() async {
    if (!configured) {
      inform(context, 'Mode pratinjau. Sambungkan Supabase untuk melapor.');
      return;
    }
    if (repo.user == null) {
      await open(context, const LoginPage());
      await refreshProfile();
    }
    if (!mounted) return;
    if (profile?['role'] != 'masyarakat' ||
        profile?['account_state'] != 'active') {
      inform(context, 'Akun masyarakat aktif diperlukan.');
      return;
    }
    await open(context, const ReportForm());
    await refresh();
  }

  void detail(RowData report) async {
    await open(
      context,
      ReportDetail(
        report: report,
        entries: entries.where((e) => e['report_id'] == report['id']).toList(),
        profile: profile,
        origin:tab,
      ),
    );
    await refresh();
  }

  @override
  Widget build(BuildContext context) {
    final public = tab < 3;
    return Scaffold(
      appBar:public?null:AppBar(toolbarHeight:57,automaticallyImplyLeading:false,centerTitle:false,title:InkWell(onTap:()=>setState(()=>tab=0),child:Row(children:[Image.asset('assets/lapor-pak-logo.webp',width:44,height:44),const SizedBox(width:8),const Text('Lapor Pak',style:TextStyle(fontSize:20,fontWeight:FontWeight.w700))]))),
      body: SafeArea(
        child: public && loading
            ? const Center(child: CircularProgressIndicator())
            : public && error != null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Aduan belum dapat dimuat'),
                    TextButton(
                      onPressed: refresh,
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              )
            : tab == 3
            ? AccountHome(
                profile: profile,
                avatarBytes: avatarBytes,
                onChanged: refresh,
                reports: reports,
                entries: entries,
              )
            : PublicScreen(
                key: ValueKey(tab),
                mode: tab,
                reports: reports,
                entries: entries,
                onDetail: detail,
                onReport: startReport,
                onAccount: () => setState(() => tab = 3),
                onTab: (i) => setState(() => tab = i),
                staff: profile?['role'] == 'pemerintah',
                avatarBytes: avatarBytes,
                accountName: profile?['account_state'] == 'active'
                    ? txt(profile!, 'nama_tampilan')
                    : '',
                onRefresh: refresh,
              ),
      ),
      bottomNavigationBar:LaporNav(selected:tab,floating:public,onTap:(i)=>setState(()=>tab=i)),
    );
  }
}

class PublicScreen extends StatefulWidget {
  final int mode;
  final List<RowData> reports, entries;
  final ValueChanged<RowData> onDetail;
  final VoidCallback onReport, onAccount;
  final ValueChanged<int> onTab;
  final Future<void> Function() onRefresh;
  final bool staff;
  final Uint8List? avatarBytes;
  final String accountName;
  const PublicScreen({
    super.key, required this.mode, required this.reports, required this.entries,
    required this.onDetail, required this.onReport, required this.onAccount,
    required this.onRefresh, required this.onTab, this.staff = false,
    this.avatarBytes, this.accountName = '',
  });
  @override
  State<PublicScreen> createState() => _PublicScreenState();
}

class HeaderProfileAvatar extends StatelessWidget {
  final Uint8List? photo;
  final String name;
  const HeaderProfileAvatar({super.key, this.photo, this.name = ''});

  @override
  Widget build(BuildContext context) {
    final words = name.trim().split(RegExp(r'\s+')).where((word) => word.isNotEmpty);
    final initials = words.take(2).map((word) =>
        String.fromCharCode(word.runes.first).toUpperCase()).join();
    final fallback = initials.isEmpty
        ? const BrandIcon('account', size: 19, color: dark)
        : Text(initials, style: const TextStyle(
            color: dark, fontSize: 14, fontWeight: FontWeight.w700));
    final bytes = photo;
    if (bytes == null || bytes.isEmpty) return fallback;
    return ClipOval(
      child: Image.memory(
        bytes,
        width: 42,
        height: 42,
        fit: BoxFit.cover,
        errorBuilder: (_, error, stackTrace) =>
            SizedBox(width: 42, height: 42, child: Center(child: fallback)),
      ),
    );
  }
}

class _PublicScreenState extends State<PublicScreen> {
  final search = TextEditingController();
  String query = '', category = '', status = '', sort = '';
  bool filters = false;
  int offset = 0;
  RowData? selected;
  final mapController = MapController();
  static const mapLabels = {'belum_ada_tindakan':'Menunggu','proses':'Proses','diselesaikan':'Selesai'};
  List<RowData> get matching => widget.reports.where((r) =>
    (category.isEmpty || r['category'] == category) &&
    [r['title'],r['location'],r['code'],r['category']].join(' ').toLowerCase().contains(query.toLowerCase())).toList();
  List<RowData> get filtered => matching.where((r)=>status.isEmpty || r['status']==status).toList();
  @override void dispose(){search.dispose();mapController.dispose();super.dispose();}
  void reset(){setState((){search.clear();query='';category='';status='';sort='';offset=0;});}
  void select(RowData r){
    setState(()=>selected=r);
    try{mapController.move(LatLng((r['latitude'] as num).toDouble(),(r['longitude'] as num).toDouble()),mapController.camera.zoom);}catch(_){}
  }
  Widget round(String icon,VoidCallback action,{String? description})=>Semantics(
    button:true,label:description,
    child:InkWell(onTap:action,borderRadius:BorderRadius.circular(99),child:Container(
      width:44,height:44,alignment:Alignment.center,
      decoration:BoxDecoration(color:const Color(0xfffffaf5),border:Border.all(color:border),shape:BoxShape.circle),
      child: icon == 'account'
          ? HeaderProfileAvatar(
              photo: widget.avatarBytes,
              name: widget.accountName,
            )
          : BrandIcon(icon,size:19,color:dark))));
  Widget selector(String name,String current,Map<String,String> options,ValueChanged<String> change)=>DropdownButtonFormField<String>(
    key:ValueKey('$name-$current'),initialValue:current,isExpanded:true,
    decoration:InputDecoration(labelText:name,contentPadding:const EdgeInsets.symmetric(horizontal:8,vertical:9)),
    items:options.entries.map((e)=>DropdownMenuItem(value:e.key,child:Text(e.value,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:13)))).toList(),
    onChanged:(v){if(v!=null)change(v);});
  RowData? latest(RowData r){
    final found=widget.entries.where((e)=>e['report_id']==r['id']).toList()
      ..sort((a,b)=>txt(b,'created_at').compareTo(txt(a,'created_at')));
    return found.isEmpty?null:found.first;
  }
  String created(RowData r){
    final found=widget.entries.where((e)=>e['report_id']==r['id']&&e['type']=='laporan_awal').toList();
    return found.isEmpty?'':txt(found.first,'created_at');
  }
  @override Widget build(BuildContext context){
    final map=widget.mode==0,news=widget.mode==2;
    final items=filtered;
    if(!map&&!news){
      items.sort((a,b){
        if(sort=='warga'){final d=((b['residents'] as num?)??0).compareTo((a['residents'] as num?)??0);if(d!=0)return d;}
        final d=created(b).compareTo(created(a));return d!=0?d:txt(b,'code').compareTo(txt(a,'code'));
      });
    }
    final feed=widget.entries.where((e)=>items.any((r)=>r['id']==e['report_id'])).toList()
      ..sort((a,b)=>txt(b,'created_at').compareTo(txt(a,'created_at')));
    final total=news?feed.length:items.length;
    final start=offset.clamp(0,total==0?0:((total-1)~/8)*8).toInt();
    final end=(start+8).clamp(0,total).toInt();
    final width=MediaQuery.sizeOf(context).width;
    final filterCount=(category.isEmpty?0:1)+(status.isEmpty?0:1)+(sort.isEmpty?0:1);
    final headingSize=(width*.05).clamp(20.48,28.8).toDouble();
    final selectedRows=selected==null?<RowData>[]:items.where((r)=>r['id']==selected!['id']).toList();
    final currentSelected=selectedRows.isEmpty?null:selectedRows.first;
    return RefreshIndicator(onRefresh:widget.onRefresh,child:ListView(
      physics:const AlwaysScrollableScrollPhysics(),
      padding:const EdgeInsets.fromLTRB(12,14.4,12,18),
      children:[
        if(map) Row(children:[
          round('list',()=>widget.onTab(1),description:'Buka Daftar Aduan'),
          Expanded(child:Text('Peta',textAlign:TextAlign.center,style:TextStyle(fontSize:headingSize,fontWeight:FontWeight.w700,letterSpacing:-.7))),
          round('account',widget.onAccount,description:'Saya'),
        ]) else Container(
          padding:const EdgeInsets.symmetric(horizontal:8.8,vertical:6.1),
          decoration:BoxDecoration(color:const Color(0xfffffaf4),border:Border.all(color:border),borderRadius:BorderRadius.circular(27.2)),
          child:Row(children:[
            round('account',widget.onAccount,description:'Saya'),const SizedBox(width:8.8),
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text(news?'Kabar terbaru':'Daftar aduan',style:TextStyle(fontSize:headingSize,fontWeight:FontWeight.w700,letterSpacing:-.7,height:1.15)),
              InkWell(onTap:()=>widget.onTab(0),child:const Text('Surabaya',style:TextStyle(fontSize:13.92,color:muted))),
            ])),
            TextButton(onPressed:()=>widget.onTab(news?1:2),style:TextButton.styleFrom(foregroundColor:dark,minimumSize:const Size(0,44),padding:const EdgeInsets.symmetric(horizontal:8)),child:Row(mainAxisSize:MainAxisSize.min,children:[
              BrandIcon(news?'list':'news',size:19,color:dark),const SizedBox(width:4),Text(news?'Aduan':'Kabar',style:const TextStyle(fontSize:13.28,fontWeight:FontWeight.w700))])),
          ])),
        gap(map?12:10.4),
        if(map)...[
          SizedBox(height:(MediaQuery.sizeOf(context).height*.43).clamp(255,540).toDouble(),child:CityMap(reports:items,controller:mapController,onSelect:select,autoFit:true,selectedId:currentSelected==null?null:txt(currentSelected,'id'))),
          if(!widget.staff) Transform.translate(offset:const Offset(0,-10.4),child:Center(child:Container(
            padding:const EdgeInsets.all(3),decoration:BoxDecoration(color:base,borderRadius:BorderRadius.circular(99),boxShadow:const [BoxShadow(color:Color(0x22461521),blurRadius:10,offset:Offset(0,3))]),
            child:FilledButton(onPressed:widget.onReport,style:FilledButton.styleFrom(minimumSize:const Size(0,42),padding:const EdgeInsets.symmetric(horizontal:16)),child:const Row(mainAxisSize:MainAxisSize.min,children:[BrandIcon('plus',size:17,color:base),SizedBox(width:5.4),Text('Tambah laporan',style:TextStyle(fontSize:14.24,fontWeight:FontWeight.w700))]))))),
          Center(child:Text('Surabaya',style:TextStyle(fontSize:(width*.055).clamp(22.4,32.8).toDouble(),fontWeight:FontWeight.w700,height:1.12,letterSpacing:-.5))),
          gap(2.4),Row(mainAxisAlignment:MainAxisAlignment.center,children:[const BrandIcon('pin',size:15,color:muted),const SizedBox(width:4),Text('${items.length} dari ${widget.reports.length} laporan',style:const TextStyle(fontSize:13.92,color:muted))]),
          gap(10.4),
          Row(children:mapLabels.entries.map((s)=>Expanded(child:Padding(padding:const EdgeInsets.symmetric(horizontal:3.7),child:InkWell(
            onTap:()=>setState((){status=status==s.key?'':s.key;offset=0;}),
            borderRadius:BorderRadius.circular(16.64),child:Container(
              constraints:const BoxConstraints(minHeight:72),alignment:Alignment.center,padding:const EdgeInsets.symmetric(vertical:5.76,horizontal:4),
              decoration:BoxDecoration(color:status==s.key?const Color(0xfff4e3da):const Color(0xfffffaf3),border:Border.all(color:status==s.key?const Color(0xffa55a72):border),borderRadius:BorderRadius.circular(16.64)),
              child:Column(mainAxisSize:MainAxisSize.min,children:[
                Text('${matching.where((r)=>r['status']==s.key).length}',style:const TextStyle(fontSize:22.08,height:1,fontWeight:FontWeight.w700)),
                gap(4),Text(s.value,style:TextStyle(fontSize:13.44,fontWeight:FontWeight.w600,color:s.key=='belum_ada_tindakan'?const Color(0xffa62337):s.key=='proses'?const Color(0xff176240):ink))
              ])))))).toList()),
          gap(11.2),
        ],
        Container(
          padding:map?EdgeInsets.zero:const EdgeInsets.all(3.5),
          decoration:map?null:BoxDecoration(color:const Color(0xfffffaf4),border:Border.all(color:border),borderRadius:BorderRadius.circular(19.2)),
          child:Row(children:[
            Expanded(child:TextField(controller:search,onChanged:(v)=>setState((){query=v;offset=0;}),style:const TextStyle(fontSize:16),decoration:InputDecoration(
              hintText:'Cari laporan atau lokasi',prefixIcon:const Padding(padding:EdgeInsets.all(13),child:BrandIcon('search',size:19,color:muted)),
              suffixIcon:query.isEmpty?null:IconButton(onPressed:()=>setState((){search.clear();query='';offset=0;}),icon:const BrandIcon('close',size:16,color:dark)),
              filled:true,fillColor:map?const Color(0xfffffaf4):Colors.transparent,isDense:true,
              border:map?OutlineInputBorder(borderRadius:BorderRadius.circular(15),borderSide:const BorderSide(color:border)):InputBorder.none,
              enabledBorder:map?OutlineInputBorder(borderRadius:BorderRadius.circular(15),borderSide:const BorderSide(color:border)):InputBorder.none,
              contentPadding:const EdgeInsets.symmetric(vertical:13,horizontal:6)
            ))),
            const SizedBox(width:6),
            TextButton(onPressed:()=>setState(()=>filters=!filters),style:TextButton.styleFrom(
              backgroundColor:filters?dark:const Color(0xfff4e7db),foregroundColor:filters?base:dark,minimumSize:Size(0,map?48:44),padding:const EdgeInsets.symmetric(horizontal:9),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14))),
              child:Row(mainAxisSize:MainAxisSize.min,children:[BrandIcon('filter',size:18,color:filters?base:dark),const SizedBox(width:5),
                Text(map&&filterCount>0?'Filter aktif':'Filter',style:const TextStyle(fontSize:13,fontWeight:FontWeight.w700)),
                if(!map&&filterCount>0)...[const SizedBox(width:4),CircleAvatar(radius:9,backgroundColor:primary,child:Text('$filterCount',style:const TextStyle(color:base,fontSize:10)))]]))
          ])),
        if(filters)...[
          gap(7),Panel(color:const Color(0xfffffaf4),padding:const EdgeInsets.all(10),child:Column(children:[
            Row(children:[
              Expanded(child:selector('Kategori',category,{'':'Semua kategori','Jalan':'Jalan','Fasilitas Umum':'Fasilitas Umum','Lainnya':'Lainnya'},(v)=>setState((){category=v;offset=0;}))),
              const SizedBox(width:8),
              Expanded(child:selector('Status',status,{'':'Semua status',...statuses},(v)=>setState((){status=v;offset=0;}))),
            ]),
            if(!map&&!news)...[gap(8),selector('Urutan',sort,{'':'Terbaru','warga':'Warga terbanyak'},(v)=>setState((){sort=v;offset=0;}))],
            Row(children:[if(filterCount>0||query.isNotEmpty)TextButton(onPressed:reset,child:const Text('Atur ulang')),const Spacer(),FilledButton(onPressed:()=>setState(()=>filters=false),child:Text('Lihat $total hasil'))])
          ]))
        ],
        gap(10),
        if(map)...[
          if(currentSelected!=null)...[
            Panel(color:const Color(0xfffffaf5),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
              Row(children:[Text(txt(currentSelected,'code'),style:const TextStyle(fontSize:12,color:muted)),const SizedBox(width:8),Expanded(child:Wrap(children:[StatusTag(txt(currentSelected,'status'))])),IconButton(onPressed:()=>setState(()=>selected=null),icon:const BrandIcon('close',size:18,color:dark))]),
              Text(txt(currentSelected,'title'),style:const TextStyle(fontWeight:FontWeight.w800,fontSize:21)),
              gap(4),Text(txt(currentSelected,'location'),style:const TextStyle(color:muted,fontSize:14)),gap(),
              ProgressStrip(status:txt(currentSelected,'status')),gap(),
              FilledButton(onPressed:()=>widget.onDetail(currentSelected),child:const Text('Buka jurnal laporan →'))
            ])),gap(8)
          ],
          Panel(color:const Color(0xfffffbf7),padding:const EdgeInsets.fromLTRB(10.4,8,10.4,8),child:Column(children:[
            Row(children:[Expanded(child:Text('${items.length} laporan di peta',style:const TextStyle(fontSize:16.64,fontWeight:FontWeight.w700))),if(items.isNotEmpty)TextButton(onPressed:()=>widget.onTab(1),child:const Text('Lihat daftar →',style:TextStyle(fontSize:12.16,color:dark)))]),
            if(items.isEmpty)const Align(alignment:Alignment.centerLeft,child:Text('Belum ada laporan untuk ditampilkan.',style:TextStyle(color:muted,fontSize:13))),
            ...items.take(5).map((r)=>Column(children:[const Divider(height:1),InkWell(onTap:()=>select(r),borderRadius:BorderRadius.circular(10),child:Container(
              color:currentSelected?['id']==r['id']?const Color(0xfff5e8df):Colors.transparent,
              constraints:const BoxConstraints(minHeight:49),padding:const EdgeInsets.symmetric(vertical:5.6,horizontal:4),
              child:Row(children:[Container(width:30,height:30,decoration:BoxDecoration(color:const Color(0xfff1e1d7),borderRadius:BorderRadius.circular(8.8)),alignment:Alignment.center,child:BrandIcon(statusIcon(txt(r,'status')),size:15,color:dark)),
                const SizedBox(width:8),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(txt(r,'title'),style:const TextStyle(fontSize:13.76,fontWeight:FontWeight.w700,height:1.28)),Text('${r['location']} · ${statuses[r['status']]}',style:const TextStyle(fontSize:11.68,color:muted,height:1.28))])),const BrandIcon('chevron',size:15,color:muted)]))) ]))
          ]))
        ]else...[
          SizedBox(height:44,child:Align(alignment:Alignment.centerLeft,child:Text('$total ${news?'pembaruan':'aduan'}',style:TextStyle(fontSize:(width*.04).clamp(16.64,20.8).toDouble(),fontWeight:FontWeight.w700,letterSpacing:-.5)))),
          if(total==0)Panel(child:Text(query.isNotEmpty||filterCount>0?'Tidak ada hasil yang cocok':'Belum ada ${news?'kabar terbaru':'laporan untuk ditampilkan'}')),
          for(int i=start;i<end;i++)...[
            if(news&&(i==start||dayKey(feed[i])!=dayKey(feed[i-1]))) Padding(padding:const EdgeInsets.only(bottom:6,top:3),child:Row(children:[Text(dayKey(feed[i]),style:const TextStyle(fontSize:12,color:muted,fontWeight:FontWeight.w600)),const SizedBox(width:8),const Expanded(child:Divider())])),
            Padding(padding:const EdgeInsets.only(bottom:8.8),child:news
              ? ActivityCard(report:items.firstWhere((r)=>r['id']==feed[i]['report_id']),entry:feed[i],news:true,featured:i==0,onTap:()=>widget.onDetail(items.firstWhere((r)=>r['id']==feed[i]['report_id'])))
              : ActivityCard(report:items[i],entry:latest(items[i]),featured:i==0,onTap:()=>widget.onDetail(items[i]))),
          ],
          if(total>8)Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
            OutlinedButton(onPressed:start==0?null:()=>setState(()=>offset=start-8),child:const Text('Sebelumnya',style:TextStyle(fontSize:12))),
            Text('${start+1}–$end dari $total',style:const TextStyle(fontSize:11,color:muted)),
            OutlinedButton(onPressed:end>=total?null:()=>setState(()=>offset=start+8),child:const Text('Berikutnya',style:TextStyle(fontSize:12)))
          ])
        ],
      ]));
  }
}

String dayKey(RowData e){
  final d=DateTime.tryParse(txt(e,'created_at'))?.toUtc().add(const Duration(hours:7));
  if(d==null)return '';
  const months=['Januari','Februari','Maret','April','Mei','Juni','Juli','Agustus','September','Oktober','November','Desember'];
  return '${d.day} ${months[d.month-1]} ${d.year}';
}

class ActivityCard extends StatelessWidget{
  final RowData report;final RowData? entry;final bool featured,news;final VoidCallback onTap;
  const ActivityCard({super.key,required this.report,this.entry,this.featured=false,this.news=false,required this.onTap});
  @override Widget build(BuildContext context){
    final w=MediaQuery.sizeOf(context).width;
    final thumb=featured?null:(news?(w*.15).clamp(52,74.4).toDouble():(w*.24).clamp(68,113.6).toDouble());
    final photo=EvidencePreview(report:report,entry:entry,width:thumb,height:thumb==null?null:thumb/1.05,radius:featured&&news?0:featured?16:news?11.5:17.9);
    final copy=Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
      if(news) Text(entryLabels[entry?['type']]??'',style:const TextStyle(fontWeight:FontWeight.w700,color:dark,fontSize:12.32))
      else Wrap(spacing:5.6,runSpacing:2,children:[StatusTag(txt(report,'status')),Text(txt(report,'code'),style:const TextStyle(fontSize:10.72,color:muted,fontWeight:FontWeight.w600))]),
      gap(4),
      Text(txt(report,'title'),style:TextStyle(fontSize:featured?(w*.05).clamp(news?19.04:19.68,news?28:30.72).toDouble():(w*.046).clamp(16.48,21.6).toDouble(),fontWeight:FontWeight.w700,height:1.16,letterSpacing:-.45)),
      gap(3),
      if(news)...[
        Text(txt(entry??{},'note'),maxLines:featured?5:2,overflow:TextOverflow.ellipsis,style:const TextStyle(color:muted,fontSize:14.88,height:1.35)),
        gap(5.6),Wrap(spacing:8,children:[Text(txt(entry??{},'author'),style:const TextStyle(color:muted,fontSize:11.2)),Text(displayDate(txt(entry??{},'created_at')),style:const TextStyle(color:muted,fontSize:11.2))]),
      ]else...[
        Row(crossAxisAlignment:CrossAxisAlignment.start,children:[const BrandIcon('pin',size:13,color:muted),const SizedBox(width:2.4),Expanded(child:Text(txt(report,'location'),style:const TextStyle(color:muted,fontSize:14.56,height:1.25)))]),
        gap(3),Text('${report['category']} · ${report['residents']??0} warga',style:const TextStyle(color:muted,fontSize:12.96)),
        if(featured)...[gap(11.2),Container(padding:const EdgeInsets.symmetric(horizontal:9.6,vertical:10),decoration:BoxDecoration(color:primary,borderRadius:BorderRadius.circular(99)),child:const Row(mainAxisSize:MainAxisSize.min,children:[Text('Buka jurnal',style:TextStyle(fontSize:12.8,color:base,fontWeight:FontWeight.w700)),SizedBox(width:4),BrandIcon('arrow',size:15,color:base)]))]
      ],
    ]);
    final arrow=Container(width:featured?34:28,height:featured?34:28,alignment:Alignment.center,decoration:BoxDecoration(color:featured?primary:const Color(0xfff1e0d4),shape:BoxShape.circle),child:BrandIcon('arrow',size:16,color:featured?base:dark));
    return InkWell(onTap:onTap,borderRadius:BorderRadius.circular(featured?21.44:15.2),child:Container(
      clipBehavior:Clip.antiAlias,decoration:BoxDecoration(color:featured?const Color(0xfffffaf3):const Color(0xfffffbf7),border:Border.all(color:border),borderRadius:BorderRadius.circular(featured?21.44:15.2)),
      child:featured&&news?Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        AspectRatio(aspectRatio:2.1,child:photo),
        Padding(padding:const EdgeInsets.fromLTRB(14.7,12.8,12,13.6),child:Row(crossAxisAlignment:CrossAxisAlignment.end,children:[Expanded(child:copy),const SizedBox(width:8),arrow]))
      ]):featured?Padding(padding:const EdgeInsets.all(8.8),child:IntrinsicHeight(child:Row(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Expanded(flex:104,child:Padding(padding:const EdgeInsets.all(4),child:Align(alignment:Alignment.centerLeft,child:copy))),
        const SizedBox(width:8.8),Expanded(flex:96,child:ConstrainedBox(constraints:const BoxConstraints(minHeight:176),child:photo))
      ]))):Padding(padding:EdgeInsets.all(news?8:8.8),child:Row(children:[photo,const SizedBox(width:8),Expanded(child:copy),const SizedBox(width:7),arrow]))
    ));
  }
}

class CityMap extends StatefulWidget {
  final List<RowData> reports;
  final ValueChanged<RowData>? onSelect;
  final MapController? controller;
  final ValueChanged<LatLng>? onMove;
  final LatLng center;
  final double zoom;
  final bool autoFit;
  final String? selectedId;
  const CityMap({super.key,this.reports=const [],this.onSelect,this.controller,this.onMove,this.center=const LatLng(-7.2756,112.755),this.zoom=13,this.autoFit=false,this.selectedId});
  @override State<CityMap> createState()=>_CityMapState();
}
class _CityMapState extends State<CityMap>{
  late final MapController controller=widget.controller??MapController();
  bool ready=false;
  List<LatLng> get points=>widget.reports.map((r)=>LatLng((r['latitude'] as num).toDouble(),(r['longitude'] as num).toDouble())).toList();
  void fit(){
    if(!ready)return;
    try{
      final ps=points;
      if(ps.isEmpty){controller.move(widget.center,widget.zoom);}
      else if(ps.length==1){controller.move(ps.first,15);}
      else{controller.fitCamera(CameraFit.bounds(bounds:LatLngBounds.fromPoints(ps),padding:const EdgeInsets.all(45),maxZoom:15));}
    }catch(_){}
  }
  @override void didUpdateWidget(covariant CityMap oldWidget){
    super.didUpdateWidget(oldWidget);
    if(widget.autoFit&&oldWidget.reports.map((r)=>r['id']).join(',')!=widget.reports.map((r)=>r['id']).join(',')){
      WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)fit();});
    }
  }
  @override void dispose(){if(widget.controller==null)controller.dispose();super.dispose();}
  void zoom(double delta){if(ready){try{controller.move(controller.camera.center,(controller.camera.zoom+delta).clamp(3,19).toDouble());}catch(_){}}}
  Widget control(String label,Widget icon,VoidCallback callback)=>Semantics(label:label,button:true,child:InkWell(onTap:callback,child:Container(width:34,height:34,alignment:Alignment.center,decoration:BoxDecoration(color:const Color(0xfffffaf5),border:Border.all(color:const Color(0xffd8c5b7))),child:icon)));
  @override Widget build(BuildContext context)=>ClipRRect(
    borderRadius:BorderRadius.circular(widget.autoFit?(MediaQuery.sizeOf(context).width*.07).clamp(25.6,42.4).toDouble():13),
    child:Stack(children:[
      FlutterMap(mapController:controller,options:MapOptions(
        initialCenter:widget.center,initialZoom:widget.zoom,minZoom:3,maxZoom:19,
        onMapReady:(){ready=true;if(widget.autoFit)WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)fit();});},
        onPositionChanged:(camera,_)=>widget.onMove?.call(camera.center),
      ),children:[
        TileLayer(urlTemplate:'https://tile.openstreetmap.org/{z}/{x}/{y}.png',userAgentPackageName:'id.laporpak.mobile'),
        MarkerLayer(markers:widget.reports.map((r)=>Marker(
          point:LatLng((r['latitude'] as num).toDouble(),(r['longitude'] as num).toDouble()),width:44,height:44,
          child:Semantics(button:true,label:'${r['code']} · ${r['title']} · ${statuses[r['status']]}',child:GestureDetector(onTap:()=>widget.onSelect?.call(r),child:Center(child:Container(
            width:30,height:30,alignment:Alignment.center,decoration:BoxDecoration(color:dark,shape:BoxShape.circle,border:Border.all(color:base,width:2),
              boxShadow:[if(widget.selectedId==r['id'])const BoxShadow(color:Color(0x70d34c60),spreadRadius:6),const BoxShadow(color:Color(0x662b1b1c),blurRadius:6,offset:Offset(0,2))]),
            child:Container(width:12,height:12,decoration:BoxDecoration(color:statusColor(txt(r,'status')),shape:BoxShape.circle,border:Border.all(color:base)))
          ))))
        )).toList()),
        SimpleAttributionLayer.singleLink(text:'© OpenStreetMap contributors',textStyle:const TextStyle(fontSize:10)),
      ]),
      Positioned(top:10,left:10,child:ClipRRect(borderRadius:BorderRadius.circular(4),child:Column(children:[
        control('Perbesar peta',const Text('+',style:TextStyle(fontSize:25,fontWeight:FontWeight.w700,color:ink)),()=>zoom(1)),
        control('Perkecil peta',const Text('−',style:TextStyle(fontSize:25,fontWeight:FontWeight.w700,color:ink)),()=>zoom(-1))
      ]))),
      if(widget.autoFit)Positioned(bottom:30,right:10,child:InkWell(onTap:fit,borderRadius:BorderRadius.circular(99),child:Container(
        width:44,height:44,alignment:Alignment.center,decoration:BoxDecoration(color:const Color(0xfffffaf5),shape:BoxShape.circle,border:Border.all(color:border)),child:const BrandIcon('locate',size:18,color:dark)))),
    ])
  );
}

class ReportCard extends StatelessWidget {
  final RowData report;
  final RowData? entry;
  final VoidCallback onTap;
  const ReportCard({
    super.key,
    required this.report,
    this.entry,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(18),
    child: Panel(
      color: const Color(0xfffffbf7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  txt(report, 'code'),
                  style: const TextStyle(color: muted, fontSize: 12),
                ),
              ),
              StatusTag(txt(report, 'status')),
            ],
          ),
          gap(9),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              EvidencePreview(report: report, entry: entry),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (entry != null)
                      Text(
                        entryLabels[entry!['type']] ?? '',
                        style: const TextStyle(
                          color: primary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    Text(
                      txt(report, 'title'),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      txt(report, 'location'),
                      style: const TextStyle(color: muted, fontSize: 13),
                    ),
                    if (entry != null)
                      Text(
                        '${txt(entry!, 'author')} · ${displayDate(txt(entry!, 'created_at'))}',
                        style: const TextStyle(color: muted, fontSize: 11),
                      ),
                    if (entry != null)
                      Text(
                        txt(entry!, 'note'),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
            ],
          ),
          gap(8),
          const Divider(),
          Row(
            children: [
              Text(
                '${report['residents'] ?? 0} warga · ${report['category']}',
                style: const TextStyle(fontSize: 12, color: muted),
              ),
              const Spacer(),
              const Text(
                'Lihat jurnal →',
                style: TextStyle(color: primary, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class EvidencePreview extends StatefulWidget {
  final RowData report;
  final RowData? entry;
  final double? width,height;
  final double radius;
  const EvidencePreview({super.key, required this.report, this.entry, this.width=70, this.height=76, this.radius=12});
  @override
  State<EvidencePreview> createState() => _EvidencePreviewState();
}

class _EvidencePreviewState extends State<EvidencePreview> {
  static final Map<String, (DateTime, Future<Map<String, String>>)> cache = {};
  Future<Map<String, String>> load() {
    final id = txt(widget.report, 'id');
    final existing = cache[id];
    if (existing != null &&
        DateTime.now().difference(existing.$1).inMinutes < 8) {
      return existing.$2;
    }
    final future = repo.photos(id);
    cache[id] = (DateTime.now(), future);
    return future;
  }

  late Future<Map<String,String>> future = load();
  @override void didUpdateWidget(covariant EvidencePreview oldWidget){super.didUpdateWidget(oldWidget);if(oldWidget.report['id']!=widget.report['id'])future=load();}
  Widget fallback() => Container(
    decoration:const BoxDecoration(gradient:RadialGradient(center:Alignment.topRight,radius:1.0,colors:[Color(0xfff7e7dd),Color(0xffebd3c7)])),
    alignment:Alignment.center,
    child:BrandIcon(widget.report['category']=='Jalan'?'road':widget.report['category']=='Fasilitas Umum'?'building':'list',size:36,color:const Color(0xff862e49)),
  );
  @override
  Widget build(BuildContext context) => SizedBox(
    width: widget.width,
    height: widget.height,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: FutureBuilder<Map<String, String>>(
        future: future,
        builder: (c, s) {
          final images = s.data;
          final image = widget.entry == null
              ? (images != null && images.isNotEmpty
                    ? images.values.first
                    : null)
              : images?[txt(widget.entry!, 'id')];
          return image == null
              ? fallback()
              : Image.network(
                  image,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => fallback(),
                );
        },
      ),
    ),
  );
}
