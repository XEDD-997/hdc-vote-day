import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart';

import '../models.dart';
import 'repo.dart';

/// Test mode: data kept in memory on this phone only, so the app can be
/// tried before Firebase is set up. Uses the real list bundled in
/// assets/data/voters.json when present, otherwise 24 made-up people.
class DemoRepo implements Repo {
  DemoRepo._();

  static Future<DemoRepo> load() async {
    final repo = DemoRepo._();
    var loaded = 0;
    try {
      final text = await rootBundle.loadString('assets/data/voters.json');
      loaded = repo._loadList(text);
    } catch (_) {
      loaded = 0;
    }
    if (loaded == 0) repo._loadSample();
    return repo;
  }

  int _loadList(String text) {
    final data = jsonDecode(text);
    if (data is! Map || data['voters'] is! List) return 0;
    final list = data['voters'] as List;
    for (final item in list) {
      if (item is! Map) continue;
      final nid = (item['nid'] ?? '').toString();
      if (nid.isEmpty) continue;
      _voters[nid] = Voter.fromMap(nid, item);
      final photo = item['photo'];
      if (photo is String && photo.isNotEmpty) {
        try {
          _photos[nid] = base64Decode(photo);
        } catch (_) {}
      }
    }
    _meta = ListMeta(
      source: (data['source'] ?? 'voters.json').toString(),
      count: _voters.length,
      version: 1,
    );
    return _voters.length;
  }

  void _loadSample() {
    const first = [
      'Ahmed', 'Aishath', 'Mohamed', 'Fathimath', 'Ibrahim', 'Mariyam',
      'Ali', 'Aminath', 'Hassan', 'Hawwa', 'Hussain', 'Khadeeja',
      'Abdulla', 'Zeenath', 'Ismail', 'Shareefa', 'Moosa', 'Nazima',
      'Yoosuf', 'Rasheeda', 'Adam', 'Sana', 'Shifan', 'Leena',
    ];
    const last = [
      'Sample', 'Example', 'Demo', 'Tester', 'Placeholder', 'Trial',
    ];
    const boxes = [
      'Box 1',
      'Box 1',
      'Box 2',
      'Box 3',
    ];
    final now = DateTime.now().millisecondsSinceEpoch;
    for (var i = 0; i < first.length; i++) {
      final nid = 'D${(100001 + i)}';
      _voters[nid] = Voter(
        nid: nid,
        no: i + 1,
        name: '${first[i]} ${last[i % last.length]}',
        house: 'Demo House ${101 + i * 7}',
        phone: i % 5 == 4 ? '' : '7${(100000 + i * 3731) % 1000000}'.padRight(7, '0'),
        address: 'Demo Street, Sample Ward',
        box: boxes[i % boxes.length],
      );
      if (i % 3 != 2) {
        _status[nid] = VoterStatus(
          pledged: true,
          pledgedBy: 'demo',
          pledgedAt: now - 86400000,
          arrived: i % 4 == 0,
          arrivedAt: i % 4 == 0 ? now - (i * 9 + 15) * 60000 : null,
          arrivedBy: i % 4 == 0 ? 'demo' : null,
        );
      }
    }
  }

  final Map<String, Voter> _voters = {};
  final Map<String, VoterStatus> _status = {};
  final Map<String, Uint8List> _photos = {};
  ListMeta _meta = const ListMeta(source: 'demo', count: 24, version: 1);
  final Map<String, Voter> _added = {};
  final Map<String, String> _allowed = {'demo@example,com': 'admin'};
  final List<void Function()> _listeners = [];

  Stream<T> _watch<T>(T Function() read) {
    late StreamController<T> c;
    void push() {
      if (!c.isClosed) c.add(read());
    }

    c = StreamController<T>(
      onListen: () {
        push();
        _listeners.add(push);
      },
      onCancel: () {
        _listeners.remove(push);
      },
    );
    return c.stream;
  }

  void _changed() {
    for (final l in List<void Function()>.of(_listeners)) {
      l();
    }
  }

  @override
  bool get isDemo => true;
  @override
  String get userLabel => 'Demo user';
  @override
  String get userEmail => 'demo@example.com';

  @override
  Stream<Map<String, Voter>> voters() =>
      _watch(() => Map<String, Voter>.of(_voters));
  @override
  Stream<Map<String, VoterStatus>> statuses() =>
      _watch(() => Map<String, VoterStatus>.of(_status));
  @override
  Stream<Map<String, Uint8List>> photos() =>
      _watch(() => Map<String, Uint8List>.of(_photos));
  @override
  Stream<ListMeta> meta() => _watch(() => _meta);
  @override
  Stream<bool> connected() => _watch(() => true);

  VoterStatus _get(String nid) => _status[nid] ?? VoterStatus.empty;

