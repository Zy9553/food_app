import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_profile.dart';

class UserProfileRepository {
  final FirebaseFirestore _firestore;

  UserProfileRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) {
    return _firestore.collection('users').doc(uid);
  }

  Future<UserProfile?> fetchProfile(String uid) async {
    final snapshot = await _userDoc(uid).get();
    if (!snapshot.exists) {
      return null;
    }
    return UserProfile.fromDoc(snapshot);
  }

  Future<void> createProfile(UserProfile profile) async {
    final payload = profile.toMap()
      ..['createdAt'] = FieldValue.serverTimestamp()
      ..['updatedAt'] = FieldValue.serverTimestamp();

    await _userDoc(profile.uid).set(payload);
  }

  Future<void> updateProfile(UserProfile profile) async {
    final payload = profile.toMap()..['updatedAt'] = FieldValue.serverTimestamp();
    await _userDoc(profile.uid).update(payload);
  }

  Future<void> deleteProfile(String uid) async {
    await _userDoc(uid).delete();
  }
}
