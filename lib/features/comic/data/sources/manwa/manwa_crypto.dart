import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart';

class ManwaCrypto {
  static const String _tokenSalt = 'jsdaghuiaonfyudsfnkgjdfkdd';
  static const String _keySalt = ',noiusdfy73osadjap012njdsfn';

  /// Generates the necessary tokens for headers.
  /// Returns a Map with 'devid' and 'x-token'.
  static Map<String, String> generateTokens() {
    final devid = DateTime.now().millisecondsSinceEpoch.toString();
    final tokenRaw = '$devid,$_tokenSalt';
    final xToken = md5.convert(utf8.encode(tokenRaw)).toString();

    return {
      'devid': devid,
      'x-token': xToken,
    };
  }

  /// Decrypts and decodes the raw encrypted Base64 response from Manwa API into JSON (`Map` or `List`).
  ///
  /// Validates `jsonDecode` on each candidate seed so a coincidental valid PKCS7 padding byte
  /// on the wrong key never short-circuits before trying the next seed.
  static dynamic decryptJson(
    String rawResponse,
    String xToken,
    String devid,
  ) {
    final cleanedStr = _cleanEncryptedPayload(rawResponse);
    if (cleanedStr.isEmpty) return null;

    final Encrypted encrypted;
    try {
      encrypted = Encrypted.fromBase64(cleanedStr);
    } catch (_) {
      return null;
    }

    for (final seed in [xToken, devid]) {
      try {
        final keyStr = md5.convert(utf8.encode('$seed$_keySalt')).toString();
        final key = Key.fromUtf8(keyStr);
        final encrypter =
            Encrypter(AES(key, mode: AESMode.ecb, padding: 'PKCS7'));

        final plainText = encrypter.decrypt(encrypted, iv: IV.fromLength(16));
        final decoded = jsonDecode(plainText);
        if (decoded is Map || decoded is List) {
          return decoded;
        }
      } catch (_) {
        continue;
      }
    }

    return null;
  }

  /// Decrypts the raw response string from Manwa API into plaintext.
  static String? decryptData(
    String rawResponse,
    String xToken,
    String devid,
  ) {
    final cleanedStr = _cleanEncryptedPayload(rawResponse);
    if (cleanedStr.isEmpty) return null;

    final Encrypted encrypted;
    try {
      encrypted = Encrypted.fromBase64(cleanedStr);
    } catch (_) {
      return null;
    }

    for (final seed in [xToken, devid]) {
      try {
        final keyStr = md5.convert(utf8.encode('$seed$_keySalt')).toString();
        final key = Key.fromUtf8(keyStr);
        final encrypter =
            Encrypter(AES(key, mode: AESMode.ecb, padding: 'PKCS7'));

        final plainText = encrypter.decrypt(encrypted, iv: IV.fromLength(16));
        return plainText;
      } catch (_) {
        continue;
      }
    }

    return null;
  }

  static String _cleanEncryptedPayload(String rawResponse) {
    String cleaned = rawResponse.trim();
    if (cleaned.startsWith('"') && cleaned.endsWith('"') && cleaned.length >= 2) {
      cleaned = cleaned.substring(1, cleaned.length - 1);
    }
    return cleaned.replaceAll(r'\/', '/').replaceAll(r'\', '');
  }

  /// Decrypts the encrypted image bytes using AES-128-CBC.
  static Uint8List? decryptImageBytes(Uint8List encryptedBytes) {
    try {
      final key = Key.fromUtf8('my2ecret782ecret');
      final iv = IV.fromUtf8('my2ecret782ecret');
      final encrypter =
          Encrypter(AES(key, mode: AESMode.cbc, padding: 'PKCS7'));

      final encrypted = Encrypted(encryptedBytes);
      final decrypted = encrypter.decryptBytes(encrypted, iv: iv);
      return Uint8List.fromList(decrypted);
    } catch (_) {
      return null;
    }
  }
}
