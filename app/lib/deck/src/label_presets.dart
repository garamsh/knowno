import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'content.dart';
import 'failure.dart';

/// A label the card editor offers above the keyboard while a sense's label
/// is typed: the [label] it fills in, and an optional [name] the "라벨"
/// screen shows beside it (ADR 0100).
final class LabelPreset {
  const LabelPreset(this.label, [this.name = '']);

  final String label;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is LabelPreset && other.label == label && other.name == name;

  @override
  int get hashCode => Object.hash(label, name);
}

const labelPresetsKey = 'labelPresets';

/// The keys [deckStorageProvider] must be opened to cache.
const deckStorageKeys = {labelPresetsKey};

/// The device storage the card editor keeps the label presets in. The
/// composition site overrides it with the storage it opens, which caches
/// [deckStorageKeys].
final deckStorageProvider = Provider<SharedPreferencesWithCache>(
  (ref) => throw UnimplementedError(
    'deckStorageProvider is overridden at the composition site',
  ),
);

/// The id of the account whose label presets are read and kept; null while
/// none is signed in. The composition site overrides it, so this domain does
/// not depend on `account`.
final labelOwnerProvider = Provider<String?>((ref) => null);

/// Whose presets are kept while no account is known: shown to no account.
const _noOwner = '';

/// The stored presets by the id of their account. A list, as an older build
/// kept them for the device, is no account's.
Map<String, Object?> _byOwner(SharedPreferencesWithCache storage) {
  final stored = storage.getString(labelPresetsKey);
  if (stored == null) return const {};
  try {
    return switch (jsonDecode(stored)) {
      final Map<String, Object?> byOwner => byOwner,
      final List<Object?> unnamed => {_noOwner: unnamed},
      _ => const {},
    };
  } on FormatException {
    return const {};
  }
}

/// Names the presets an older build kept for the device as [owner]'s, the
/// account signed in as this build first opens. With none they stay kept and
/// are shown to no account. Changes nothing from then on.
Future<void> nameLabelPresets(
  SharedPreferencesWithCache storage,
  String? owner,
) async {
  if (!(storage.getString(labelPresetsKey)?.startsWith('[') ?? false)) return;
  await storage.setString(
    labelPresetsKey,
    jsonEncode({owner ?? _noOwner: _byOwner(storage)[_noOwner]}),
  );
}

/// The presets of [owner] in the user's order: those stored, or none when
/// none are stored or the stored value cannot be read (ADR 0184).
List<LabelPreset> labelPresets(
  SharedPreferencesWithCache storage,
  String? owner,
) => [
  if (_byOwner(storage)[owner ?? _noOwner] case final List<Object?> presets)
    for (final preset in presets)
      if (preset case {'label': final String label, 'name': final String name})
        LabelPreset(label, name),
];

/// Stores [presets] as [owner]'s, in their order, beside every other
/// account's; a write the device refuses is a [StorageFailure].
Future<void> saveLabelPresets(
  SharedPreferencesWithCache storage,
  String? owner,
  List<LabelPreset> presets,
) async {
  try {
    await storage.setString(
      labelPresetsKey,
      jsonEncode({
        ..._byOwner(storage),
        owner ?? _noOwner: [
          for (final preset in presets)
            {'label': preset.label, 'name': preset.name},
        ],
      }),
    );
  } on Exception catch (cause) {
    throw StorageFailure(cause);
  }
}

/// Deletes the presets of [owner], whose account was deleted.
Future<void> deleteLabelPresets(
  SharedPreferencesWithCache storage,
  String owner,
) => storage.setString(
  labelPresetsKey,
  jsonEncode({..._byOwner(storage)}..remove(owner)),
);

/// The labels [text] names, one per word, each without the brackets a card
/// shows it in: a part of speech where a word is one of the short forms,
/// another label otherwise.
List<SenseLabel> labelsOf(String text) => [
  for (final word in text.split(RegExp(r'\s+')))
    if (word.replaceAll(RegExp(r'^\[|\]$'), '') case final label
        when label.isNotEmpty)
      switch (PartOfSpeech.values.where((p) => p.short == label).firstOrNull) {
        final category? => PartOfSpeechLabel(category, label),
        null => OtherLabel(label),
      },
];
