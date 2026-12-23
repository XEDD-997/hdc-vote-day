String _s(Object? v) => v == null ? '' : v.toString();

int _int(Object? v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(_s(v)) ?? 0;
}

int? _intOrNull(Object? v) => v == null ? null : _int(v);

/// Firebase returns maps with Object? keys, and sometimes lists.
Map<String, dynamic> asStringMap(Object? v) {
  if (v is Map) {
    return v.map((k, val) => MapEntry(k.toString(), val));
  }
  if (v is List) {
    final out = <String, dynamic>{};
    for (var i = 0; i < v.length; i++) {
      if (v[i] != null) out['$i'] = v[i];
    }
    return out;
  }
  return <String, dynamic>{};
}

class Voter {
  const Voter({
    required this.nid,
    required this.no,
    required this.name,
    required this.house,
    required this.phone,
    this.phone2 = '',
    required this.address,
    required this.box,
    this.archived = false,
    this.addedBy,
    this.addedByEmail,
    this.addedAt,
  });

  final String nid;
  final int no;
  final String name;
  final String house;
  final String phone;
  final String phone2;
  final String address;
  final String box;
  final bool archived;

  /// Set for people a team member added on the app (not on the uploaded list).
  final String? addedBy;
  final String? addedByEmail;
  final int? addedAt;
  bool get isAdded => addedBy != null;

  factory Voter.fromMap(String nid, Map<dynamic, dynamic> m) => Voter(
        nid: nid,
        no: _int(m['no']),
        name: _s(m['name']),
        house: _s(m['house']),
        phone: _s(m['phone']),
        phone2: _s(m['phone2']),
        address: _s(m['address']),
        box: _s(m['box']),
        archived: m['archived'] == true,
        addedBy: m['addedBy']?.toString(),
        addedByEmail: m['addedByEmail']?.toString(),
        addedAt: _intOrNull(m['addedAt']),
      );

