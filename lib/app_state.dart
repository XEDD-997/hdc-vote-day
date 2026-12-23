import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'data/repo.dart';
import 'models.dart';

/// Holds the live data for the signed-in user and tells the screens when it
/// changes. One instance per session.
class AppState extends ChangeNotifier {
  AppState(this.repo, {required bool isAdmin}) : _isAdmin = isAdmin {
    _subs.add(repo.voters().listen((v) {
      voters = v;
      _rebuildActive();
      votersLoaded = true;
      notifyListeners();
    }, onError: _onError));
    _subs.add(repo.addedStaff().listen((a) {
      added = a;
      _rebuildActive();
      notifyListeners();
    }, onError: (_) {}));
    _subs.add(repo.statuses().listen((s) {
      status = s;
      notifyListeners();
    }, onError: _onError));
    _subs.add(repo.photos().listen((p) {
      photos = p;
      notifyListeners();
    }, onError: _onError));
    _subs.add(repo.meta().listen((m) {
      meta = m;
      notifyListeners();
    }, onError: _onError));
    _subs.add(repo.connected().listen((c) {
      connected = c;
      notifyListeners();
    }, onError: (_) {}));
    if (isAdmin) _startAdmin();
  }

  final Repo repo;
  final List<StreamSubscription<dynamic>> _subs = [];
  final List<StreamSubscription<dynamic>> _adminSubs = [];
  bool _isAdmin;

  Map<String, Voter> voters = {};

  /// People team members added on the app, kept apart from the uploaded list
  /// so a new upload never removes them.
  Map<String, Voter> added = {};
  Map<String, VoterStatus> status = {};
  Map<String, Uint8List> photos = {};
  ListMeta meta = const ListMeta();
  Map<String, String> allowed = {};
  Map<String, AccessRequest> requests = {};
  bool connected = true;
  bool votersLoaded = false;
  String? error;

  List<Voter> _active = [];

  /// People on the current list (archived ones hidden), in list order.
  List<Voter> get active => _active;

  bool get isAdmin => _isAdmin;

  /// Shared between the dashboard and the list, so a dashboard tap can open
  /// the list already filtered.
  final ValueNotifier<int> tab = ValueNotifier<int>(0);
  final ValueNotifier<ListFilter> filter =
      ValueNotifier<ListFilter>(ListFilter.all);

  /// The person whose call is waiting for an outcome (set when the dialer
  /// opens). Home screen watches this and asks "How did the call go?".
  String? pendingCall;
  final ValueNotifier<String?> callPrompt = ValueNotifier<String?>(null);

  void beginCall(String nid) {
    pendingCall = nid;
  }

  /// Ask for the outcome now (on return from the dialer, or a manual log).
  void askCallOutcome(String nid) {
    pendingCall = null;
    callPrompt.value = null;
    callPrompt.value = nid;
  }

  void openList(ListFilter f) {
    filter.value = f;
    tab.value = 1;
  }

  void updateAdmin(bool value) {
    if (value == _isAdmin) return;
    _isAdmin = value;
    if (value) {
      _startAdmin();
    } else {
      for (final s in _adminSubs) {
        s.cancel();
      }
      _adminSubs.clear();
    }
    notifyListeners();
  }

  void _startAdmin() {
    _adminSubs.add(repo.allowed().listen((a) {
      allowed = a;
      notifyListeners();
    }, onError: (_) {}));
    _adminSubs.add(repo.requests().listen((r) {
      requests = r;
      notifyListeners();
    }, onError: (_) {}));
  }

  void _onError(Object e) {
    error = e.toString();
    votersLoaded = true;
    notifyListeners();
  }

  void _rebuildActive() {
    final list = voters.values.where((v) => !v.archived).toList()
      ..sort((a, b) => a.no.compareTo(b.no));
    final extra = added.values.toList()
      ..sort((a, b) => (a.addedAt ?? 0).compareTo(b.addedAt ?? 0));
    _active = [...list, ...extra];
  }

  VoterStatus statusOf(String nid) => status[nid] ?? VoterStatus.empty;

