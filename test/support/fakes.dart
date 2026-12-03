import 'package:balahelp/core/storage/token_storage.dart';

/// Хранилище токенов в памяти — в тестах нет Keychain/Keystore.
class MemoryTokenStorage extends TokenStorage {
  SessionTokens? value;

  @override
  Future<SessionTokens?> read() async => value;

  @override
  Future<void> save(SessionTokens t) async => value = t;

  @override
  Future<void> clear() async => value = null;
}
