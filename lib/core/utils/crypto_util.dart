import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

String generateSalt() {
  final r = Random.secure();
  return List.generate(16, (_) => r.nextInt(256))
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join();
}

String hashPassword(String password, String salt) {
  final bytes = utf8.encode('$password$salt');
  return sha256.convert(bytes).toString();
}
