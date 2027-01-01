import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:http/http.dart' as http;

import '../models/backup.dart';
import 'backup_service.dart';
import 'extension_adapters.dart';

/// Encrypted cross-device backup & optional self-hosted HTTPS/LAN sync.
///
/// Uses AES-256-GCM with PBKDF2-HMAC-SHA256 key derivation (`100_000`
/// iterations) via `package:cryptography` (Web Crypto API in browsers, native
/// accelerated on mobile/macOS, pure Dart fallback elsewhere).
/// Zero central accounts, zero telemetry, zero paywall.
class EncryptedSyncService {
  EncryptedSyncService({http.Client? client, this.iterations = 100000})
      : _client = client;

  static const String envelopeFormat = 'novelreader-r-enc-v1';
  static const int _saltLength = 16;

  final http.Client? _client;
  final int iterations;

  static final _cipher = AesGcm.with256bits();

  Future<SecretKey> _deriveKey(String passphrase, List<int> salt) {
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    return pbkdf2.deriveKeyFromPassword(
      password: passphrase,
      nonce: salt,
    );
  }

  static List<int> _randomBytes(int length) {
    final rng = Random.secure();
    return List<int>.generate(length, (_) => rng.nextInt(256));
  }

  /// Encrypts an [AppBackup] into a portable JSON envelope string.
  Future<String> encryptBackup(AppBackup backup, String passphrase) async {
    final pw = passphrase.trim();
    if (pw.length < 4) {
      throw ArgumentError('Passphrase must be at least 4 characters.');
    }
    final plainJson = BackupService.encodeBackup(backup);
    final salt = _randomBytes(_saltLength);
    final nonce = _cipher.newNonce();
    final key = await _deriveKey(pw, salt);
    final box = await _cipher.encrypt(
      utf8.encode(plainJson),
      secretKey: key,
      nonce: nonce,
    );
    return jsonEncode({
      'format': envelopeFormat,
      'iterations': iterations,
      'salt': base64Encode(salt),
      'nonce': base64Encode(box.nonce),
      'mac': base64Encode(box.mac.bytes),
      'ciphertext': base64Encode(box.cipherText),
    });
  }

  /// Decrypts and decodes an encrypted envelope JSON string back into [AppBackup].
  Future<AppBackup> decryptBackup(String envelopeJson, String passphrase) async {
    final pw = passphrase.trim();
    if (pw.isEmpty) {
      throw ArgumentError('Enter your sync passphrase.');
    }
    final raw = jsonDecode(envelopeJson);
    if (raw is! Map || raw['format'] != envelopeFormat) {
      throw const FormatException('Not a valid NovelReader-R encrypted sync bundle.');
    }
    final iters = (raw['iterations'] as num?)?.toInt() ?? iterations;
    final salt = base64Decode(raw['salt'] as String);
    final nonce = base64Decode(raw['nonce'] as String);
    final macBytes = base64Decode(raw['mac'] as String);
    final cipherText = base64Decode(raw['ciphertext'] as String);

    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iters.clamp(1000, 600000),
      bits: 256,
    );
    final key = await pbkdf2.deriveKeyFromPassword(password: pw, nonce: salt);
    final box = SecretBox(cipherText, nonce: nonce, mac: Mac(macBytes));
    try {
      final clearBytes = await _cipher.decrypt(box, secretKey: key);
      return BackupService.decodeBackup(utf8.decode(clearBytes));
    } catch (_) {
      throw StateError('Decryption failed — check passphrase or file integrity.');
    }
  }

  /// Uploads an encrypted backup to a user-provided WebDAV/HTTPS endpoint (HTTP PUT).
  Future<void> pushToEndpoint({
    required Uri endpoint,
    required String passphrase,
    required AppBackup backup,
    String? bearerOrBasicAuth,
  }) async {
    if (!isAllowedOpdsEndpoint(endpoint)) {
      throw StateError('Remote sync endpoints must use HTTPS (plain HTTP is allowed only on LAN/localhost).');
    }
    final envelope = await encryptBackup(backup, passphrase);
    final client = _client ?? http.Client();
    final headers = <String, String>{
      'Content-Type': 'application/json; charset=utf-8',
      if (bearerOrBasicAuth != null && bearerOrBasicAuth.trim().isNotEmpty)
        'Authorization': bearerOrBasicAuth.trim(),
    };
    final resp = await client
        .put(endpoint, headers: headers, body: envelope)
        .timeout(const Duration(seconds: 25));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw StateError('Sync upload failed with HTTP ${resp.statusCode}.');
    }
  }

  /// Downloads and decrypts a backup envelope from a user-provided endpoint (HTTP GET).
  Future<AppBackup> pullFromEndpoint({
    required Uri endpoint,
    required String passphrase,
    String? bearerOrBasicAuth,
  }) async {
    if (!isAllowedOpdsEndpoint(endpoint)) {
      throw StateError('Remote sync endpoints must use HTTPS (plain HTTP is allowed only on LAN/localhost).');
    }
    final client = _client ?? http.Client();
    final headers = <String, String>{
      if (bearerOrBasicAuth != null && bearerOrBasicAuth.trim().isNotEmpty)
        'Authorization': bearerOrBasicAuth.trim(),
    };
    final resp = await client
        .get(endpoint, headers: headers)
        .timeout(const Duration(seconds: 25));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw StateError('Sync download failed with HTTP ${resp.statusCode}.');
    }
    return decryptBackup(utf8.decode(resp.bodyBytes), passphrase);
  }
}
