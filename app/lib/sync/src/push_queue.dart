import 'dart:collection';
import 'dart:convert';

import 'package:drift/drift.dart' show DataClass;

import '../../account/account.dart';
import 'failure.dart';

/// How the rows of a [PushQueue] reference the rows of another.
typedef Parent<R> = ({
  PushQueue<DataClass> queue,

  /// The key of a row's parent.
  String Function(R row) keyOf,

  /// Deletes rows from the device, by key, with what cascades from them.
  Future<void> Function(List<String> keys) drop,
});

/// The unsynced rows of one table on their way to the server.
///
/// A row the server refuses never holds back another: a refused request is
/// split down to the rows it is refused for, and each of those stays on the
/// device, unsynced. It is sent again once it is edited, or after
/// [retryRefused]. What was refused is kept in memory, so a restart of the
/// app sends it again too.
class PushQueue<R extends DataClass> {
  PushQueue({
    required this._unsynced,
    required this._send,
    required this._acknowledge,
    required this._keyOf,
    required this._pageSize,
    this._parent,
  });

  /// How many rows are refused on their own, before the server takes any, until
  /// the refusal is taken to be of the account or the table: parts refused from
  /// then on are split only once the server takes one.
  static const maxRefusedAtFirst = 20;

  /// The most bytes of rows one request holds, each row counted as its JSON on
  /// the device: a slow connection sends that many within the request timeout.
  /// A larger row goes alone.
  static const maxRequestBytes = 128 * 1024;

  final Future<List<R>> Function() _unsynced;
  final Future<void> Function(UserId owner, List<R> rows) _send;
  final Future<void> Function(List<R> rows) _acknowledge;
  final String Function(R row) _keyOf;
  final int _pageSize;
  final Parent<R>? _parent;

  /// Each row refused on its own, as it was refused, by key.
  final _refused = <String, R>{};

  /// The keys of [_refused] to send once more, edited or not.
  final _due = <String>{};

  /// The keys of unsynced rows the server is known not to hold.
  final _absent = <String>{};

  /// Sends every refused row again on the next [push].
  void retryRefused() => _due.addAll(_refused.keys);

  /// Sends the unsynced rows as [account]'s; false when the server did not
  /// take one, which then stays unsynced. Throws the [SyncFailure] of a
  /// request that failed for any reason but its rows.
  Future<bool> push(UserId account) async {
    final rows = {for (final row in await _unsynced()) _keyOf(row): row};
    final left = {...rows.keys};
    _refused.removeWhere((key, _) => !rows.containsKey(key));
    _due.retainAll(_refused.keys);

    final parent = _parent;
    final absent = await parent?.queue._stillAbsent() ?? const <String>{};
    final gone = <String>{};
    bool lacksParent(R row) =>
        parent != null &&
        (absent.contains(parent.keyOf(row)) ||
            gone.contains(parent.keyOf(row)));

    bool isRefused(R row) => _refused[_keyOf(row)] == row;
    // Paged as they are sent, so a long queue is never measured in one go.
    final pages = _pages([
      ...rows.values.where((row) => !isRefused(row)),
      // Last, so rows not tried yet are never kept waiting by them.
      ...rows.values.where(
        (row) => isRefused(row) && _due.contains(_keyOf(row)),
      ),
    ]).iterator;
    final parts = Queue<List<R>>();
    final unsplit = <List<R>>[];
    var refusedAlone = 0;
    var tookAny = false;
    while (parts.isNotEmpty || pages.moveNext()) {
      final part = [
        for (final row in parts.isEmpty ? pages.current : parts.removeFirst())
          if (!lacksParent(row)) row,
      ];
      if (part.isEmpty) continue;
      try {
        await _send(account, part);
      } on SyncRefused catch (failure) {
        if (part.length > 1) {
          if (failure.refusal != Refusal.tooLarge &&
              !tookAny &&
              refusedAlone >= maxRefusedAtFirst) {
            unsplit.add(part);
          } else {
            final middle = part.length ~/ 2;
            parts
              ..addFirst(part.sublist(middle))
              ..addFirst(part.sublist(0, middle));
          }
        } else if (parent != null && failure.refusal == Refusal.missingParent) {
          final key = parent.keyOf(part.single);
          if (await parent.queue._holds(key)) {
            absent.add(key);
            refusedAlone++;
          } else {
            // A delete made elsewhere, and purged since, wins over the rows.
            gone.add(key);
            final dropped = [
              for (final MapEntry(key: child, value: row) in rows.entries)
                if (parent.keyOf(row) == key) child,
            ];
            await parent.drop(dropped);
            left.removeAll(dropped);
          }
        } else {
          final key = _keyOf(part.single);
          _refused[key] = part.single;
          _due.remove(key);
          refusedAlone++;
        }
        continue;
      }
      await _acknowledge(part);
      final taken = part.map(_keyOf).toSet();
      left.removeAll(taken);
      _absent.removeAll(taken);
      tookAny = true;
      parts.addAll(unsplit);
      unsplit.clear();
    }
    // A row never moves to another parent, so one whose parent the server
    // lacks was never taken itself, and its own children wait with it.
    _absent.addAll([
      for (final key in left)
        if (rows[key] case final row? when lacksParent(row)) key,
    ]);
    return left.isEmpty;
  }

  /// [rows] in requests of at most [_pageSize] rows and [maxRequestBytes].
  Iterable<List<R>> _pages(Iterable<R> rows) sync* {
    var page = <R>[];
    var bytes = 0;
    for (final row in rows) {
      final size = utf8.encode(row.toJsonString()).length;
      if (page.isNotEmpty &&
          (page.length == _pageSize || bytes + size > maxRequestBytes)) {
        yield page;
        page = [];
        bytes = 0;
      }
      page.add(row);
      bytes += size;
    }
    if (page.isNotEmpty) yield page;
  }

  /// Whether the row of [key] is unsynced on the device.
  Future<bool> _holds(String key) async =>
      (await _unsynced()).any((row) => _keyOf(row) == key);

  /// [_absent] without the rows the server took, or the device gave up, since.
  Future<Set<String>> _stillAbsent() async {
    if (_absent.isNotEmpty) {
      _absent.retainAll((await _unsynced()).map(_keyOf).toSet());
    }
    return _absent;
  }
}
