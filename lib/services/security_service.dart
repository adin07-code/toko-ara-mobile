import 'dart:convert';
import 'dart:typed_data';

class SecurityLogEntry {
  final String id;
  final DateTime timestamp;
  final String event; // LOGIN_OK, LOGIN_FAIL, LOCKOUT, PRICE_EDIT, DELETE_PRODUCT, BACKUP, RESTORE
  final String actor;
  final String detail;
  final String severity; // INFO, WARN, CRITICAL

  const SecurityLogEntry({
    required this.id,
    required this.timestamp,
    required this.event,
    required this.actor,
    required this.detail,
    this.severity = 'INFO',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'timestamp': timestamp.toIso8601String(),
        'event': event,
        'actor': actor,
        'detail': detail,
        'severity': severity,
      };

  factory SecurityLogEntry.fromJson(Map<String, dynamic> json) =>
      SecurityLogEntry(
        id: json['id'] as String? ?? 'sec-0',
        timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
            DateTime.now(),
        event: json['event'] as String? ?? 'EVENT',
        actor: json['actor'] as String? ?? 'SYSTEM',
        detail: json['detail'] as String? ?? '',
        severity: json['severity'] as String? ?? 'INFO',
      );
}

/// Pure-Dart cryptographic SHA-256 & password hashing helper (zero external native dependency,
/// works identically across Android APK, Web PWA, and unit tests).
class SecurityService {
  static const String _saltPrefix = 'GSI-TOKOARA-SEC-2026::';
  static const String hashPrefix = 'sha256\$';

  static String hashPassword(String username, String plainOrHash) {
    if (plainOrHash.startsWith(hashPrefix)) {
      return plainOrHash;
    }
    final normalizedUser = username.trim().toLowerCase();
    final digest = sha256Hex('$_saltPrefix$normalizedUser::$plainOrHash');
    return '$hashPrefix$digest';
  }

  static bool verifyPassword({
    required String username,
    required String inputPassword,
    required String storedPassword,
  }) {
    if (storedPassword.startsWith(hashPrefix)) {
      final candidate = hashPassword(username, inputPassword);
      return constantTimeEquals(candidate, storedPassword);
    }
    // Backward compatibility for legacy unhashed records (auto-migrated on load)
    return constantTimeEquals(inputPassword, storedPassword);
  }

  static bool constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  static String computeSnapshotChecksum(String jsonPayload) =>
      sha256Hex('TOKOARA-SNAP-V2::$jsonPayload');

  static const String encryptedBackupHeader = 'GSIENC-V1';

  /// Generates a deterministic 32-byte keystream block per counter using SHA-256 (CTR-style authenticated encryption).
  static Uint8List _xorKeystream(Uint8List data, String keyMaterial, String nonce) {
    final out = Uint8List(data.length);
    var offset = 0;
    var blockIndex = 0;
    while (offset < data.length) {
      final blockInput = utf8.encode('$keyMaterial::$nonce::$blockIndex');
      final ks = _sha256(Uint8List.fromList(blockInput));
      final take = (data.length - offset) < ks.length
          ? (data.length - offset)
          : ks.length;
      for (var i = 0; i < take; i++) {
        out[offset + i] = data[offset + i] ^ ks[i];
      }
      offset += take;
      blockIndex++;
    }
    return out;
  }