  String get initials {
    final parts =
        name.split(' ').where((p) => p.trim().isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  bool matches(String q, [String code = '']) {
    if (q.isEmpty) return true;
    final s = q.toLowerCase();
    return code.toLowerCase().contains(s) ||
        name.toLowerCase().contains(s) ||
        nid.toLowerCase().contains(s) ||
        house.toLowerCase().contains(s) ||
        phone.contains(s) ||
        phone2.contains(s) ||
        '$no' == s;
  }

  /// True when the key is a Maldivian ID card number (A123456). Lists
  /// without ID cards use a key made from the phone number, which is not
  /// shown.
  bool get hasIdCard => RegExp(r'^[A-Z]\d{6}$').hasMatch(nid);
}

enum Stance { pledged, undecided, opposed }

/// What happened on the last phone call.
class CallResult {
  static const reached = 'reached';
  static const noAnswer = 'no_answer';
  static const wrongNumber = 'wrong_number';

  static String label(String? r) {
    switch (r) {
      case reached:
        return 'Reached';
      case noAnswer:
        return 'No answer';
      case wrongNumber:
        return 'Wrong number';
      default:
        return 'Called';
    }
  }
}

class VoterStatus {
  const VoterStatus({
    this.pledged = false,
    this.pledgedBy,
    this.pledgedAt,
    this.opposed = false,
    this.opposedBy,
    this.opposedAt,
    this.arrived = false,
    this.arrivedAt,
    this.arrivedBy,
    this.voted = false,
    this.votedAt,
    this.votedBy,
    this.callCount = 0,
    this.callAt,
    this.callBy,
    this.callResult,
    this.code = '',
    this.codeBy,
  });

  final bool pledged;
  final String? pledgedBy;
  final int? pledgedAt;
  final bool opposed;
  final String? opposedBy;
  final int? opposedAt;
  final bool arrived;
  final int? arrivedAt;
  final String? arrivedBy;
  final bool voted;
  final int? votedAt;
  final String? votedBy;
  final int callCount;
  final int? callAt;
  final String? callBy;
  final String? callResult;
  /// Staff code, added by any team member.
  final String code;
  final String? codeBy;

  static const empty = VoterStatus();

  factory VoterStatus.fromMap(Map<dynamic, dynamic> m) => VoterStatus(
        pledged: m['pledged'] == true,
        pledgedBy: m['pledgedBy']?.toString(),
        pledgedAt: _intOrNull(m['pledgedAt']),
        opposed: m['opposed'] == true && m['pledged'] != true,
        opposedBy: m['opposedBy']?.toString(),
        opposedAt: _intOrNull(m['opposedAt']),
        arrived: m['arrived'] == true,
        arrivedAt: _intOrNull(m['arrivedAt']),
        arrivedBy: m['arrivedBy']?.toString(),
        voted: m['voted'] == true,
        votedAt: _intOrNull(m['votedAt']),
        votedBy: m['votedBy']?.toString(),
        callCount: _int(m['callCount']),
        callAt: _intOrNull(m['callAt']),
        callBy: m['callBy']?.toString(),
        callResult: m['callResult']?.toString(),
        code: _s(m['code']),
        codeBy: m['codeBy']?.toString(),
      );

  Stance get stance =>
      pledged ? Stance.pledged : (opposed ? Stance.opposed : Stance.undecided);
  bool get called => callCount > 0;
  bool get reached => callResult == CallResult.reached;
  bool get hasCode => code.trim().isNotEmpty;
}

class ListMeta {
  const ListMeta({
    this.locked = false,
    this.version = 0,
    this.updatedAt,
    this.source = '',
    this.count = 0,
  });

  final bool locked;
  final int version;
  final int? updatedAt;
  final String source;
  final int count;

  factory ListMeta.fromMap(Map<dynamic, dynamic> m) => ListMeta(
        locked: m['locked'] == true,
        version: _int(m['listVersion']),
        updatedAt: _intOrNull(m['updatedAt']),
        source: _s(m['source']),
        count: _int(m['count']),
      );
}

class AccessRequest {
  const AccessRequest({required this.email, required this.name, this.at});
  final String email;
  final String name;
  final int? at;

  factory AccessRequest.fromMap(Map<dynamic, dynamic> m) => AccessRequest(
        email: _s(m['email']),
        name: _s(m['name']),
        at: _intOrNull(m['at']),
      );
}

/// Firebase keys cannot contain dots, so emails are stored with commas.
String emailKey(String email) =>
    email.trim().toLowerCase().replaceAll('.', ',');

String emailFromKey(String key) => key.replaceAll(',', '.');

enum ListFilter {
  all('Everyone'),
  pledged('Pledged'),
  undecided('Undecided'),
  opposed('Opposed'),
  notCalled('Not called yet'),
  called('Called'),
  pledgedNotArrived('Pledged, not here yet'),
  arrivedNotVoted('Arrived, not voted'),
  arrived('Arrived'),
  voted('Voted'),
  pledgedNotVoted('Pledged, not voted'),
  notArrived('Not arrived'),
  added('Added on the app');

  const ListFilter(this.label);
  final String label;

  bool test(Voter v, VoterStatus s) {
    switch (this) {
      case ListFilter.all:
        return true;
      case ListFilter.pledged:
        return s.pledged;
      case ListFilter.undecided:
        return s.stance == Stance.undecided;
      case ListFilter.opposed:
        return s.opposed;
      case ListFilter.notCalled:
        return v.phone.isNotEmpty && !s.called;
      case ListFilter.called:
        return s.called;
      case ListFilter.pledgedNotArrived:
        return s.pledged && !s.arrived && !s.voted;
      case ListFilter.arrivedNotVoted:
        return s.arrived && !s.voted;
      case ListFilter.arrived:
        return s.arrived || s.voted;
      case ListFilter.voted:
        return s.voted;
      case ListFilter.pledgedNotVoted:
        return s.pledged && !s.voted;
      case ListFilter.notArrived:
        return !s.arrived && !s.voted;
      case ListFilter.added:
        return v.isAdded;
    }
  }
}
