import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'data.dart';
import 'brand_icon.dart';
import 'theme.dart';
import 'report_pages.dart';

class LoginPage extends StatefulWidget {
  final bool register;
  const LoginPage({super.key, this.register = false});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final name = TextEditingController(),
      email = TextEditingController(),
      password = TextEditingController(),
      confirm = TextEditingController();
  bool busy = false;
  String? message;
  @override
  void dispose() {
    for (final c in [name, email, password, confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (!configured) {
      setState(() => message = 'Hubungkan Supabase terlebih dahulu.');
      return;
    }
    if (email.text.trim().isEmpty ||
        password.text.isEmpty ||
        (widget.register &&
            (name.text.trim().isEmpty ||
                password.text.length < 8 ||
                password.text != confirm.text))) {
      setState(() => message = 'Periksa isian dan konfirmasi kata sandi.');
      return;
    }
    setState(() => busy = true);
    try {
      if (widget.register) {
        final result = await repo.db.auth.signUp(
          email: email.text.trim(),
          password: password.text,
          data: {'nama_tampilan': name.text.trim()},
        );
        if (result.session == null) {
          if (mounted) {
            setState(
              () =>
                  message = 'Periksa email untuk konfirmasi akun, lalu masuk.',
            );
          }
          return;
        }
      } else {
        await repo.db.auth.signInWithPassword(
          email: email.text.trim(),
          password: password.text,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => message = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PageFrame(
    widget.register ? 'Daftar Akun Warga' : 'Masuk',
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.register) ...[field(name, 'Nama tampilan'), gap()],
              field(email, 'Email', type: TextInputType.emailAddress),
              gap(),
              field(password, 'Kata sandi', secret: true),
              if (widget.register) ...[
                gap(),
                field(confirm, 'Ulangi kata sandi', secret: true),
              ],
              gap(),
              if (message != null)
                Text(message!, style: const TextStyle(color: primary)),
              FilledButton(
                onPressed: busy ? null : submit,
                child: Text(
                  busy
                      ? 'Memproses…'
                      : widget.register
                      ? 'Daftar Akun Warga'
                      : 'Masuk',
                ),
              ),
            ],
          ),
        ),
        gap(),
        TextButton(
          onPressed: () async {
            final result = await open<bool>(
              context,
              LoginPage(register: !widget.register),
            );
            if (result == true && context.mounted) Navigator.pop(context, true);
          },
          child: Text(
            widget.register
                ? 'Sudah punya akun? Masuk'
                : 'Belum punya akun? Daftar',
          ),
        ),
      ],
    ),
  );
}

