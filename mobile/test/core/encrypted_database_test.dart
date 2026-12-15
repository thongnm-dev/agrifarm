import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:agrifarm/core/database/encrypted_connection.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('agrifarm_enc'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('khóa sinh ngẫu nhiên dạng hex 64 ký tự', () {
    final k = generateDbKey(Random(1));
    expect(k, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(generateDbKey(), isNot(generateDbKey()));
  });

  test('file CSDL được mã hóa và chỉ mở được bằng đúng khóa', () {
    final path = '${dir.path}/t.sqlite';
    final key = generateDbKey();

    final db = sqlite3.open(path);
    applyDbKey(db, key);
    db.execute("create table t (v text); insert into t values ('vườn sầu riêng');");
    db.close();

    final raw = File(path).readAsBytesSync();
    expect(latin1.decode(raw.sublist(0, 15), allowInvalid: true), isNot('SQLite format 3'));
    expect(utf8.decode(raw, allowMalformed: true).contains('sầu riêng'), isFalse);

    final again = sqlite3.open(path);
    applyDbKey(again, key);
    expect(again.select('select v from t').single['v'], 'vườn sầu riêng');
    again.close();

    final wrong = sqlite3.open(path);
    expect(() => applyDbKey(wrong, generateDbKey()), throwsA(isA<SqliteException>()));
    wrong.close();
  });

  test('drift mở file mã hóa qua setup', () async {
    final key = generateDbKey();
    final file = File('${dir.path}/d.sqlite');
    final exec = NativeDatabase(file, setup: (db) => applyDbKey(db, key));
    await exec.ensureOpen(_User());
    await exec.runCustom('create table x (a int)');
    await exec.close();
    expect(file.existsSync(), isTrue);
  });

  test('từ chối khóa sai định dạng', () {
    final db = sqlite3.openInMemory();
    expect(() => applyDbKey(db, "abc'; drop table t; --"), throwsArgumentError);
    db.close();
  });
}

class _User extends QueryExecutorUser {
  @override
  int get schemaVersion => 1;
  @override
  Future<void> beforeOpen(QueryExecutor executor, OpeningDetails details) async {}
}
