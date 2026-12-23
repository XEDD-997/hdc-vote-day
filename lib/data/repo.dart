import 'dart:typed_data';

import '../models.dart';

/// Everything the screens need from the data layer. FirebaseRepo is the real
/// shared one; DemoRepo keeps sample data on the phone for trying the app.
abstract class Repo {
  bool get isDemo;
  String get userLabel;
  String get userEmail;

  Stream<Map<String, Voter>> voters();

  /// People added on the app by team members.
  Stream<Map<String, Voter>> addedStaff();
  Stream<Map<String, VoterStatus>> statuses();
  Stream<Map<String, Uint8List>> photos();
  Stream<ListMeta> meta();
  Stream<bool> connected();

  /// Pledged and opposed are exclusive; undecided clears both.
  Future<void> setStance(String nid, Stance stance);

  /// Adds one call to the log with its result (see CallResult).
  Future<void> logCall(String nid, String result);
  /// Undoing an arrival also undoes the vote.
  Future<void> setArrived(String nid, bool value);

  /// Marking voted for someone not yet marked arrived marks both.
  Future<void> setVoted(String nid, bool value, {bool markArrived = false});

  /// Any team member can set or clear a staff code.
  Future<void> setCode(String nid, String code);

  /// Adds someone who is not on the uploaded list. Returns their key.
  Future<String> addStaff({
    required String name,
    String designation = '',
    String phone = '',
    String code = '',
  });

  /// Removes someone added on the app, with their marks.
  Future<void> removeStaff(String nid);

  // Admin only
  Stream<Map<String, String>> allowed();
  Stream<Map<String, AccessRequest>> requests();
  Future<void> setAccess(String email, String? role);
  Future<void> dismissRequest(String email);
  Future<void> setLocked(bool value);
  /// Removes every arrival and vote (test data). Returns how many people.
  Future<int> clearArrivals(Map<String, VoterStatus> current);

  /// Removes the call log for everyone. Returns how many people.
  Future<int> clearCalls(Map<String, VoterStatus> current);

  Future<void> signOut();
}
