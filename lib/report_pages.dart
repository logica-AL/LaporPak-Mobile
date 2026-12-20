import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import 'data.dart';
import 'brand_icon.dart';
import 'account_pages.dart';
import 'main.dart';
import 'theme.dart';

class ReportDetail extends StatefulWidget {
  final RowData report;
  final List<RowData> entries;
  final RowData? profile;
  final int origin;
  const ReportDetail({
    super.key,
    required this.report,
    required this.entries,
    this.profile,
    this.origin=1,
  });
  @override
  State<ReportDetail> createState() => _ReportDetailState();
}

class _ReportDetailState extends State<ReportDetail> {
  late Future<Map<String, String>> images;
  @override
  void initState() {
    super.initState();
    images = repo.photos(txt(widget.report, 'id'));
  }

  @override
  Widget build(BuildContext context) {
    final r=widget.report,status=txt(r,'status'),staff=widget.profile?['role']=='pemerintah';
    final journal=[...widget.entries]..sort((a,b)=>txt(a,'created_at').compareTo(txt(b,'created_at')));
    return Scaffold(bottomNavigationBar:LaporNav(selected:widget.origin==0?0:widget.origin,onTap:(i)=>returnToRoot(context,i)),body:SafeArea(child:ListView(
      padding:const EdgeInsets.fromLTRB(10,9.6,10,24),
      children:[
        Align(alignment:Alignment.centerLeft,child:OutlinedButton(onPressed:()=>Navigator.pop(context),child:Text(widget.origin==0?'← Kembali ke peta':widget.origin==2?'← Kabar terbaru':'← Daftar Aduan'))),
        gap(13.6),
        Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:soft,borderRadius:BorderRadius.circular(24)),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Wrap(spacing:8,runSpacing:5,children:[CodeChip(txt(r,'code')),StatusTag(status)]),gap(11),
          Text(txt(r,'title'),style:const TextStyle(fontSize:29.6,fontWeight:FontWeight.w700,height:1.12,letterSpacing:-1.18)),
          gap(7.2),Row(crossAxisAlignment:CrossAxisAlignment.start,children:[const BrandIcon('pin',size:19,color:muted),const SizedBox(width:6.4),Expanded(child:Text(txt(r,'location'),style:const TextStyle(color:muted,fontSize:16)))]),
          gap(9.6),Text('${r['category']} · ${r['residents']} warga',style:const TextStyle(color:muted)),
          gap(),ProgressStrip(status:status),
          if(status!='diselesaikan')...[
            gap(),JournalAction(staff?(status=='proses'?'Selesaikan laporan':'Mulai penanganan'):'Tambahkan update kondisi',onTap:()async{
              if(!configured){inform(context,'Hubungkan Supabase untuk menambahkan update.');return;}
              if(repo.user==null){await open(context,const LoginPage());if(!context.mounted)return;}
              final profile=await repo.profile();if(!context.mounted)return;
              if(profile?['account_state']!='active'){inform(context,'Akun aktif diperlukan.');return;}
              final isStaff=profile?['role']=='pemerintah';
              final saved=await open<bool>(context,ReportForm(existing:r,staffStatus:isStaff?(status=='proses'?'diselesaikan':'proses'):null));
              if(saved==true&&context.mounted)Navigator.pop(context);
            })
          ]
        ])),
        gap(20.8),const Text('Jurnal Perkembangan',style:TextStyle(fontSize:20,fontWeight:FontWeight.w700)),gap(12),
        if(journal.isEmpty)const Text('Belum ada entri jurnal.'),
        FutureBuilder<Map<String,String>>(future:images,builder:(c,s)=>Container(
          margin:const EdgeInsets.only(left:6.4),
          decoration:const BoxDecoration(border:Border(left:BorderSide(color:border,width:2))),
          child:Column(children:journal.map((e)=>Stack(clipBehavior:Clip.none,children:[
            Padding(padding:const EdgeInsets.only(left:16,bottom:12),child:Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
              Text('${entryLabels[e['type']]??''} · ${displayDate(txt(e,'created_at'))}',style:const TextStyle(fontSize:13.12,color:muted)),
              gap(6),Text(txt(e,'author'),style:const TextStyle(fontSize:16.8,fontWeight:FontWeight.w700,height:1.35)),gap(6),Text(txt(e,'note'),style:const TextStyle(color:muted,fontSize:16,height:1.5)),
              if(s.data?[txt(e,'id')]!=null)...[gap(11.2),ClipRRect(borderRadius:BorderRadius.circular(9.6),child:Image.network(s.data![txt(e,'id')]!,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const Text('Foto tidak dapat dimuat')))]
            ]))),
            Positioned(left:-6.5,top:18.4,child:Container(width:11,height:11,decoration:BoxDecoration(color:const Color(0xffd34c60),shape:BoxShape.circle,border:Border.all(color:base,width:2))))
          ])).toList())
        ))
      ]
    )));
  }
}