class AccountHome extends StatelessWidget {
  final RowData? profile;
  final Uint8List? avatarBytes;
  final Future<void> Function() onChanged;
  final List<RowData> reports, entries;
  const AccountHome({
    super.key,
    required this.profile,
    this.avatarBytes,
    required this.onChanged,
    required this.reports,
    required this.entries,
  });
  Future<void> go(BuildContext c, Widget w) async {
    await open(c, w);
    await onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final guest=repo.user==null,active=profile?['account_state']=='active',
      staff=profile?['role']=='pemerintah',admin=profile?['admin_enabled']==true;
    Widget action(String icon,String name,String description,Widget dest,{bool featured=false})=>InkWell(
      onTap:()=>go(context,dest),borderRadius:BorderRadius.circular(16.8),
      child:Container(
        padding:const EdgeInsets.symmetric(horizontal:12.8,vertical:10.4),
        constraints:BoxConstraints(minHeight:featured?84:66),
        decoration:featured?BoxDecoration(color:const Color(0xfff3e2d6),border:Border.all(color:const Color(0xffe4c7b8)),borderRadius:BorderRadius.circular(16.8)):null,
        child:Row(children:[
          Container(width:38.4,height:38.4,alignment:Alignment.center,decoration:BoxDecoration(color:featured?const Color(0xfffff5e9):const Color(0xfff2e4d8),borderRadius:BorderRadius.circular(11.52)),child:BrandIcon(icon,size:17.6,color:primary)),
          const SizedBox(width:11.52),
          Expanded(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(name,style:TextStyle(color:featured?dark:ink,fontSize:featured?18.24:16,fontWeight:FontWeight.w700,height:1.25,letterSpacing:-.24)),
            gap(2),Text(description,style:const TextStyle(color:muted,fontSize:13.12,height:1.3))
          ])),
          const SizedBox(width:8),
          if(featured)const CircleAvatar(radius:16,backgroundColor:primary,child:BrandIcon('arrow',size:17.6,color:base))
          else const BrandIcon('chevron',size:17.6,color:primary),
        ])
      ));
    final group=<Widget>[
      if(guest)action('userPlus','Daftar akun warga','Buat akun untuk mengirim laporan.',const LoginPage(register:true)),
      if(active)action('account','Profil','Lihat email dan kelola foto profil.',ProfilePage(profile:profile!)),
      if(active&&(staff||admin))action('account','Keamanan akun','Ganti kata sandi dan siapkan autentikator.',const SecurityPage()),
      if(active&&admin)action('list','Kanal Admin','Verifikasi dan kelola akses akun.',const AdminPage()),
      action('help','Bantuan & FAQ','Cara melapor dan memantau status.',const HelpPage())
    ];
    return ListView(padding:const EdgeInsets.fromLTRB(16,11,16,24),children:[
      const Text('Saya',style:TextStyle(fontSize:32,fontWeight:FontWeight.w700,letterSpacing:-1.76)),gap(12.8),
      Container(
        clipBehavior:Clip.antiAlias,
        constraints:const BoxConstraints(minHeight:168),
        decoration:BoxDecoration(color:dark,borderRadius:BorderRadius.circular(22.4)),
        child:Stack(children:[
          Positioned.fill(child:CustomPaint(painter:CoordinateArt())),
          Positioned(right:32,top:59,child:Container(width:43,height:43,alignment:Alignment.center,decoration:BoxDecoration(color:const Color(0xffa82947),shape:BoxShape.circle,border:Border.all(color:const Color(0x97f6d2c3)),boxShadow:const [
            BoxShadow(color:Color(0x76bd506b),spreadRadius:7.2),BoxShadow(color:Color(0x36faafad),spreadRadius:15.2)
          ]),child:const BrandIcon('pin',size:23,color:Color(0xffffead7)))),
          Padding(padding:const EdgeInsets.all(17),child:FractionallySizedBox(widthFactor:.72,alignment:Alignment.centerLeft,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            if(active)...[
              ClipRRect(
                borderRadius: BorderRadius.circular(13.28),
                child: Container(
                  width: 40.8,
                  height: 40.8,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xffa12c45),
                    border: Border.all(color: const Color(0x7affead0)),
                    borderRadius: BorderRadius.circular(13.28),
                  ),
                  child: avatarBytes == null || avatarBytes!.isEmpty
                      ? Text(txt(profile!, 'nama_tampilan').isEmpty ? 'W' :
                          String.fromCharCode(txt(profile!, 'nama_tampilan').runes.first).toUpperCase(),
                          style: const TextStyle(color: base, fontWeight: FontWeight.w700))
                      : Image.memory(
                          avatarBytes!, fit: BoxFit.cover, width: 40.8, height: 40.8,
                          errorBuilder: (_, error, stackTrace) =>
                              const BrandIcon('account', size: 20, color: base),
                        ),
                ),
              ),
              gap(10.4),
            ],
            Text(guest?'Selamat datang':active?txt(profile!,'nama_tampilan'):profile==null?'Profil belum bisa dimuat':profile!['account_state']=='blocked'?'Akun diblokir':'Akun telah dihapus dari Lapor Pak',style:const TextStyle(color:base,fontSize:22.08,fontWeight:FontWeight.w700,height:1.08,letterSpacing:-.9)),
            gap(6.4),
            Text(guest?'Masuk untuk melapor dan mengikuti perkembangan aduanmu.':active?(staff?txt(profile!,'instansi'):'Akun warga'):'Akses ke fitur akun dibatasi.',style:const TextStyle(color:Color(0xfff2d8d8),fontSize:14.88,height:1.35)),
            if(active)...[gap(4),Text(profile!['verified_at']==null?'Belum terverifikasi':'Terverifikasi',style:const TextStyle(color:Color(0xfff2d8d8),fontSize:12.48))],
            if(guest)...[gap(13.6),FilledButton(onPressed:()=>go(context,const LoginPage()),style:FilledButton.styleFrom(backgroundColor:base,foregroundColor:dark,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12)),padding:const EdgeInsets.symmetric(horizontal:14.4)),child:const Row(mainAxisSize:MainAxisSize.min,children:[Text('Masuk'),SizedBox(width:10),BrandIcon('arrow',size:17,color:dark)]))]
          ])))
        ])
      ),
      gap(12.8),
      if(active&&!staff)...[action('news','Kontribusi Saya','Lihat laporan dan update yang kamu kirim.',ContributionsPage(reports:reports,entries:entries,profile:profile),featured:true),gap(10.4)],
      if(active&&staff)...[action('list','Dashboard Petugas','Buka antrean laporan dan catat tindak lanjut.',StaffPage(reports:reports,entries:entries,profile:profile!),featured:true),gap(10.4)],
      Container(decoration:BoxDecoration(color:const Color(0xfffffbf6),border:Border.all(color:border),borderRadius:BorderRadius.circular(16.8)),child:Column(children:[
        for(int i=0;i<group.length;i++)...[if(i>0)const Divider(height:1,color:border),group[i]]
      ])),
      if(!guest)...[gap(10.4),Align(alignment:Alignment.centerLeft,child:TextButton(onPressed:()=>go(context,const LogoutPage()),style:TextButton.styleFrom(foregroundColor:dark),child:const Row(mainAxisSize:MainAxisSize.min,children:[BrandIcon('logout',size:16.8,color:dark),SizedBox(width:8),Text('Keluar',style:TextStyle(fontWeight:FontWeight.w700))])))],
      if(!configured)const Center(child:Text('Mode pratinjau · data contoh',style:TextStyle(color:muted,fontSize:12))),
    ]);
  }
}