  VoterStatus _copy(
    VoterStatus s, {
    bool? pledged,
    bool? opposed,
    bool? arrived,
    bool? voted,
    String? callResult,
    bool clearCalls = false,
    String? code,
  }) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final p = pledged ?? s.pledged;
    final o = (opposed ?? s.opposed) && !p;
    final a = arrived ?? s.arrived;
    final v = voted ?? s.voted;
    final logCall = callResult != null;
    return VoterStatus(
      pledged: p,
      pledgedBy: !p ? null : (pledged == true ? userLabel : s.pledgedBy),
      pledgedAt: !p ? null : (pledged == true ? now : s.pledgedAt),
      opposed: o,
      opposedBy: !o ? null : (opposed == true ? userLabel : s.opposedBy),
      opposedAt: !o ? null : (opposed == true ? now : s.opposedAt),
      arrived: a,
      arrivedBy: !a ? null : (arrived == true ? userLabel : s.arrivedBy),
      arrivedAt: !a ? null : (arrived == true ? now : s.arrivedAt),
      voted: v,
      votedBy: !v ? null : (voted == true ? userLabel : s.votedBy),
      votedAt: !v ? null : (voted == true ? now : s.votedAt),
      callCount: clearCalls ? 0 : s.callCount + (logCall ? 1 : 0),
      callAt: clearCalls ? null : (logCall ? now : s.callAt),
      callBy: clearCalls ? null : (logCall ? userLabel : s.callBy),
      callResult: clearCalls ? null : (callResult ?? s.callResult),
      code: code ?? s.code,
      codeBy: code == null ? s.codeBy : (code.isEmpty ? null : userLabel),
    );
  }

  @override
  Future<void> setStance(String nid, Stance stance) async {
    _status[nid] = _copy(
      _get(nid),
      pledged: stance == Stance.pledged,
      opposed: stance == Stance.opposed,
    );
    _changed();
  }

  @override
  Future<void> logCall(String nid, String result) async {
    _status[nid] = _copy(_get(nid), callResult: result);
    _changed();
  }

  @override
  Future<void> setArrived(String nid, bool value) async {
    _status[nid] = value
        ? _copy(_get(nid), arrived: true)
        : _copy(_get(nid), arrived: false, voted: false);
    _changed();
  }

  @override
  Future<void> setVoted(String nid, bool value,
      {bool markArrived = false}) async {
    _status[nid] = value && markArrived
        ? _copy(_get(nid), arrived: true, voted: true)
        : _copy(_get(nid), voted: value);
    _changed();
  }

  @override
  Stream<Map<String, Voter>> addedStaff() =>
      _watch(() => Map<String, Voter>.of(_added));

  @override
  Future<void> setCode(String nid, String code) async {
    _status[nid] = _copy(_get(nid), code: code.trim());
    _changed();
  }

  @override
  Future<String> addStaff({
    required String name,
    String designation = '',
    String phone = '',
    String code = '',
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final key = 'demo-$now';
    _added[key] = Voter(
      nid: key,
      no: 0,
      name: name.trim(),
      house: designation.trim(),
      phone: phone.trim(),
      address: '',
      box: '',
      addedBy: userLabel,
      addedByEmail: userEmail,
      addedAt: now,
    );
    if (code.trim().isNotEmpty) _status[key] = _copy(_get(key), code: code.trim());
    _changed();
    return key;
  }

  @override
  Future<void> removeStaff(String nid) async {
    _added.remove(nid);
    _status.remove(nid);
    _changed();
  }

  @override
  Stream<Map<String, String>> allowed() =>
      _watch(() => Map<String, String>.of(_allowed));
  @override
  Stream<Map<String, AccessRequest>> requests() =>
      _watch(() => <String, AccessRequest>{});

  @override
  Future<void> setAccess(String email, String? role) async {
    final key = emailKey(email);
    if (role == null) {
      _allowed.remove(key);
    } else {
      _allowed[key] = role;
    }
    _changed();
  }

  @override
  Future<void> dismissRequest(String email) async {}

  @override
  Future<void> setLocked(bool value) async {
    _meta = ListMeta(
      locked: value,
      version: _meta.version,
      updatedAt: _meta.updatedAt,
      source: _meta.source,
      count: _meta.count,
    );
    _changed();
  }

  @override
  Future<int> clearArrivals(Map<String, VoterStatus> current) async {
    var n = 0;
    for (final nid in _status.keys.toList()) {
      final st = _status[nid]!;
      if (st.arrived || st.voted) {
        _status[nid] = _copy(st, arrived: false, voted: false);
        n++;
      }
    }
    _changed();
    return n;
  }

  @override
  Future<int> clearCalls(Map<String, VoterStatus> current) async {
    var n = 0;
    for (final nid in _status.keys.toList()) {
      final st = _status[nid]!;
      if (st.called) {
        _status[nid] = _copy(st, clearCalls: true);
        n++;
      }
    }
    _changed();
    return n;
  }

  @override
  Future<void> signOut() async {}
}
