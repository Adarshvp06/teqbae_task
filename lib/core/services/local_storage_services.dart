import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

final storageServiceProvider = Provider<LocalStorageService>((ref) {
  return LocalStorageService(
    const FlutterSecureStorage(
      // ignore: deprecated_member_use
      aOptions: AndroidOptions(encryptedSharedPreferences: true),
      iOptions: IOSOptions(
        accessibility: KeychainAccessibility.first_unlock_this_device,
      ),
    ),
  );
});

class LocalStorageService {
  LocalStorageService(this._storage);

  final FlutterSecureStorage _storage;

  Future<void> saveToken({required String key, required String value}) async {
    await _storage.write(key: key, value: value);
  }

  Future<String?> getToken({required String key}) async {
    return _storage.read(key: key);
  }

  Future<void> deleteToken({required String key}) async {
    await _storage.delete(key: key);
  }

  Future<void> setValue({required String key, required String value}) async {
    await _storage.write(key: key, value: value);
  }

  Future<String?> getValue({required String key}) async {
    return _storage.read(key: key);
  }

  Future<void> clearAll() async {
    await _storage.deleteAll();
  }
}
