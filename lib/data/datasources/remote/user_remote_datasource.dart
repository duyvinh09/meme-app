import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../models/user_model.dart';

class UserRemoteDataSource {
  final _db = FirebaseFirestore.instance;

  Future<void> createUserProfile(UserModel user) async {
    await claimUsername(user.uid, user.username, newProfile: user.toMap());
  }

  Future<void> checkUsernameSetup() async {
    try {
      final ready = await _db
          .collection('usernameClaims')
          .doc('ready')
          .get(const GetOptions(source: Source.server));
      if (ready.data()?['complete'] == true) return;
    } on FirebaseException catch (error) {
      if (error.code != 'permission-denied') rethrow;
      debugPrint('Username readiness check blocked by Firestore rules.');
      throw FirebaseException(
          plugin: 'cloud_firestore', code: 'username-setup-pending');
    }
    throw FirebaseException(
        plugin: 'cloud_firestore', code: 'username-setup-pending');
  }

  Future<void> claimUsername(String uid, String input,
      {Map<String, dynamic>? newProfile}) async {
    final name = input.trim().toLowerCase();
    final claims = _db.collection('usernameClaims');
    final profile = _db.collection('users').doc(uid);
    await _db.runTransaction((tx) async {
      final current = await tx.get(profile);
      final previous = current.data()?['username'] as String?;
      final target = claims.doc('u_$name');
      final claim = await tx.get(target);
      if (claim.exists && claim.data()?['uid'] != uid) {
        throw FirebaseException(
            plugin: 'cloud_firestore', code: 'username-taken');
      }
      if (newProfile != null && current.exists) {
        if (previous == name && claim.data()?['uid'] == uid) return;
        throw FirebaseException(
            plugin: 'cloud_firestore', code: 'profile-already-exists');
      }
      final old = previous?.trim().toLowerCase();
      if (old != null &&
          old != name &&
          RegExp(r'^[a-z0-9._]{3,20}$').hasMatch(old)) {
        final oldRef = claims.doc('u_$old');
        if ((await tx.get(oldRef)).data()?['uid'] == uid) tx.delete(oldRef);
      }
      if (!claim.exists) tx.set(target, {'uid': uid});
      if (newProfile == null) {
        tx.update(profile, {'username': name});
      } else {
        tx.set(profile, {...newProfile, 'username': name},
            SetOptions(merge: true));
      }
    });
  }

  Future<UserModel?> getUserProfile(String uid) async {
    if (uid.trim().isEmpty) return null;
    try {
      final doc = await _db.collection('users').doc(uid).get();
      if (!doc.exists || doc.data() == null) return null;
      return UserModel.fromMap(doc.data()!);
    } catch (_) {
      return null;
    }
  }

  Stream<UserModel?> streamUserProfile(String uid) {
    if (uid.trim().isEmpty) return Stream.value(null);
    return _db.collection('users').doc(uid).snapshots().map((doc) {
      try {
        if (!doc.exists || doc.data() == null) return null;
        return UserModel.fromMap(doc.data()!);
      } catch (_) {
        return null;
      }
    });
  }

  Stream<int> streamPendingFriendRequestCount(String uid) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('friendRequests')
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  Stream<List<Map<String, dynamic>>> streamSentFriendRequests(String uid) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('sentFriendRequests')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map((e) => e.data()).toList(),
        );
  }

  Future<void> updateUserProfile(String uid, Map<String, dynamic> data) {
    return _db.collection('users').doc(uid).update(data);
  }
}
