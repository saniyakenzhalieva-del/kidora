import 'package:equatable/equatable.dart';

import '../../../core/network/api_client.dart';

class PairingCode extends Equatable {
  const PairingCode({required this.code, required this.expiresAt});

  factory PairingCode.fromJson(Map<String, dynamic> j) => PairingCode(
    code: j['code'] as String,
    expiresAt: DateTime.parse(j['expires_at'] as String).toLocal(),
  );

  final String code;
  final DateTime expiresAt;

  /// «482913» → «482 913» для удобного чтения вслух.
  String get pretty =>
      code.length == 6 ? '${code.substring(0, 3)} ${code.substring(3)}' : code;

  @override
  List<Object?> get props => [code, expiresAt];
}

class ChildSummary extends Equatable {
  const ChildSummary({
    required this.id,
    required this.name,
    required this.paired,
    this.birthDate,
    this.deviceName,
    this.pairedAt,
    this.phone,
    this.pairingCode,
    this.lastSeenAt,
    this.battery,
    this.zoneName,
    this.unreadAlerts = 0,
    this.sosActive = false,
  });

  factory ChildSummary.fromJson(Map<String, dynamic> j) {
    final loc = j['last_location'] as Map<String, dynamic>?;
    final zone = j['current_zone'] as Map<String, dynamic>?;
    final code = j['pairing_code'] as Map<String, dynamic>?;
    final birth = j['birth_date'] as String?;
    return ChildSummary(
      id: j['id'] as String,
      name: j['name'] as String,
      paired: j['paired'] as bool? ?? false,
      birthDate: birth == null ? null : DateTime.parse(birth),
      deviceName: j['device_name'] as String?,
      phone: j['phone'] as String?,
      pairedAt: j['paired_at'] == null
          ? null
          : DateTime.parse(j['paired_at'] as String),
      pairingCode: code == null ? null : PairingCode.fromJson(code),
      lastSeenAt: loc == null
          ? null
          : DateTime.parse(loc['recorded_at'] as String).toLocal(),
      battery: (loc?['battery'] as num?)?.toInt(),
      zoneName: zone?['name'] as String?,
      unreadAlerts: (j['unread_alerts'] as num?)?.toInt() ?? 0,
      sosActive: j['sos_active'] as bool? ?? false,
    );
  }

  final String id;
  final String name;
  final bool paired;
  final DateTime? birthDate;
  final String? deviceName;

  /// Когда подключено текущее устройство; меняется при каждом новом коде.
  final DateTime? pairedAt;

  /// Номер телефона ребёнка — родитель звонит по нему из списка.
  final String? phone;
  final PairingCode? pairingCode;
  final DateTime? lastSeenAt;
  final int? battery;
  final String? zoneName;
  final int unreadAlerts;
  final bool sosActive;

  int? get age {
    final b = birthDate;
    if (b == null) return null;
    final now = DateTime.now();
    var a = now.year - b.year;
    if (now.month < b.month || (now.month == b.month && now.day < b.day)) a--;
    return a;
  }

  @override
  List<Object?> get props => [
    id,
    name,
    paired,
    birthDate,
    deviceName,
    pairedAt,
    phone,
    pairingCode,
    lastSeenAt,
    battery,
    zoneName,
    unreadAlerts,
    sosActive,
  ];
}

class ChildrenRepository {
  ChildrenRepository(this._api);

  final ApiClient _api;

  Future<List<ChildSummary>> list() async {
    final res = await _api.get('/v1/children');
    return [
      for (final c in res['children'] as List<dynamic>)
        ChildSummary.fromJson(c as Map<String, dynamic>),
    ];
  }

  Future<ChildSummary> get(String id) async =>
      ChildSummary.fromJson(await _api.get('/v1/children/$id'));

  Future<ChildSummary> create({
    required String name,
    DateTime? birthDate,
    String phone = '',
  }) async {
    final res = await _api.post(
      '/v1/children',
      body: {
        'name': name,
        'phone': phone,
        if (birthDate != null)
          'birth_date':
              '${birthDate.year.toString().padLeft(4, '0')}-${birthDate.month.toString().padLeft(2, '0')}-${birthDate.day.toString().padLeft(2, '0')}',
      },
    );
    return ChildSummary.fromJson(res);
  }

  Future<PairingCode> newCode(String id) async =>
      PairingCode.fromJson(await _api.post('/v1/children/$id/pairing-code'));

  Future<void> delete(String id) => _api.delete('/v1/children/$id');
}
