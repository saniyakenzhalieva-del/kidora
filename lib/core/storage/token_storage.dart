import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum SessionRole { parent, child }

class SessionTokens {
  const SessionTokens({
    required this.access,
    required this.refresh,
    required this.role,
  });

  final String access;
  final String refresh;
  final SessionRole role;
}

/// Токены в Keychain/Keystore + кэш в памяти, чтобы не читать хранилище на каждый запрос.
class TokenStorage {
  TokenStorage([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  SessionTokens? _cache;
  bool _loaded = false;

  static const _kAccess = 'kidora.access';
  static const _kRefresh = 'kidora.refresh';
  static const _kRole = 'kidora.role';

  Future<SessionTokens?> read() async {
    if (_loaded) return _cache;
    final values = await Future.wait([
      _storage.read(key: _kAccess),
      _storage.read(key: _kRefresh),
      _storage.read(key: _kRole),
    ]);
    _loaded = true;
    final role = SessionRole.values
        .where((r) => r.name == values[2])
        .firstOrNull;
    if (values[0] == null || values[1] == null || role == null) {
      return _cache = null;
    }
    return _cache = SessionTokens(
      access: values[0]!,
      refresh: values[1]!,
      role: role,
    );
  }

  Future<void> save(SessionTokens t) async {
    _cache = t;
    _loaded = true;
    await Future.wait([
      _storage.write(key: _kAccess, value: t.access),
      _storage.write(key: _kRefresh, value: t.refresh),
      _storage.write(key: _kRole, value: t.role.name),
    ]);
  }

  Future<void> clear() async {
    _cache = null;
    _loaded = true;
    await Future.wait([
      _storage.delete(key: _kAccess),
      _storage.delete(key: _kRefresh),
      _storage.delete(key: _kRole),
    ]);
  }
}