class CoordinateArt extends CustomPainter{
 @override void paint(Canvas canvas,Size size){
  final area=Rect.fromLTWH(size.width*.48,0,size.width*.52,size.height);
  canvas.save();canvas.clipRect(area);
  final paint=Paint()..color=const Color(0x45efb2ae)..strokeWidth=1;
  for(double y=-size.height;y<size.height*2;y+=54){canvas.drawLine(Offset(area.left,y),Offset(size.width,y+area.width*.49),paint);}
  for(double x=area.left-70;x<size.width+70;x+=45){canvas.drawLine(Offset(x,0),Offset(x-60,size.height),paint);}
  canvas.restore();
 }
 @override bool shouldRepaint(covariant CoordinateArt oldDelegate)=>false;
}

class LogoutPage extends StatefulWidget {
  const LogoutPage({super.key});
  @override
  State<LogoutPage> createState() => _LogoutPageState();
}

class _LogoutPageState extends State<LogoutPage> {
  double value = 0;
  bool busy = false;
  Future<void> logout() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await repo.db.auth.signOut();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        inform(context, e);
        setState(() {
          busy = false;
          value = 0;
        });
      }
    }
  }

  bool tapReady=false;
  @override
  Widget build(BuildContext context)=>Scaffold(
    backgroundColor:const Color(0xfffffbf6),
    body:SafeArea(child:LayoutBuilder(builder:(c,box)=>Container(
      decoration:const BoxDecoration(gradient:RadialGradient(center:Alignment.topRight,radius:1,colors:[Color(0xffead7cb),Color(0xfffffbf6)])),
      padding:const EdgeInsets.fromLTRB(23.4,25.6,23.4,16),
      child:Column(children:[
        Container(padding:const EdgeInsets.symmetric(horizontal:13.12,vertical:5.12),decoration:BoxDecoration(color:const Color(0xfffffaf5),border:Border.all(color:const Color(0xffe6d1c5)),borderRadius:BorderRadius.circular(99)),child:const Text('Lapor Pak',style:TextStyle(fontSize:13.44,fontWeight:FontWeight.w700,color:dark))),
        gap(22),const Text('Keluar dari akun?',textAlign:TextAlign.center,style:TextStyle(fontSize:32,fontWeight:FontWeight.w700,height:1.05,letterSpacing:-1.47)),
        gap(10),const Padding(padding:EdgeInsets.symmetric(horizontal:35),child:Text('Kamu bisa masuk kembali kapan saja untuk melanjutkan kontribusimu.',textAlign:TextAlign.center,style:TextStyle(color:muted,height:1.42,fontSize:16))),
        Expanded(child:Center(child:Container(
          width:(box.maxHeight*.43).clamp(120,352).toDouble(),height:(box.maxHeight*.43).clamp(120,352).toDouble(),
          decoration:const BoxDecoration(gradient:RadialGradient(colors:[Color(0xfff0d1c6),Color(0xfff5e2d8),Color(0x00f5e2d8)],stops:[.01,.4,.7])),
          child:Stack(alignment:Alignment.center,children:[
            FractionallySizedBox(widthFactor:.76,heightFactor:.76,child:Container(decoration:BoxDecoration(shape:BoxShape.circle,border:Border.all(color:const Color(0x36bc887e)),boxShadow:const [BoxShadow(color:Color(0x8af4e6de),spreadRadius:13.6)]))),
            FractionallySizedBox(widthFactor:.74,heightFactor:.74,child:Image.asset('assets/lapor-pak-logo.webp',fit:BoxFit.contain))
          ])))),
        LayoutBuilder(builder:(c,l)=>GestureDetector(
          onTap:busy?null:(){if(tapReady){logout();}else{setState(()=>tapReady=true);}},
          onHorizontalDragUpdate:busy?null:(d)=>setState(()=>value=(value+d.delta.dx/(l.maxWidth-54.4)).clamp(0,1).toDouble()),
          onHorizontalDragEnd:busy?null:(_){if(value>=.85){logout();}else{setState(()=>value=0);}},
          onHorizontalDragCancel:()=>setState(()=>value=0),
          child:Container(height:57,decoration:BoxDecoration(color:primary,borderRadius:BorderRadius.circular(99)),child:Stack(alignment:Alignment.center,children:[
            Text(busy?'Sedang keluar…':tapReady?'Konfirmasi keluar':'Geser untuk keluar',style:const TextStyle(color:base,fontWeight:FontWeight.w700,fontSize:16)),
            const Positioned(right:14.4,child:BrandIcon('chevron',size:19,color:base)),
            Positioned(left:6.08+value*(l.maxWidth-54.56),child:const CircleAvatar(radius:21.2,backgroundColor:Color(0xfff9e5d9),child:BrandIcon('logout',size:17,color:dark)))
          ]))
        )),
        gap(4),TextButton(onPressed:busy?null:()=>Navigator.pop(context),style:TextButton.styleFrom(minimumSize:const Size(double.infinity,48),foregroundColor:dark),child:const Text('Batal',style:TextStyle(fontWeight:FontWeight.w700)))
      ])
    )))
  );
}

