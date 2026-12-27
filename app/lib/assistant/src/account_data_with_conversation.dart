import 'package:shared_preferences/shared_preferences.dart';

import '../../account/account.dart';
import 'assistant_controller.dart';

/// The account's data on this device with the conversation [storage] keeps
/// beside [synced], the rows sync keeps: sign-out and deleting the account
/// clear both.
final class AccountDataWithConversation implements AccountData {
  const AccountDataWithConversation(this.synced, this.storage);

  final AccountData synced;
  final SharedPreferencesWithCache storage;

  @override
  Future<bool> push() => synced.push();

  @override
  Future<void> clear({UserId? deleted}) async {
    await forgetConversation(storage);
    await synced.clear(deleted: deleted);
  }
}
