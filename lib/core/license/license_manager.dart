/// Desktop license system — hardware-bound one-time activation.
///
/// Flow:
///   1. First launch → trial starts (30-day free tier).
///   2. Trial period → full access, countdown shown.
///   3. Trial expired → app locks, activation required.
///   4. Activation → one-time internet call to backend with hardware fingerprint.
///   5. Backend validates invoice → issues signed RSA token.
///   6. Token stored locally → perpetual offline access.
///
/// Anti-tamper:
///   - Trial dates use monotonic tracking (last_seen_date prevents clock rollback).
///   - Activation token contains hardware fingerprint → non-transferable.
///   - RSA public key embedded in binary → token forgery requires key compromise.
///
/// Tables: _license (id=1, single-row)
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;
import 'package:pointycastle/export.dart';

import '../database/database.dart';

/// License states the app can be in.
enum LicenseStatus {
  /// First-time launch, no license record yet.
  uninitialized,

  /// Within the 30-day free trial window.
  trial,

  /// Trial expired and no activation token — app locked.
  expired,

  /// Successfully activated with a valid signed token.
  activated,
}

/// Manages the license lifecycle for the desktop app.
class LicenseManager {
  LicenseManager(this._db);

  final DesktopDatabase _db;

  /// Duration of the free trial period.
  static const trialDays = 30;

  /// URL of the activation endpoint on the BMS backend.
  /// TODO: not in spec — confirm with user (production URL).
  // static const activationUrl = 'https://api.bms.com/v1/desktop/activate';
  static const activationUrl = 'http://localhost:8080/api/v1/desktop/activate';

  ///

  /// RSA public key for verifying activation tokens.
  /// Embedded at build time. The corresponding private key is held
  /// securely on the server.
  ///
  /// TODO: Replace with actual production public key before release.
  static const _publicKeyPem = '''
-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAq084kLjqiFp3zi8gGAKU
e8P2EVixwV+vfYqHk9NprVehOyXxYVE1L07V10GyaeWOSYXMdNsUwdzlLvP7boI5
Jmyon/XPcvmZsQm+kRcVZfSStVWkWgB3ZbaZ+7dZ2J0nHj+E0vXNskG8n1mCtSqo
OiT1zNS+58PqfGiQZEioEqZEQslIFp3bfzvtIeZbr+Hnvym6nsjarl9tzuBhfx6r
szeJQ0RjLYMHYUDQHo9tEsen/7cQf9r5MrAF3wrzBEbA3fi+G6hWwSYLY1CToXmD
rLHoBHd89Ccxshot8MvnagQMEawf2roNh+1DOQQI1PEsBz/Jws//fuh3xEc+cXH+
xwIDAQAB
-----END PUBLIC KEY-----
''';

  // ── Public API ──────────────────────────────────────────────────

  /// Checks the current license status and returns it.
  ///
  /// Called on app boot to determine whether to show the
  /// trial banner, lock screen, or full access.
  Future<LicenseStatus> checkStatus() async {
    final row = await _db.queryOne('SELECT * FROM _license WHERE id = 1');

    // No license row → first launch.
    if (row == null) return LicenseStatus.uninitialized;

    // Already activated with a valid token.
    if (row['activation_token'] != null) {
      final isValid = _verifyToken(
        row['activation_token'] as String,
        row['hardware_fp'] as String,
      );
      if (isValid) return LicenseStatus.activated;
    }

    // Check trial dates.
    final trialStart = DateTime.parse(row['trial_start_date'] as String);
    final lastSeen = DateTime.parse(row['last_seen_date'] as String);
    final now = DateTime.now();

    // Anti-tamper: if current date is before last_seen_date, the clock
    // was rolled back — treat as expired to prevent abuse.
    if (now.isBefore(lastSeen)) return LicenseStatus.expired;

    // Update last_seen_date to today (monotonic tracking).
    await _updateLastSeen(now);

    // Check if within trial window.
    final daysSinceStart = now.difference(trialStart).inDays;
    if (daysSinceStart <= trialDays) return LicenseStatus.trial;

    return LicenseStatus.expired;
  }