class ReportForm extends StatefulWidget {
  final RowData? existing;
  final String? staffStatus;
  const ReportForm({super.key, this.existing, this.staffStatus});
  @override
  State<ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<ReportForm> {
  final titleC = TextEditingController(),
      location = TextEditingController(),
      note = TextEditingController();
  final map = MapController();
  LatLng point = const LatLng(-7.2756, 112.755);
  bool confirmed = false, busy = false;
  int? category;
  List<RowData> categories = [];
  String? error,uploadedPath;
  XFile? photo;
  Uint8List? bytes;
  bool get isNew => widget.existing == null;
  @override
  void initState() {
    super.initState();
    if (isNew) loadCategories();
  }

  Future<void> loadCategories() async {
    try {
      final result = await repo.rpcRows('list_report_categories');
      if (mounted) setState(() => categories = result);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  @override
  void dispose() {
    titleC.dispose();
    location.dispose();
    note.dispose();
    map.dispose();
    super.dispose();
  }

  Future<void> gps() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError('Aktifkan layanan lokasi.');
      }
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) {
        p = await Geolocator.requestPermission();
      }
      if (p == LocationPermission.denied ||
          p == LocationPermission.deniedForever) {
        throw StateError('Izin lokasi belum diberikan.');
      }
      final pos = await Geolocator.getCurrentPosition();
      if (mounted) {
        map.move(LatLng(pos.latitude, pos.longitude), 17);
      }
    } catch (e) {
      if (mounted) inform(context, e);
    }
  }

  Future<void> pick(ImageSource source) async {
    try {
      final f = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 82,
      );
      if (f == null) return;
      final b = await f.readAsBytes();
      if (b.length > 5 * 1024 * 1024) throw StateError('Foto maksimal 5 MB.');
      if (mounted) {
        setState(() {
          photo = f;
          uploadedPath = null;
          bytes = b;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) inform(context, e);
    }
  }

  Future<void> submit() async {
    if (busy) return;
    if (note.text.trim().isEmpty ||
        photo == null ||
        (isNew &&
            (category == null ||
                titleC.text.trim().isEmpty ||
                location.text.trim().isEmpty))) {
      setState(() => error = 'Lengkapi semua isian dan foto kondisi.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      String? target;
      bool allow = false;
      if (isNew) {
        final candidates = await repo.rpcRows('find_similar_report_cards', {
          'p_category_id': category,
          'p_latitude': point.latitude,
          'p_longitude': point.longitude,
        });
        if (candidates.isNotEmpty) {
          if (!mounted) return;
          final choice = await showModalBottomSheet<String>(
            context: context,
            isScrollControlled: true,
            builder: (c) => SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    title('Laporan Serupa'),
                    const Text('Laporan aktif dalam radius 30 meter.'),
                    gap(),
                    Flexible(
                      child: ListView(
                        shrinkWrap: true,
                        children: candidates
                            .map(
                              (r) => ListTile(
                                title: Text(txt(r,'title')),
                                subtitle: Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${r['code']} · ${r['distance_m']} m'),Text(txt(r,'location')),StatusTag(txt(r,'status')),const Text('Tambahkan Update ke Laporan Ini',style:TextStyle(color:primary,fontWeight:FontWeight.w700))]),
                                leading: EvidencePreview(report:r),
                                trailing: const BrandIcon('arrow',size:18,color:dark),
                                onTap: () => Navigator.pop(c, txt(r, 'id')),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(c, 'new'),
                      child: const Text('Tetap Buat Laporan Baru'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(c),
                      child: const Text('Batal'),
                    ),
                  ],
                ),
              ),
            ),
          );
          if (choice == null) return;
          allow = choice == 'new';
          if (!allow) target = choice;
        }
      }
      final path = uploadedPath ?? await repo.upload(photo!);
      uploadedPath=path;
      if (widget.staffStatus != null) {
        await repo.db.rpc(
          'advance_report_as_staff',
          params: {
            'p_report_id': widget.existing!['id'],
            'p_next_status': widget.staffStatus,
            'p_note': note.text.trim(),
            'p_photo': path,
          },
        );
      } else if (target != null || !isNew) {
        await repo.db.rpc(
          'add_resident_report_update',
          params: {
            'p_report_id': target ?? widget.existing!['id'],
            'p_note': note.text.trim(),
            'p_photo': path,
          },
        );
      } else {
        await repo.db.rpc(
          'create_resident_report',
          params: {
            'p_category_id': category,
            'p_title': titleC.text.trim(),
            'p_location': location.text.trim(),
            'p_note': note.text.trim(),
            'p_photo': path,
            'p_latitude': point.latitude,
            'p_longitude': point.longitude,
            'p_allow_nearby': allow,
          },
        );
      }
      if (mounted) {
        inform(context, 'Laporan berhasil disimpan.');
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PageFrame(
    isNew
        ? (!confirmed ? 'Pilih Lokasi Kerusakan' : 'Lengkapi Laporan')
        : widget.staffStatus == null
        ? 'Tambahkan Update Kondisi'
        : widget.staffStatus == 'proses'
        ? 'Mulai Penanganan'
        : 'Selesaikan Laporan',
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isNew && !confirmed) ...[
          const Text('Geser peta hingga penanda tengah tepat pada lokasi kerusakan.'),
          gap(),
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                height: (MediaQuery.sizeOf(context).height*.49).clamp(300,460).toDouble(),
                child: CityMap(
                  controller: map,
                  center: point,
                  onMove: (p) { if(mounted) setState(()=>point=p); },
                ),
              ),
              const IgnorePointer(
                child: BrandIcon('pin',color:primary,size:38),
              ),
            ],
          ),
          gap(),
          Text('Koordinat: ${point.latitude.toStringAsFixed(6)}, ${point.longitude.toStringAsFixed(6)}',style:const TextStyle(color:muted,fontSize:13.12)),
          OutlinedButton.icon(
            onPressed: gps,
            icon: const BrandIcon('locate',size:18,color:dark),
            label: const Text('Gunakan lokasi saya'),
          ),
          FilledButton(
            onPressed: () => setState(() => confirmed = true),
            child: const Text('Pilih Lokasi Ini'),
          ),
        ] else ...[
          if (isNew) ...[
            Panel(
              child: Row(
                children: [
                  const Icon(Icons.location_on, color: primary),
                  Expanded(
                    child: Text(
                      'Koordinat: ${point.latitude.toStringAsFixed(6)}, ${point.longitude.toStringAsFixed(6)}',
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() => confirmed = false),
                    child: const Text('Ubah Lokasi'),
                  ),
                ],
              ),
            ),
            gap(),
            DropdownButtonFormField<int>(
              initialValue: category,
              decoration: const InputDecoration(labelText: 'Kategori'),
              items: categories
                  .map(
                    (r) => DropdownMenuItem(
                      value: (r['id'] as num).toInt(),
                      child: Text(txt(r, 'name')),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() => category = v),
            ),
            if (categories.isEmpty)
              TextButton(
                onPressed: loadCategories,
                child: const Text('Muat ulang kategori'),
              ),
            gap(),
            field(titleC, 'Judul'),
            gap(),
            field(location, 'Nama jalan atau area'),
            gap(),
          ] else ...[
            if(widget.staffStatus!=null)Text('Status setelah disimpan · ${statuses[widget.staffStatus]}',style:const TextStyle(color:muted,fontSize:13.12)),
            Text('${widget.existing!['code']} · ${widget.existing!['title']}',style:const TextStyle(color:muted,fontWeight:FontWeight.w700)),
            gap(),
          ],
          field(note,isNew?'Deskripsi kondisi':'Catatan perkembangan',lines:4),
          gap(),
          Panel(
            color: base,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Foto kondisi · Wajib',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                gap(),
                if(bytes!=null)...[
                  ClipRRect(borderRadius:BorderRadius.circular(9.6),child:Image.memory(bytes!,height:180,fit:BoxFit.cover)),
                  Row(children:[Expanded(child:Text(photo?.name??'',overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:12,color:muted))),TextButton(onPressed:busy?null:()=>setState((){photo=null;bytes=null;uploadedPath=null;}),child:const Text('Hapus foto'))]),
                ],
                FilledButton.icon(
                  onPressed: busy ? null : () => pick(ImageSource.camera),
                  icon: const BrandIcon('camera',size:18,color:base),
                  label: const Text('Ambil foto'),
                ),
                OutlinedButton.icon(
                  onPressed: busy ? null : () => pick(ImageSource.gallery),
                  icon: const BrandIcon('photo',size:18,color:dark),
                  label: const Text('Pilih dari galeri'),
                ),
                const Text('JPG, PNG, atau WebP. Foto besar akan diperkecil hingga maksimal 5 MB.',style:TextStyle(color:muted,fontSize:13.12)),
              ],
            ),
          ),
          gap(),
          if (error != null)
            Text(error!, style: const TextStyle(color: Colors.red)),
          FilledButton(
            onPressed: busy ? null : submit,
            child: Text(busy?'Memproses…':widget.staffStatus!=null?'Simpan status dan jurnal':isNew?'Kirim laporan':'Kirim Update'),
          ),
        ],
      ],
    ),
  );
}