  /// Who already has this staff code (case and spaces ignored), other than
  /// [except]. Staff codes must belong to one person only.
  Voter? codeOwner(String code, {String? except}) {
    final c = code.trim().toLowerCase();
    if (c.isEmpty) return null;
    for (final v in _active) {
      if (v.nid == except) continue;
      if (statusOf(v.nid).code.trim().toLowerCase() == c) return v;
    }
    return null;
  }

  List<String> get boxes {
    final set = <String>{};
    for (final v in _active) {
      if (v.box.isNotEmpty) set.add(v.box);
    }
    final list = set.toList()..sort();
    return list;
  }

  Stats get stats => Stats.from(_active, statusOf);

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    for (final s in _adminSubs) {
      s.cancel();
    }
    tab.dispose();
    filter.dispose();
    callPrompt.dispose();
    super.dispose();
  }
}

class BoxStats {
  int total = 0;
  int pledged = 0;
  int arrived = 0;
  int voted = 0;
}

enum ActivityKind { arrived, voted }

class Activity {
  const Activity(this.voter, this.status, this.kind, this.at);
  final Voter voter;
  final VoterStatus status;
  final ActivityKind kind;
  final int at;

  String? get by =>
      kind == ActivityKind.voted ? status.votedBy : status.arrivedBy;
}

class Stats {
  Stats._();

  int total = 0;
  int pledged = 0;
  int opposed = 0;
  int withPhone = 0;
  int called = 0;
  int calledWithPhone = 0;
  int reached = 0;
  int noAnswer = 0;
  int wrongNumber = 0;
  int arrived = 0;
  int voted = 0;
  int pledgedArrived = 0;
  int pledgedVoted = 0;
  int arrivedNotVoted = 0;
  final Map<String, BoxStats> byBox = {};
  final Map<int, int> arrivalsByHour = {};
  final Map<int, int> votesByHour = {};
  final List<Activity> recent = [];

  int get pledgedNotArrived => pledged - pledgedArrived;
  int get notPledged => total - pledged;
  int get undecided => total - pledged - opposed;
  int get notCalled => withPhone - calledWithPhone;
  int get notArrived => total - arrived;

  static Stats from(
      List<Voter> voters, VoterStatus Function(String nid) statusOf) {
    final s = Stats._();
    final events = <Activity>[];
    for (final v in voters) {
      final st = statusOf(v.nid);
      // A vote always counts as an arrival, even if nobody ticked Arrived.
      final here = st.arrived || st.voted;
      s.total++;
      final b = s.byBox.putIfAbsent(v.box, () => BoxStats());
      b.total++;
      if (st.pledged) {
        s.pledged++;
        b.pledged++;
      } else if (st.opposed) {
        s.opposed++;
      }
      if (v.phone.isNotEmpty) s.withPhone++;
      if (st.called) {
        s.called++;
        if (v.phone.isNotEmpty) s.calledWithPhone++;
        switch (st.callResult) {
          case CallResult.reached:
            s.reached++;
            break;
          case CallResult.wrongNumber:
            s.wrongNumber++;
            break;
          default:
            s.noAnswer++;
        }
      }
      if (here) {
        s.arrived++;
        b.arrived++;
        if (st.pledged) s.pledgedArrived++;
        if (!st.voted) s.arrivedNotVoted++;
      }
      if (st.voted) {
        s.voted++;
        b.voted++;
        if (st.pledged) s.pledgedVoted++;
        if (st.votedAt != null) {
          final h = DateTime.fromMillisecondsSinceEpoch(st.votedAt!).hour;
          s.votesByHour[h] = (s.votesByHour[h] ?? 0) + 1;
          events.add(Activity(v, st, ActivityKind.voted, st.votedAt!));
        }
      }
    }
    events.sort((a, b) => b.at.compareTo(a.at));
    s.recent.addAll(events.take(10));
    return s;
  }
}

String pct(int part, int whole) {
  if (whole == 0) return '0%';
  return '${(part * 100 / whole).round()}%';
}

double frac(int part, int whole) {
  if (whole <= 0) return 0;
  final f = part / whole;
  return f < 0 ? 0 : (f > 1 ? 1 : f);
}