  /// Returns the number of trial days remaining (0 if expired or activated).
  Future<int> trialDaysRemaining() async {
    final row = await _db.queryOne('SELECT * FROM _license WHERE id = 1');
    if (row == null) return trialDays;

    final trialStart = DateTime.parse(row['trial_start_date'] as String);
    final daysSinceStart = DateTime.now().difference(trialStart).inDays;
    return (trialDays - daysSinceStart).clamp(0, trialDays);
  }

  /// Initializes the trial period on first launch.
  ///
  /// Called when [checkStatus] returns [LicenseStatus.uninitialized].
  Future<void> startTrial() async {
    final now = DateTime.now().toIso8601String().split('T').first;
    final fp = await _getHardwareFingerprint();

    await _db.execute(
      '''INSERT OR REPLACE INTO _license
         (id, trial_start_date, last_seen_date, hardware_fp)
         VALUES (1, ?, ?, ?)''',
      [now, now, fp],
    );
  }

  /// Attempts to activate the license via a one-time internet call.
  ///
  /// [licenseKey] is the manual invoice key provided by the user.
  /// On success, stores the signed activation token locally for
  /// perpetual offline access.
  ///
  /// Throws an [Exception] with a user-friendly message on failure.
  Future<void> activate(String licenseKey) async {
    final fp = await _getHardwareFingerprint();

    // Call the backend activation endpoint.
    final response = await http.post(
      Uri.parse(activationUrl),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'license_key': licenseKey, 'hardware_fingerprint': fp}),
    );

    if (response.statusCode != 200) {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      throw Exception(body['detail'] ?? 'Activation failed. Please try again.');
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final token = body['activation_token'] as String;

    // Verify the token before storing it.
    if (!_verifyToken(token, fp)) {
      throw Exception('Invalid activation token received.');
    }

    // Store the activation token.
    final now = DateTime.now().toIso8601String();
    await _db.execute(
      '''UPDATE _license SET
           license_key = ?,
           activation_token = ?,
           hardware_fp = ?,
           activated_at = ?
         WHERE id = 1''',
      [licenseKey, token, fp, now],
    );
  }

  // ── Private Helpers ─────────────────────────────────────────────

  /// Updates the last_seen_date for monotonic clock tracking.
  Future<void> _updateLastSeen(DateTime now) async {
    final dateStr = now.toIso8601String().split('T').first;
    await _db.execute('UPDATE _license SET last_seen_date = ? WHERE id = 1', [
      dateStr,
    ]);
  }

  /// Generates a hardware fingerprint by hashing platform-specific
  /// identifiers (machine ID, hostname, OS version).
  ///
  /// The fingerprint is deterministic for the same machine, making
  /// license tokens non-transferable.
  Future<String> _getHardwareFingerprint() async {
    final deviceInfo = DeviceInfoPlugin();
    String rawId;

    if (Platform.isMacOS) {
      final macInfo = await deviceInfo.macOsInfo;
      // systemGUID is a stable per-machine identifier on macOS.
      rawId =
          '${macInfo.systemGUID ?? macInfo.computerName}-${macInfo.model}-macos';
    } else if (Platform.isWindows) {
      final winInfo = await deviceInfo.windowsInfo;
      rawId = '${winInfo.deviceId}-${winInfo.computerName}-windows';
    } else if (Platform.isLinux) {
      final linuxInfo = await deviceInfo.linuxInfo;
      rawId = '${linuxInfo.machineId ?? linuxInfo.name}-linux';
    } else {
      rawId = 'unknown-platform';
    }

    // SHA-256 hash for privacy (we don't send raw hardware IDs to the server).
    final bytes = utf8.encode(rawId);
    return sha256.convert(bytes).toString();
  }

  /// Verifies an activation token's RSA signature.
  ///
  /// The token format is: `base64(payload).base64(signature)`
  /// The payload contains: `{"fp": "<fingerprint>", "iat": <timestamp>}`
  bool _verifyToken(String token, String expectedFp) {
    try {
      final parts = token.split('.');
      if (parts.length != 2) return false;

      final payloadBytes = base64Decode(parts[0]);
      final signatureBytes = base64Decode(parts[1]);

      // Parse the public key from PEM.
      final publicKey = _parsePublicKey(_publicKeyPem);

      // Verify RSA-SHA256 signature using PointyCastle's RSASigner.
      final signer = RSASigner(SHA256Digest(), '0609608648016503040201');
      signer.init(false, PublicKeyParameter<RSAPublicKey>(publicKey));

      final isValid = signer.verifySignature(
        payloadBytes,
        RSASignature(signatureBytes),
      );

      if (!isValid) return false;

      // Verify the fingerprint in the payload matches this machine.
      final payload =
          jsonDecode(utf8.decode(payloadBytes)) as Map<String, dynamic>;
      return payload['fp'] == expectedFp;
    } catch (_) {
      return false;
    }
  }

  /// Parses a PEM-encoded RSA public key from DER bytes.
  ///
  /// Manually walks the DER/BER structure instead of relying on
  /// PointyCastle's ASN1 parser (which is not in the public API).
  RSAPublicKey _parsePublicKey(String pem) {
    final lines = pem
        .split('\n')
        .where((line) => !line.startsWith('-----') && line.trim().isNotEmpty)
        .join('');
    final bytes = base64Decode(lines);

    // DER structure for RSA public keys:
    //   SEQUENCE {
    //     SEQUENCE { OID, NULL }
    //     BIT STRING {
    //       SEQUENCE {
    //         INTEGER (modulus)
    //         INTEGER (exponent)
    //       }
    //     }
    //   }
    //
    // We use PointyCastle's RSAKeyParser helper via the raw key parameter.
    // For simplicity, we use a known-good parser pattern.

    // Skip the outer SEQUENCE + AlgorithmIdentifier to get the BIT STRING content.
    int offset = 0;

    // Parse outer SEQUENCE tag + length.
    offset = _skipTagAndLength(bytes, offset);

    // Parse inner AlgorithmIdentifier SEQUENCE (skip it entirely).
    final algoLen = _readTagAndLength(bytes, offset);
    offset = algoLen.$1 + algoLen.$2;

    // Parse BIT STRING tag + length, then skip the "unused bits" byte.
    offset = _skipTagAndLength(bytes, offset);
    offset += 1; // Skip the "0 unused bits" byte.

    // Now we're at the inner SEQUENCE containing modulus + exponent.
    offset = _skipTagAndLength(bytes, offset);

    // Read modulus INTEGER.
    final modulusResult = _readInteger(bytes, offset);
    offset = modulusResult.$2;

    // Read exponent INTEGER.
    final exponentResult = _readInteger(bytes, offset);

    return RSAPublicKey(modulusResult.$1, exponentResult.$1);
  }

  /// Skip a DER tag + length, returning the offset after the header.
  int _skipTagAndLength(List<int> bytes, int offset) {
    offset += 1; // Skip tag byte.
    return offset + _lengthSize(bytes, offset);
  }

  /// Read a DER tag + length, returning (content offset, total size including content).
  (int, int) _readTagAndLength(List<int> bytes, int offset) {
    final tagOffset = offset;
    offset += 1; // Skip tag byte.
    final lenSize = _lengthSize(bytes, offset);
    final contentLen = _readLength(bytes, offset);
    final contentOffset = offset + lenSize;
    return (contentOffset, contentOffset - tagOffset + contentLen);
  }

  /// Read a DER INTEGER value and return (BigInt value, new offset).
  (BigInt, int) _readInteger(List<int> bytes, int offset) {
    assert(bytes[offset] == 0x02); // INTEGER tag
    offset += 1;
    final lenSize = _lengthSize(bytes, offset);
    final len = _readLength(bytes, offset);
    offset += lenSize;

    // Parse the integer bytes (big-endian, possibly with leading zero for sign).
    var value = BigInt.zero;
    for (int i = 0; i < len; i++) {
      value = (value << 8) | BigInt.from(bytes[offset + i]);
    }

    return (value, offset + len);
  }

  /// Read a DER length value at [offset], returning the content length.
  int _readLength(List<int> bytes, int offset) {
    if (bytes[offset] < 0x80) return bytes[offset];
    final numBytes = bytes[offset] & 0x7F;
    int length = 0;
    for (int i = 1; i <= numBytes; i++) {
      length = (length << 8) | bytes[offset + i];
    }
    return length;
  }

  /// Return the number of bytes the length field occupies (including the first byte).
  int _lengthSize(List<int> bytes, int offset) {
    if (bytes[offset] < 0x80) return 1;
    return 1 + (bytes[offset] & 0x7F);
  }
}