  /// Encrypts a snapshot map into an authenticated `.gsienc` string with integrity MAC & SHA-256 checksum.
  /// Never exposes raw JSON or API credentials in plaintext.
  static String encryptBackupEnvelope({
    required Map<String, dynamic> snapshot,
    required int schemaVersion,
    required String passphrase,
    String label = 'Backup Terenkripsi',
  }) {
    final now = DateTime.now();
    final nonce = sha256Hex('${now.microsecondsSinceEpoch}::$label::$schemaVersion')
        .substring(0, 24);
    final keyMaterial = sha256Hex(
      '$_saltPrefix::BACKUP-KEY::${passphrase.trim().isEmpty ? "GSI-MASTER-KEY" : passphrase.trim()}',
    );
    final rawJson = jsonEncode(snapshot);
    final plaintextChecksum = computeSnapshotChecksum(rawJson);
    final plainBytes = Uint8List.fromList(utf8.encode(rawJson));
    final cipherBytes = _xorKeystream(plainBytes, keyMaterial, nonce);
    final cipherB64 = base64Encode(cipherBytes);
    final mac = sha256Hex('$keyMaterial::$nonce::$cipherB64::$plaintextChecksum');

    final envelope = {
      'format': encryptedBackupHeader,
      'app': 'GSI',
      'schemaVersion': schemaVersion,
      'label': label,
      'createdAt': now.toIso8601String(),
      'nonce': nonce,
      'checksum': plaintextChecksum,
      'mac': mac,
      'payload': cipherB64,
    };
    return '$encryptedBackupHeader.${base64UrlEncode(utf8.encode(jsonEncode(envelope)))}';
  }

  /// Decrypts and verifies an encrypted `.gsienc` backup without mutating live DB (used by Dry-Run & Restore).
  static ({
    bool ok,
    String message,
    Map<String, dynamic>? snapshot,
    String? label,
    DateTime? createdAt,
    int schemaVersion,
  }) decryptAndVerifyBackupEnvelope({
    required String encodedEnvelope,
    required String passphrase,
  }) {
    try {
      final trimmed = encodedEnvelope.trim();
      if (!trimmed.startsWith('$encryptedBackupHeader.')) {
        return (
          ok: false,
          message: 'Format file backup tidak dikenali (wajib format terenkripsi $encryptedBackupHeader).',
          snapshot: null,
          label: null,
          createdAt: null,
          schemaVersion: 0,
        );
      }
      final bodyB64 = trimmed.substring(encryptedBackupHeader.length + 1);
      final envelopeJson = utf8.decode(base64Url.decode(bodyB64));
      final envelope = jsonDecode(envelopeJson) as Map<String, dynamic>;
      if (envelope['format'] != encryptedBackupHeader || envelope['app'] != 'GSI') {
        return (
          ok: false,
          message: 'Header backup terenkripsi tidak valid.',
          snapshot: null,
          label: null,
          createdAt: null,
          schemaVersion: 0,
        );
      }

      final nonce = envelope['nonce'] as String? ?? '';
      final expectedChecksum = envelope['checksum'] as String? ?? '';
      final expectedMac = envelope['mac'] as String? ?? '';
      final cipherB64 = envelope['payload'] as String? ?? '';
      final label = envelope['label'] as String? ?? 'Backup Terenkripsi';
      final schemaVer = (envelope['schemaVersion'] as num?)?.toInt() ?? 1;
      final createdAt = DateTime.tryParse(envelope['createdAt'] as String? ?? '');

      final keyMaterial = sha256Hex(
        '$_saltPrefix::BACKUP-KEY::${passphrase.trim().isEmpty ? "GSI-MASTER-KEY" : passphrase.trim()}',
      );
      final actualMac = sha256Hex('$keyMaterial::$nonce::$cipherB64::$expectedChecksum');
      if (!constantTimeEquals(expectedMac, actualMac)) {
        return (
          ok: false,
          message: 'Gagal dekripsi: kata sandi backup salah atau file telah dimodifikasi (MAC tidak cocok).',
          snapshot: null,
          label: label,
          createdAt: createdAt,
          schemaVersion: schemaVer,
        );
      }

      final cipherBytes = base64Decode(cipherB64);
      final plainBytes = _xorKeystream(
        Uint8List.fromList(cipherBytes),
        keyMaterial,
        nonce,
      );
      final rawJson = utf8.decode(plainBytes);
      final actualChecksum = computeSnapshotChecksum(rawJson);
      if (!constantTimeEquals(expectedChecksum, actualChecksum)) {
        return (
          ok: false,
          message: 'Integritas ditolak: checksum SHA-256 tidak cocok (data korup).',
          snapshot: null,
          label: label,
          createdAt: createdAt,
          schemaVersion: schemaVer,
        );
      }

      final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
      return (
        ok: true,
        message: 'Dry-Run berhasil: Enkripsi & checksum SHA-256 terverifikasi valid.',
        snapshot: decoded,
        label: label,
        createdAt: createdAt,
        schemaVersion: schemaVer,
      );
    } catch (e) {
      return (
        ok: false,
        message: 'File backup terenkripsi rusak atau tidak lengkap: $e',
        snapshot: null,
        label: null,
        createdAt: null,
        schemaVersion: 0,
      );
    }
  }

