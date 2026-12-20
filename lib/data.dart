import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

typedef RowData = Map<String, dynamic>;
const url = String.fromEnvironment('VITE_SUPABASE_URL');
const key = String.fromEnvironment('VITE_SUPABASE_PUBLISHABLE_KEY');
final configured = url.isNotEmpty && key.isNotEmpty;
const statuses = {
  'belum_ada_tindakan': 'Belum Ada Tindakan',
  'proses': 'Proses',
  'diselesaikan': 'Diselesaikan',
};
const entryLabels = {
  'laporan_awal': 'Laporan awal',
  'update_warga': 'Pembaruan warga',
  'tindak_lanjut': 'Tindak lanjut petugas',
  'penyelesaian': 'Penyelesaian petugas',
};
String txt(RowData row, String field) => row[field]?.toString() ?? '';
List<RowData> rows(dynamic value) =>
    (value as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

class Repository {
  SupabaseClient get db {
    if (!configured) throw StateError('Hubungkan Supabase terlebih dahulu.');
    return Supabase.instance.client;
  }

  User? get user => configured ? db.auth.currentUser : null;
  Future<List<RowData>> rpcRows(String name, [RowData? args]) async =>
      rows(await db.rpc(name, params: args));
  Future<List<RowData>> paged(
    String name,
    String order, {
    bool ascending = true,
  }) async {
    final all = <RowData>[];
    for (var from = 0; ; from += 200) {
      final page = rows(
        await db
            .rpc(name)
            .order(order, ascending: ascending)
            .range(from, from + 199),
      );
      all.addAll(page);
      if (page.length < 200) return all;
    }
  }

  Future<(List<RowData>, List<RowData>)> publicData() async {
    if (!configured) {
      final d =
          jsonDecode(await rootBundle.loadString('assets/demo.json')) as Map;
      return (
        rows(d['reports']),
        rows(d['entries'])
            .map(
              (e) => {
                ...e,
                'report_id': e['reportId'],
                'created_at': e['createdAt'],
              },
            )
            .toList(),
      );
    }
    final d = await Future.wait([
      paged('list_public_reports', 'code'),
      paged('list_public_report_updates', 'created_at', ascending: false),
    ]);
    return (d[0], d[1]);
  }

  Future<RowData?> profile() async {
    final id = user?.id;
    if (id == null) return null;
    return await db
        .from('profiles')
        .select(
          'id,nama_tampilan,role,instansi,account_state,verified_at,admin_enabled',
        )
        .eq('id', id)
        .maybeSingle();
  }

  Future<Uint8List?> avatar() async {
    try {
      return await db.storage
          .from('profile-avatars')
          .download('${user!.id}/avatar.jpg');
    } catch (_) {
      return null;
    }
  }

  Future<String> upload(XFile file) async {
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
      throw StateError('Foto maksimal 5 MB.');
    }
    final ext = file.name.toLowerCase().split('.').last;
    final types = {
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'webp': 'image/webp',
    };
    if (!types.containsKey(ext)) throw StateError('Pilih JPG, PNG, atau WebP.');
    final path = '${const Uuid().v4()}.$ext';
    await db.storage
        .from('report-photos')
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: types[ext]),
        );
    return path;
  }

  Future<Map<String, String>> photos(String reportId) async {
    if (!configured) return {};
    final data = await rpcRows('get_public_report_photos', {
      'p_report_id': reportId,
    });
    final urls = <String, String>{};
    await Future.wait(
      data.map((e) async {
        try {
          urls[txt(e, 'entry_id')] = await db.storage
              .from('report-photos')
              .createSignedUrl(txt(e, 'photo_path'), 600);
        } catch (_) {}
      }),
    );
    return urls;
  }
}

final repo = Repository();

String displayDate(String raw) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) return raw;
  final d = parsed.toUtc().add(const Duration(hours: 7));
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  String pad(int v) => v.toString().padLeft(2, '0');
  return '${d.day} ${months[d.month - 1]} ${d.year}, ${pad(d.hour)}:${pad(d.minute)} WIB';
}
