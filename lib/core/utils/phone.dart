import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Символы, которые можно вводить в поле телефона.
final phoneInputFormatters = <TextInputFormatter>[
  FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ()-]')),
  LengthLimitingTextInputFormatter(20),
];

/// Простая проверка до отправки на сервер (там — окончательная нормализация).
bool looksLikePhone(String raw) {
  final digits = raw.replaceAll(RegExp(r'\D'), '');
  return digits.length >= 10 && digits.length <= 15;
}

/// «+77011112233» → «+7 701 111 22 33».
String formatPhone(String p) {
  final m = RegExp(r'^\+7(\d{3})(\d{3})(\d{2})(\d{2})$').firstMatch(p);
  if (m == null) return p;
  return '+7 ${m[1]} ${m[2]} ${m[3]} ${m[4]}';
}

/// Открывает системную звонилку. На симуляторе и планшетах без SIM звонить
/// нечем — тогда показываем номер, чтобы набрать вручную.
Future<void> callPhone(BuildContext context, String phone) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  var ok = false;
  try {
    ok = await launchUrl(Uri(scheme: 'tel', path: phone));
  } on PlatformException {
    ok = false;
  }
  if (!ok) {
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Не удалось открыть звонок. Наберите вручную: ${formatPhone(phone)}',
          ),
        ),
      );
  }
}
