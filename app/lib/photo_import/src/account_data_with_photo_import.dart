import 'dart:io';

import '../../account/account.dart';
import 'photo_imports.dart';

/// The account's data on this device with the photo import [imports] keeps
/// beside [others]: sign-out and deleting the account clear both.
final class AccountDataWithPhotoImport implements AccountData {
  const AccountDataWithPhotoImport(this.others, this.imports);

  final AccountData others;
  final PhotoImports imports;

  @override
  Future<bool> push() => others.push();

  @override
  Future<void> clear({UserId? deleted}) async {
    FileSystemException? failure;
    try {
      await imports.forget();
    } on FileSystemException catch (cause) {
      failure = cause;
    }
    await others.clear(deleted: deleted);
    if (failure != null) throw AccountDataNotCleared(failure);
  }
}