class ProfilePage extends StatefulWidget {
  final RowData profile;
  const ProfilePage({super.key, required this.profile});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final TextEditingController name = TextEditingController(
    text: txt(widget.profile, 'nama_tampilan'),
  );
  late Future<Uint8List?> avatar = repo.avatar();
  bool busy = false;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (name.text.trim().isEmpty) return;
    setState(() => busy = true);
    try {
      await repo.db
          .from('profiles')
          .update({'nama_tampilan': name.text.trim()})
          .eq('id', repo.user!.id);
      if (mounted) inform(context, 'Profil tersimpan.');
    } catch (e) {
      if (mounted) inform(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> changePhoto() async {
    try {
      final f = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 384,
        maxHeight: 384,
        imageQuality: 85,
      );
      if (f == null) return;
      final original = await f.readAsBytes();
      if (original.length > 5 * 1024 * 1024) {
        throw StateError('Foto maksimal 5 MB.');
      }
      final decoded = img.decodeImage(original);
      if (decoded == null) throw StateError('Foto tidak dapat dibaca.');
      final data = Uint8List.fromList(
        img.encodeJpg(
          img.copyResizeCropSquare(decoded, size: 384),
          quality: 86,
        ),
      );
      await repo.db.storage
          .from('profile-avatars')
          .uploadBinary(
            '${repo.user!.id}/avatar.jpg',
            data,
            fileOptions: const FileOptions(
              upsert: true,
              contentType: 'image/jpeg',
              cacheControl: '0',
            ),
          );
      if (mounted) setState(() => avatar = Future.value(data));
    } catch (e) {
      if (mounted) inform(context, e);
    }
  }

  @override
  Widget build(BuildContext context)=>PageFrame('Profil',Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[
        FutureBuilder<Uint8List?>(future:avatar,builder:(c,s)=>ClipRRect(borderRadius:BorderRadius.circular(16),child:Container(width:60.8,height:60.8,color:soft,alignment:Alignment.center,child:s.data==null?const BrandIcon('account',size:30,color:dark):Image.memory(s.data!,width:60.8,height:60.8,fit:BoxFit.cover)))),
        const SizedBox(width:13.6),const Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Foto profil',style:TextStyle(fontSize:20,fontWeight:FontWeight.w700)),Text('JPG, PNG, atau WebP · Maksimal 5 MB',style:TextStyle(fontSize:13.6,color:muted))]))
      ]),
      gap(10.4),OutlinedButton(onPressed:changePhoto,child:const Text('Ganti foto'))
    ])),
    gap(),Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      const Text('Nama tampilan',style:TextStyle(fontSize:14.72,fontWeight:FontWeight.w600)),gap(6),TextField(controller:name,readOnly:widget.profile['role']!='masyarakat',maxLength:100,decoration:const InputDecoration(counterText:'')),
      gap(),const Text('Email',style:TextStyle(fontSize:14.72,fontWeight:FontWeight.w600)),gap(6),InputDecorator(decoration:const InputDecoration(),child:Text(repo.user?.email??'')),
      if(widget.profile['role']=='masyarakat')...[gap(),Align(alignment:Alignment.centerLeft,child:FilledButton(onPressed:busy?null:save,child:Text(busy?'Menyimpan…':'Simpan Perubahan')))]
    ]))
  ]));
}

