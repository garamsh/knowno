import 'package:shared_preferences/shared_preferences.dart';

import '../../account/account.dart';

const _refoldedAccountsKey = 'refoldedAccounts';

/// The keys this domain keeps in the preferences.
const syncStorageKeys = {_refoldedAccountsKey};

/// The accounts whose card states this device has refolded once, for the
/// states earlier builds left without a review (ADR 0278).
class RefoldedAccounts {
  const RefoldedAccounts(this._preferences);

  final SharedPreferencesWithCache _preferences;

  List<String> get _ids =>
      _preferences.getStringList(_refoldedAccountsKey) ?? const [];

  bool contains(UserId account) => _ids.contains(account.value);

  Future<void> add(UserId account) => _preferences.setStringList(
    _refoldedAccountsKey,
    [..._ids, account.value],
  );
}
