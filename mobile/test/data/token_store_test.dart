import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/data/token_store.dart';

void main() {
  test('iOS keychain token stays on this device (not in backups)', () {
    expect(
      SecureTokenStore.defaultStorage.iOptions.accessibility,
      KeychainAccessibility.first_unlock_this_device,
    );
    expect(SecureTokenStore.defaultStorage.iOptions.synchronizable, isFalse);
  });
}