class ContributionsPage extends StatefulWidget {
  final List<RowData> reports, entries;
  final RowData? profile;
  const ContributionsPage({
    super.key,
    required this.reports,
    required this.entries,
    this.profile,
  });
  @override
  State<ContributionsPage> createState() => _ContributionsPageState();
}

class _ContributionsPageState extends State<ContributionsPage> {
  late Future<List<RowData>> data = repo.paged(
    'list_my_contributions',
    'created_at',
    ascending: false,
  );
  Future<void> change(RowData r, bool deleting) async {
    final note = TextEditingController(text: txt(r, 'note'));
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(deleting ? 'Hapus update?' : 'Edit catatan'),
        content: deleting
            ? const Text('Laporan awal tetap tersedia.')
            : TextField(controller: note, maxLines: 3),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Konfirmasi'),
          ),
        ],
      ),
    );
    try {
      if (yes == true) {
        if (!deleting && note.text.trim().isEmpty) {
          throw StateError('Catatan wajib diisi.');
        }
        await repo.db.rpc(
          'change_my_report_update',
          params: {
            'p_entry_id': r['entry_id'],
            'p_note': deleting ? null : note.text.trim(),
            'p_delete': deleting,
          },
        );
        if (mounted) {
          setState(
            () => data = repo.paged(
              'list_my_contributions',
              'created_at',
              ascending: false,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) inform(context, e);
    } finally {
      note.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => PageFrame(
    'Kontribusi Saya',
    FutureBuilder<List<RowData>>(
      future: data,
      builder: (c, s) {
        if (s.hasError) return Text('Kontribusi belum bisa dimuat: ${s.error}');
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        if (s.data!.isEmpty) {
          return Column(
            children: [
              const Text('Belum ada kontribusi'),
              FilledButton(
                onPressed: () => open(context, const ReportForm()),
                child: const Text('Buat laporan pertama'),
              ),
            ],
          );
        }
        return Column(
          children: s.data!
              .map(
                (r) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(spacing:8,children:[Text(txt(r,'code'),style:const TextStyle(fontSize:13,color:muted)),StatusTag(txt(r, 'status'))]),
                        gap(),
                        Text(txt(r,'title'),style:const TextStyle(fontSize:20,fontWeight:FontWeight.w700)),
                        Text(
                          displayDate(txt(r, 'created_at')),
                          style: const TextStyle(color: muted, fontSize: 12),
                        ),
                        Text(txt(r, 'note')),
                        TextButton(
                          onPressed: () {
                            final matches = widget.reports.where(
                              (x) => x['id'] == r['report_id'],
                            );
                            if (matches.isNotEmpty) {
                              open(
                                context,
                                ReportDetail(
                                  report: matches.first,
                                  entries: widget.entries
                                      .where(
                                        (e) => e['report_id'] == r['report_id'],
                                      )
                                      .toList(),
                                  profile: widget.profile,
                                ),
                              );
                            }
                          },
                          child: const Text('Lihat jurnal'),
                        ),
                        if (r['kind'] == 'update_warga' &&
                            r['status'] != 'diselesaikan')
                          Wrap(
                            children: [
                              TextButton(
                                onPressed: () => change(r, false),
                                child: const Text('Edit catatan'),
                              ),
                              TextButton(
                                onPressed: () => change(r, true),
                                child: const Text('Hapus update'),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              )
              .toList(),
        );
      },
    ),
  );
}

class StaffPage extends StatefulWidget {
  final List<RowData> reports, entries;
  final RowData profile;
  const StaffPage({
    super.key,
    required this.reports,
    required this.entries,
    required this.profile,
  });
  @override
  State<StaffPage> createState() => _StaffPageState();
}

class _StaffPageState extends State<StaffPage> {
  String filter = '', query = '', category='', order='';
  late List<RowData> reports = [...widget.reports],
      entries = [...widget.entries];
  @override
  Widget build(BuildContext context){
    final items=reports.where((r)=>(filter.isEmpty||r['status']==filter)&&(category.isEmpty||r['category']==category)&&[r['title'],r['location'],r['code']].join(' ').toLowerCase().contains(query.toLowerCase())).toList();
    String date(RowData r){final found=entries.where((e)=>e['report_id']==r['id']&&e['type']=='laporan_awal').toList();return found.isEmpty?'':txt(found.first,'created_at');}
    items.sort((a,b){if(order=='warga'){final by=((b['residents'] as num?)??0).compareTo((a['residents'] as num?)??0);if(by!=0)return by;}return date(b).compareTo(date(a));});
    return PageFrame('Dashboard Pemerintah',Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      const Text('Antrean laporan fasilitas umum.',style:TextStyle(color:muted)),gap(),
      Row(children:statuses.entries.map((e)=>Expanded(child:Padding(padding:const EdgeInsets.all(3),child:Panel(padding:const EdgeInsets.all(8),child:Column(children:[Text('${reports.where((r)=>r['status']==e.key).length}',style:const TextStyle(fontSize:22,fontWeight:FontWeight.w700)),Text(e.value,textAlign:TextAlign.center,style:const TextStyle(fontSize:12,color:muted))]))))).toList()),gap(),
      TextField(onChanged:(v)=>setState(()=>query=v),decoration:const InputDecoration(hintText:'Cari laporan atau lokasi',prefixIcon:Padding(padding:EdgeInsets.all(12),child:BrandIcon('search',size:18,color:muted)))),gap(),
      Row(children:[
        Expanded(child:DropdownButtonFormField<String>(initialValue:category,isExpanded:true,decoration:const InputDecoration(labelText:'Kategori'),items:['','Jalan','Fasilitas Umum','Lainnya'].map((v)=>DropdownMenuItem(value:v,child:Text(v.isEmpty?'Semua kategori':v,overflow:TextOverflow.ellipsis))).toList(),onChanged:(v)=>setState(()=>category=v??''))),
        const SizedBox(width:8),
        Expanded(child:DropdownButtonFormField<String>(initialValue:filter,isExpanded:true,decoration:const InputDecoration(labelText:'Status'),items:[const DropdownMenuItem(value:'',child:Text('Semua status')), ...statuses.entries.map((e)=>DropdownMenuItem(value:e.key,child:Text(e.value,overflow:TextOverflow.ellipsis)))],onChanged:(v)=>setState(()=>filter=v??'')))
      ]),gap(),
      DropdownButtonFormField<String>(initialValue:order,decoration:const InputDecoration(labelText:'Urutkan antrean'),items:const [DropdownMenuItem(value:'',child:Text('Laporan terbaru')),DropdownMenuItem(value:'warga',child:Text('Jumlah warga terbanyak'))],onChanged:(v)=>setState(()=>order=v??'')),gap(),
      if(items.isEmpty)const Panel(child:Text('Belum ada laporan untuk ditampilkan.')),
      ...items.map((r)=>Padding(padding:const EdgeInsets.only(bottom:10),child:Panel(padding:const EdgeInsets.all(13.6),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Wrap(spacing:8,children:[Text(txt(r,'code'),style:const TextStyle(fontSize:13,color:muted)),StatusTag(txt(r,'status'))]),gap(8),
        Text(txt(r,'title'),style:const TextStyle(fontSize:18,fontWeight:FontWeight.w700)),gap(4),
        Row(crossAxisAlignment:CrossAxisAlignment.start,children:[const BrandIcon('pin',size:16,color:primary),const SizedBox(width:5),Expanded(child:Text(txt(r,'location'),style:const TextStyle(color:muted)))]),gap(),const Divider(height:1),
        Row(children:[Expanded(child:Text('${r['category']} · ${r['residents']} warga',style:const TextStyle(fontSize:12.8,color:muted))),TextButton(onPressed:()async{
          await open(context,ReportDetail(report:r,entries:entries.where((e)=>e['report_id']==r['id']).toList(),profile:widget.profile,origin:3));
          try{final d=await repo.publicData();if(mounted)setState((){reports=d.$1;entries=d.$2;});}catch(e){if(context.mounted){inform(context,e);}}
        },child:const Row(mainAxisSize:MainAxisSize.min,children:[Text('Jurnal'),SizedBox(width:4),BrandIcon('arrow',size:16,color:primary)]))])
      ]))))
    ]));
  }
}

class SecurityPage extends StatefulWidget {
  const SecurityPage({super.key});
  @override
  State<SecurityPage> createState() => _SecurityPageState();
}

class _SecurityPageState extends State<SecurityPage> {
  final password = TextEditingController(),
      confirm = TextEditingController(),
      code = TextEditingController();
  String? factor, qr, secret;
  bool assured = false, busy = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    password.dispose();
    confirm.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final factors = await repo.db.auth.mfa.listFactors();
      final level = repo.db.auth.mfa.getAuthenticatorAssuranceLevel();
      if (mounted) {
        setState(() {
          factor = factors.totp.isEmpty ? null : factors.totp.first.id;
          assured = level.currentLevel == AuthenticatorAssuranceLevels.aal2;
        });
      }
    } catch (e) {
      if (mounted) inform(context, e);
    }
  }

  Future<void> run(Future<void> Function() action) async {
    setState(() => busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) inform(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PageFrame(
    'Keamanan akun',
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              title('Ganti kata sandi'),
              gap(),
              field(password, 'Kata sandi baru', secret: true),
              gap(),
              field(confirm, 'Ulangi kata sandi baru', secret: true),
              gap(),
              FilledButton(
                onPressed: busy
                    ? null
                    : () => run(() async {
                        if (password.text.length < 14 ||
                            password.text != confirm.text) {
                          throw StateError(
                            'Gunakan minimal 14 karakter dan konfirmasi yang sama.',
                          );
                        }
                        await repo.db.auth.updateUser(
                          UserAttributes(password: password.text),
                        );
                        if (context.mounted) {
                          inform(context, 'Kata sandi berhasil diperbarui.');
                        }
                      }),
                child: const Text('Simpan kata sandi'),
              ),
            ],
          ),
        ),
        gap(),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              title('Aplikasi autentikator'),
              gap(),
              if (factor == null)
                FilledButton(
                  onPressed: busy
                      ? null
                      : () => run(() async {
                          final r = await repo.db.auth.mfa.enroll(
                            factorType: FactorType.totp,
                          );
                          if (mounted) {
                            setState(() {
                              factor = r.id;
                              qr = r.totp?.qrCode;
                              secret = r.totp?.secret;
                            });
                          }
                        }),
                  child: const Text('Siapkan autentikator'),
                ),
              if (qr != null) ...[
                const Text('Pindai QR menggunakan aplikasi autentikator.'),
                gap(),
                SizedBox(
                  height: 180,
                  child: SvgPicture.string(
                    qr!.startsWith('data:')
                        ? (qr!.contains(';base64,')
                              ? utf8.decode(base64Decode(qr!.split(',').last))
                              : Uri.decodeComponent(
                                  qr!.substring(qr!.indexOf(',') + 1),
                                ))
                        : qr!,
                  ),
                ),
                if (secret != null) SelectableText(secret!),
              ],
              if (factor != null && !assured) ...[
                gap(),
                field(code, 'Kode autentikator', type: TextInputType.number),
                gap(),
                FilledButton(
                  onPressed: busy
                      ? null
                      : () => run(() async {
                          await repo.db.auth.mfa.challengeAndVerify(
                            factorId: factor!,
                            code: code.text.trim(),
                          );
                          if (mounted) {
                            setState(() {
                              assured = true;
                              qr = null;
                              secret = null;
                            });
                          }
                        }),
                  child: const Text('Verifikasi sesi'),
                ),
              ],
              if (assured)
                const Text('Sesi ini sudah menggunakan autentikator.'),
            ],
          ),
        ),
      ],
    ),
  );
}

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});
  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  String filter = 'all';
  final query = TextEditingController();
  int offset = 0;
  late Future<List<RowData>> data = load();
  Future<List<RowData>> load() => repo.rpcRows('list_lapor_accounts', {
    'p_query': query.text.trim(),
    'p_filter': filter,
    'p_offset': offset,
  });
  void reload() => setState(() => data = load());
  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  Future<void> moderate(RowData r, String action, String label) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('$label ${r['name']}?'),
        content: Text(
          action == 'remove'
              ? 'Akses akan dihapus permanen. Jurnal tetap tersimpan.'
              : 'Perubahan dicatat dalam riwayat admin.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(label),
          ),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await repo.db.rpc(
        'moderate_lapor_account',
        params: {'p_target': r['id'], 'p_action': action},
      );
      if (mounted) reload();
    } catch (e) {
      if (mounted) inform(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => PageFrame(
    'Kanal Admin',
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton(
          onPressed: () async {
            await open(context, const SecurityPage());
            reload();
          },
          child: const Text('Verifikasi sesi admin'),
        ),
        gap(),
        field(query, 'Nama atau email'),
        gap(),
        DropdownButtonFormField<String>(
          initialValue: filter,
          items: const [
            DropdownMenuItem(value: 'all', child: Text('Semua akun')),
            DropdownMenuItem(
              value: 'pending',
              child: Text('Belum terverifikasi'),
            ),
            DropdownMenuItem(value: 'verified', child: Text('Terverifikasi')),
            DropdownMenuItem(value: 'blocked', child: Text('Diblokir')),
          ],
          onChanged: (v) {
            filter = v!;
            offset = 0;
            reload();
          },
        ),
        FilledButton(
          onPressed: () {
            offset = 0;
            reload();
          },
          child: const Text('Cari'),
        ),
        gap(),
        FutureBuilder<List<RowData>>(
          future: data,
          builder: (c, s) {
            if (s.hasError) {
              return const Text(
                'Daftar akun belum dapat dimuat. Verifikasi sesi autentikator.',
              );
            }
            if (!s.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return Column(
              children: [
                ...s.data!
                    .take(20)
                    .map(
                      (r) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Panel(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              title(txt(r, 'name')),
                              Text(txt(r, 'email')),
                              Text(
                                r['state'] == 'blocked'
                                    ? 'Diblokir'
                                    : r['verified_at'] == null
                                    ? 'Belum terverifikasi'
                                    : 'Terverifikasi',
                              ),
                              Wrap(
                                children: [
                                  if (r['verified_at'] == null &&
                                      r['state'] == 'active')
                                    TextButton(
                                      onPressed: () =>
                                          moderate(r, 'verify', 'Verifikasi'),
                                      child: const Text('Verifikasi'),
                                    ),
                                  TextButton(
                                    onPressed: () => moderate(
                                      r,
                                      r['state'] == 'active'
                                          ? 'block'
                                          : 'unblock',
                                      r['state'] == 'active'
                                          ? 'Blokir'
                                          : 'Buka blokir',
                                    ),
                                    child: Text(
                                      r['state'] == 'active'
                                          ? 'Blokir'
                                          : 'Buka blokir',
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        moderate(r, 'remove', 'Hapus akses'),
                                    child: const Text('Hapus akses'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: offset == 0
                          ? null
                          : () {
                              offset -= 20;
                              reload();
                            },
                      child: const Text('Sebelumnya'),
                    ),
                    TextButton(
                      onPressed: s.data!.length <= 20
                          ? null
                          : () {
                              offset += 20;
                              reload();
                            },
                      child: const Text('Berikutnya'),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    ),
  );
}

class HelpPage extends StatelessWidget {
  const HelpPage({super.key});
  static const faq = {
    'Apa itu Lapor Pak?': 'Lapor Pak membantu warga melaporkan kerusakan jalan dan fasilitas umum di Surabaya melalui peta dan jurnal.',
    'Apa saja yang bisa dilaporkan?': 'Jalan, Fasilitas Umum, dan Lainnya.',
    'Bagaimana cara membuat laporan?': 'Masuk sebagai warga, pilih Lapor Kerusakan, konfirmasi lokasi, isi deskripsi, dan lampirkan foto.',
    'Apa yang harus dilakukan jika ada laporan serupa?':
        'Tambahkan update jika kerusakannya sama atau buat laporan baru.',
    'Bagaimana cara memantau status laporan?': 'Buka jurnal dari Peta atau Aduan. Status terdiri dari Belum Ada Tindakan, Proses, dan Diselesaikan.',
    'Di mana laporan dan update saya?': 'Buka Saya, lalu Kontribusi Saya.',
    'Kenapa kamera atau foto tidak bisa dipakai?': 'Izinkan akses kamera atau pilih foto JPG, PNG, atau WebP maksimal 5 MB.',
  };
  @override
  Widget build(BuildContext context) => PageFrame(
    'Bantuan & FAQ',
    Column(
      children: faq.entries
          .map(
            (e) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Panel(
                padding: EdgeInsets.zero,
                child: ExpansionTile(
                  title: Text(
                    e.key,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(e.value),
                    ),
                  ],
                ),
              ),
            ),
          )
          .toList(),
    ),
  );
}
