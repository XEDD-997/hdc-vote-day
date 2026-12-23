import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_database/firebase_database.dart';

import '../models.dart';
import 'repo.dart';

class FirebaseRepo implements Repo {
  FirebaseRepo(this.user);

  final User user;
  final FirebaseDatabase _db = FirebaseDatabase.instance;

  @override
  bool get isDemo => false;

  @override
  String get userEmail => user.email ?? '';

  @override
  String get userLabel {
    final name = user.displayName;
    if (name != null && name.trim().isNotEmpty) return name.trim();
    final email = user.email ?? 'unknown';
    return email.split('@').first;
  }

  @override
  Stream<Map<String, Voter>> voters() =>
      _db.ref('voters').onValue.map((event) {
        final raw = asStringMap(event.snapshot.value);
        final out = <String, Voter>{};
        raw.forEach((nid, value) {
          if (value is Map) out[nid] = Voter.fromMap(nid, value);
        });
        return out;
      });

  @override
  Stream<Map<String, Voter>> addedStaff() =>
      _db.ref('added').onValue.map((event) {
        final raw = asStringMap(event.snapshot.value);
        final out = <String, Voter>{};
        raw.forEach((nid, value) {
          if (value is Map) out[nid] = Voter.fromMap(nid, value);
        });
        return out;
      });

  @override
  Stream<Map<String, VoterStatus>> statuses() =>
      _db.ref('status').onValue.map((event) {
        final raw = asStringMap(event.snapshot.value);
        final out = <String, VoterStatus>{};
        raw.forEach((nid, value) {
          if (value is Map) out[nid] = VoterStatus.fromMap(value);
        });
        return out;
      });

  @override
  Stream<Map<String, Uint8List>> photos() {
    final ref = _db.ref('photos');
    // Keep photos on the phone for offline use (not available on web).
    if (!kIsWeb) ref.keepSynced(true);
    return ref.onValue.map((event) {
      final raw = asStringMap(event.snapshot.value);
      final out = <String, Uint8List>{};
      raw.forEach((nid, value) {
        if (value is String && value.isNotEmpty) {
          try {
            out[nid] = base64Decode(value);
          } catch (_) {
            // Skip a damaged photo instead of failing the whole list.
          }
        }
      });
      return out;
    });
  }

  @override
  Stream<ListMeta> meta() => _db.ref('meta').onValue.map((event) {
        final v = event.snapshot.value;
        return v is Map ? ListMeta.fromMap(v) : const ListMeta();
      });

  @override
  Stream<bool> connected() => _db
      .ref('.info/connected')
      .onValue
      .map((event) => event.snapshot.value == true);

  @override
  Future<void> setStance(String nid, Stance stance) {
    final p = stance == Stance.pledged;
    final o = stance == Stance.opposed;
    return _db.ref('status/$nid').update(<String, Object?>{
      'pledged': p ? true : null,
      'pledgedBy': p ? userLabel : null,
      'pledgedAt': p ? ServerValue.timestamp : null,
      'opposed': o ? true : null,
      'opposedBy': o ? userLabel : null,
      'opposedAt': o ? ServerValue.timestamp : null,
    });
  }

  @override
  Future<void> logCall(String nid, String result) {
    return _db.ref('status/$nid').update(<String, Object?>{
      'callCount': ServerValue.increment(1),
      'callAt': ServerValue.timestamp,
      'callBy': userLabel,
      'callResult': result,
    });
  }

  @override
  Future<void> setArrived(String nid, bool value) {
    final m = <String, Object?>{
      'arrived': value ? true : null,
      'arrivedBy': value ? userLabel : null,
      'arrivedAt': value ? ServerValue.timestamp : null,
    };
    if (!value) {
      m['voted'] = null;
      m['votedBy'] = null;
      m['votedAt'] = null;
    }
    return _db.ref('status/$nid').update(m);
  }

  @override
  Future<void> setVoted(String nid, bool value, {bool markArrived = false}) {
    final m = <String, Object?>{
      'voted': value ? true : null,
      'votedBy': value ? userLabel : null,
      'votedAt': value ? ServerValue.timestamp : null,
    };
    if (value && markArrived) {
      m['arrived'] = true;
      m['arrivedBy'] = userLabel;
      m['arrivedAt'] = ServerValue.timestamp;
    }
    return _db.ref('status/$nid').update(m);
  }

  @override
  Future<void> setCode(String nid, String code) {
    final c = code.trim();
    return _db.ref('status/$nid').update(<String, Object?>{
      'code': c.isEmpty ? null : c,
      'codeBy': c.isEmpty ? null : userLabel,
    });
  }

  @override
  Future<String> addStaff({
    required String name,
    String designation = '',
    String phone = '',
    String code = '',
  }) async {
    final ref = _db.ref('added').push();
    final key = ref.key!;
    await ref.set(<String, Object?>{
      'name': name.trim(),
      if (designation.trim().isNotEmpty) 'house': designation.trim(),
      if (phone.trim().isNotEmpty) 'phone': phone.trim(),
      'addedBy': userLabel,
      'addedByEmail': userEmail.toLowerCase(),
      'addedAt': ServerValue.timestamp,
    });
    // The status rule needs the person to exist first, so this comes second.
    if (code.trim().isNotEmpty) await setCode(key, code);
    return key;
  }

  @override
  Future<void> removeStaff(String nid) => _db.ref().update(<String, Object?>{
        'status/$nid': null,
        'added/$nid': null,
      });

  @override
  Stream<Map<String, String>> allowed() =>
      _db.ref('allowed').onValue.map((event) {
        final raw = asStringMap(event.snapshot.value);
        return raw.map((k, v) => MapEntry(k, v.toString()));
      });

  @override
  Stream<Map<String, AccessRequest>> requests() =>
      _db.ref('requests').onValue.map((event) {
        final raw = asStringMap(event.snapshot.value);
        final out = <String, AccessRequest>{};
        raw.forEach((k, v) {
          if (v is Map) out[k] = AccessRequest.fromMap(v);
        });
        return out;
      });

  @override
  Future<void> setAccess(String email, String? role) {
    final key = emailKey(email);
    return _db.ref().update(<String, Object?>{
      'allowed/$key': role,
      if (role != null) 'requests/$key': null,
    });
  }

  @override
  Future<void> dismissRequest(String email) =>
      _db.ref('requests/${emailKey(email)}').remove();

  @override
  Future<void> setLocked(bool value) => _db.ref('meta/locked').set(value);

  @override
  Future<int> clearArrivals(Map<String, VoterStatus> current) async {
    final updates = <String, Object?>{};
    var count = 0;
    current.forEach((nid, s) {
      if (s.arrived || s.arrivedAt != null || s.voted) {
        count++;
        for (final k in const [
          'arrived',
          'arrivedAt',
          'arrivedBy',
          'voted',
          'votedAt',
          'votedBy',
        ]) {
          updates['status/$nid/$k'] = null;
        }
      }
    });
    if (updates.isNotEmpty) await _db.ref().update(updates);
    return count;
  }

  @override
  Future<int> clearCalls(Map<String, VoterStatus> current) async {
    final updates = <String, Object?>{};
    var count = 0;
    current.forEach((nid, s) {
      if (s.called) {
        count++;
        for (final k in const ['callCount', 'callAt', 'callBy', 'callResult']) {
          updates['status/$nid/$k'] = null;
        }
      }
    });
    if (updates.isNotEmpty) await _db.ref().update(updates);
    return count;
  }

  @override
  Future<void> signOut() => FirebaseAuth.instance.signOut();
}
