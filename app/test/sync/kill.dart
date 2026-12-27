import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

/// The app ends: the statement [Kill] counts down to and every one after it
/// fail, so the transaction open at that moment is rolled back.
final class Killed implements Exception {
  const Killed();
}

/// The device's database in [file], which does not wait for the disk: an app
/// that ends loses no write the system took, only a machine that stops does.
NativeDatabase openFile(File file) => NativeDatabase(
  file,
  setup: (raw) => raw.execute('PRAGMA synchronous = OFF'),
);

/// Ends the app after a number of statements of the database it intercepts.
class Kill extends QueryInterceptor {
  Kill(this._left);

  int _left;

  /// How many statements ran.
  int ran = 0;

  void _count() {
    if (_left-- <= 0) throw const Killed();
    ran++;
  }

  @override
  Future<void> commitTransaction(TransactionExecutor inner) async {
    _count();
    await super.commitTransaction(inner);
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    _count();
    return super.runSelect(executor, statement, args);
  }

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    _count();
    return super.runInsert(executor, statement, args);
  }

  @override
  Future<int> runUpdate(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    _count();
    return super.runUpdate(executor, statement, args);
  }

  @override
  Future<int> runDelete(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    _count();
    return super.runDelete(executor, statement, args);
  }
}