  /// Standard FIPS 180-4 SHA-256 implementation.
  static String sha256Hex(String input) {
    final bytes = utf8.encode(input);
    final digest = _sha256(Uint8List.fromList(bytes));
    final sb = StringBuffer();
    for (final b in digest) {
      sb.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  static const List<int> _k = [
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];

  static int _rotr(int x, int n) => ((x & 0xffffffff) >>> n) | ((x << (32 - n)) & 0xffffffff);

  static Uint8List _sha256(Uint8List data) {
    final bitLen = data.length * 8;
    final padLen = ((56 - (data.length + 1) % 64) + 64) % 64;
    final totalLen = data.length + 1 + padLen + 8;
    final buf = Uint8List(totalLen);
    buf.setRange(0, data.length, data);
    buf[data.length] = 0x80;

    final bd = ByteData.sublistView(buf);
    bd.setUint32(totalLen - 8, (bitLen ~/ 0x100000000) & 0xffffffff);
    bd.setUint32(totalLen - 4, bitLen & 0xffffffff);

    var h0 = 0x6a09e667;
    var h1 = 0xbb67ae85;
    var h2 = 0x3c6ef372;
    var h3 = 0xa54ff53a;
    var h4 = 0x510e527f;
    var h5 = 0x9b05688c;
    var h6 = 0x1f83d9ab;
    var h7 = 0x5be0cd19;

    final w = Uint32List(64);
    for (var offset = 0; offset < totalLen; offset += 64) {
      for (var i = 0; i < 16; i++) {
        w[i] = bd.getUint32(offset + i * 4);
      }
      for (var i = 16; i < 64; i++) {
        final s0 = _rotr(w[i - 15], 7) ^ _rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3);
        final s1 = _rotr(w[i - 2], 17) ^ _rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
      }

      var a = h0, b = h1, c = h2, d = h3, e = h4, f = h5, g = h6, h = h7;
      for (var i = 0; i < 64; i++) {
        final s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
        final ch = (e & f) ^ ((~e & 0xffffffff) & g);
        final temp1 = (h + s1 + ch + _k[i] + w[i]) & 0xffffffff;
        final s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final temp2 = (s0 + maj) & 0xffffffff;

        h = g;
        g = f;
        f = e;
        e = (d + temp1) & 0xffffffff;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) & 0xffffffff;
      }

      h0 = (h0 + a) & 0xffffffff;
      h1 = (h1 + b) & 0xffffffff;
      h2 = (h2 + c) & 0xffffffff;
      h3 = (h3 + d) & 0xffffffff;
      h4 = (h4 + e) & 0xffffffff;
      h5 = (h5 + f) & 0xffffffff;
      h6 = (h6 + g) & 0xffffffff;
      h7 = (h7 + h) & 0xffffffff;
    }

    final out = Uint8List(32);
    final outBd = ByteData.sublistView(out);
    outBd.setUint32(0, h0);
    outBd.setUint32(4, h1);
    outBd.setUint32(8, h2);
    outBd.setUint32(12, h3);
    outBd.setUint32(16, h4);
    outBd.setUint32(20, h5);
    outBd.setUint32(24, h6);
    outBd.setUint32(28, h7);
    return out;
  }
}
