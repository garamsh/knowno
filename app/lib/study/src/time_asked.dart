import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'providers.dart';

/// Whether [owner] has been shown, on this device, the ask for a longer daily
/// time ([up]) or the ask for a shorter one.
bool timeAsked(
  SharedPreferencesWithCache storage,
  String owner, {
  required bool up,
}) => _asked(storage, owner).contains(_way(up));

/// Keeps that [owner] has been shown that ask, apart from the other one and
/// from other accounts'.
Future<void> keepTimeAsked(
  SharedPreferencesWithCache storage,
  String owner, {
  required bool up,
}) => storage.setString(
  studyTimeAskedKey,
  jsonEncode({
    ..._stored(storage),
    owner: [..._asked(storage, owner).toSet()..add(_way(up))],
  }),
);

String _way(bool up) => up ? 'up' : 'down';

List<Object?> _asked(SharedPreferencesWithCache storage, String owner) =>
    switch (_stored(storage)[owner]) {
      final List<Object?> ways => ways,
      _ => const [],
    };

/// What is stored, by account; nothing where it cannot be read.
Map<String, Object?> _stored(SharedPreferencesWithCache storage) {
  try {
    return switch (jsonDecode(storage.getString(studyTimeAskedKey) ?? '{}')) {
      final Map<String, Object?> byOwner => byOwner,
      _ => const {},
    };
  } on FormatException {
    return const {};
  }
}
