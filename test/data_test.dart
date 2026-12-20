import 'package:flutter_test/flutter_test.dart';
import 'package:lapor_pak/data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Status dan label sama dengan web', () {
    expect(statuses.keys, ['belum_ada_tindakan', 'proses', 'diselesaikan']);
    expect(entryLabels['update_warga'], 'Pembaruan warga');
  });
  test('Pratinjau memakai data contoh web', () async {
    if (configured) return;
    final result = await repo.publicData();
    expect(result.$1.length, 3);
    expect(result.$2.length, 9);
    expect(
      result.$2.every((e) => result.$1.any((r) => r['id'] == e['report_id'])),
      true,
    );
  });
}
