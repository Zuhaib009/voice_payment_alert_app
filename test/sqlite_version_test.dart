import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
void main() {
  test('sqlite version', () {
    final db = sqlite3.openInMemory();
    print('SQLITE ${db.select('select sqlite_version() v').first['v']}');
    db.dispose();
  });
}
