import 'package:equatable/equatable.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';

class ParentUser extends Equatable {
  const ParentUser({required this.id, required this.phone, required this.name});

  factory ParentUser.fromJson(Map<String, dynamic> j) => ParentUser(
    id: j['id'] as String,
    phone: j['phone'] as String,
    name: j['name'] as String,
  );

  final String id;
  final String phone;
  final String name;

  @override
  List<Object?> get props => [id, phone, name];
}

/// Профиль ребёнка, каким его видит привязанное устройство.
class DeviceChild extends Equatable {
  const DeviceChild({required this.id, required this.name});

  factory DeviceChild.fromJson(Map<String, dynamic> j) =>
      DeviceChild(id: j['id'] as String, name: j['name'] as String);

  final String id;
  final String name;

  @override
  List<Object?> get props => [id, name];
}

class AuthRepository {
  AuthRepository(this._api, this._storage);

  final ApiClient _api;
  final TokenStorage _storage;

  Future<SessionTokens?> currentTokens() => _storage.read();

  Future<ParentUser> register({
    required String phone,
    required String password,
    required String name,
  }) async {
    final res = await _api.post(
      '/v1/auth/register',
      auth: false,
      body: {'phone': phone, 'password': password, 'name': name},
    );
    await _saveTokens(
      res['tokens'] as Map<String, dynamic>,
      SessionRole.parent,
    );
    return ParentUser.fromJson(res['user'] as Map<String, dynamic>);
  }

  Future<ParentUser> login({
    required String phone,
    required String password,
  }) async {
    final res = await _api.post(
      '/v1/auth/login',
      auth: false,
      body: {'phone': phone, 'password': password},
    );
    await _saveTokens(
      res['tokens'] as Map<String, dynamic>,
      SessionRole.parent,
    );
    return ParentUser.fromJson(res['user'] as Map<String, dynamic>);
  }

  Future<DeviceChild> pairDevice({
    required String code,
    required String deviceName,
    required String platform,
  }) async {
    final res = await _api.post(
      '/v1/device/pair',
      auth: false,
      body: {'code': code, 'device_name': deviceName, 'platform': platform},
    );
    await _saveTokens(res['tokens'] as Map<String, dynamic>, SessionRole.child);
    return DeviceChild.fromJson(res['child'] as Map<String, dynamic>);
  }

  Future<ParentUser> me() async =>
      ParentUser.fromJson(await _api.get('/v1/me'));

  Future<DeviceChild> deviceMe() async =>
      DeviceChild.fromJson(await _api.get('/v1/device/me'));

  /// Отзывает сессию на сервере (если есть сеть) и стирает токены локально.
  Future<void> logout() async {
    final t = await _storage.read();
    if (t != null) {
      try {
        await _api.post('/v1/auth/logout', body: {'refresh_token': t.refresh});
      } on ApiException {
        // Сессия всё равно будет удалена локально.
      }
    }
    await _storage.clear();
  }

  Future<void> _saveTokens(Map<String, dynamic> t, SessionRole role) =>
      _storage.save(
        SessionTokens(
          access: t['access_token'] as String,
          refresh: t['refresh_token'] as String,
          role: role,
        ),
      );
}
