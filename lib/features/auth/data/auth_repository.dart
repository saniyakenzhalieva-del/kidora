import 'package:equatable/equatable.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';

class ParentUser extends Equatable {
  const ParentUser({
    required this.id,
    required this.login,
    required this.name,
    this.phone,
  });

  factory ParentUser.fromJson(Map<String, dynamic> j) => ParentUser(
    id: j['id'] as String,
    login: j['login'] as String,
    name: j['name'] as String,
    phone: j['phone'] as String?,
  );

  final String id;
  final String login;
  final String name;

  /// Номер, по которому ребёнок звонит из своего приложения.
  final String? phone;

  @override
  List<Object?> get props => [id, login, name, phone];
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
    required String login,
    required String password,
    String name = '',
    String phone = '',
  }) async {
    final res = await _api.post(
      '/v1/auth/register',
      auth: false,
      body: {
        'login': login,
        'password': password,
        'name': name,
        'phone': phone,
      },
    );
    await _saveTokens(
      res['tokens'] as Map<String, dynamic>,
      SessionRole.parent,
    );
    return ParentUser.fromJson(res['user'] as Map<String, dynamic>);
  }

  Future<ParentUser> login({
    required String login,
    required String password,
  }) async {
    final res = await _api.post(
      '/v1/auth/login',
      auth: false,
      body: {'login': login, 'password': password},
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

  /// Меняет номер родителя; пустая строка — удалить номер.
  Future<ParentUser> updatePhone(String phone) async =>
      ParentUser.fromJson(await _api.patch('/v1/me', body: {'phone': phone}));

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
