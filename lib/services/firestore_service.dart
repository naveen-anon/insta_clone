import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../models/user_model.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  // --- Profile ---
  Future<AppUser?> getUser(String uid) async {
    final doc = await _db.collection('users').doc(uid).get();
    if (!doc.exists) return null;
    return AppUser.fromMap(doc.data()!, uid);
  }

  Stream<AppUser?> watchUser(String uid) {
    return _db.collection('users').doc(uid).snapshots().map(
          (doc) => doc.exists ? AppUser.fromMap(doc.data()!, uid) : null,
        );
  }

  Future<void> updateProfile({
    required String uid,
    String? username,
    String? bio,
    String? avatarUrl,
  }) async {
    final data = <String, dynamic>{};
    if (username != null) {
      data['username'] = username;
      data['usernameLower'] = username.toLowerCase();
    }
    if (bio != null) data['bio'] = bio;
    if (avatarUrl != null) data['avatarUrl'] = avatarUrl;
    if (data.isNotEmpty) {
      await _db.collection('users').doc(uid).update(data);
    }
  }

  Future<String> uploadAvatar(String uid, File file) async {
    final ref = _storage.ref('avatars/$uid.jpg');
    await ref.putFile(file);
    return await ref.getDownloadURL();
  }

  // --- Follow system ---
  // Adds currentUid to targetUid's followers, and targetUid to currentUid's following.
  // Wrapped in a batch so both sides update together; counters updated via increment.
  Future<void> followUser({
    required String currentUid,
    required String targetUid,
  }) async {
    if (currentUid == targetUid) return;
    final batch = _db.batch();

    final followerRef = _db
        .collection('users')
        .doc(targetUid)
        .collection('followers')
        .doc(currentUid);
    final followingRef = _db
        .collection('users')
        .doc(currentUid)
        .collection('following')
        .doc(targetUid);

    batch.set(followerRef, {'followedAt': FieldValue.serverTimestamp()});
    batch.set(followingRef, {'followedAt': FieldValue.serverTimestamp()});

    batch.update(_db.collection('users').doc(targetUid),
        {'followersCount': FieldValue.increment(1)});
    batch.update(_db.collection('users').doc(currentUid),
        {'followingCount': FieldValue.increment(1)});

    await batch.commit();
  }

  Future<void> unfollowUser({
    required String currentUid,
    required String targetUid,
  }) async {
    final batch = _db.batch();

    final followerRef = _db
        .collection('users')
        .doc(targetUid)
        .collection('followers')
        .doc(currentUid);
    final followingRef = _db
        .collection('users')
        .doc(currentUid)
        .collection('following')
        .doc(targetUid);

    batch.delete(followerRef);
    batch.delete(followingRef);

    batch.update(_db.collection('users').doc(targetUid),
        {'followersCount': FieldValue.increment(-1)});
    batch.update(_db.collection('users').doc(currentUid),
        {'followingCount': FieldValue.increment(-1)});

    await batch.commit();
  }

  Future<bool> isFollowing(String currentUid, String targetUid) async {
    final doc = await _db
        .collection('users')
        .doc(targetUid)
        .collection('followers')
        .doc(currentUid)
        .get();
    return doc.exists;
  }

  Stream<List<String>> watchFollowers(String uid) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('followers')
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.id).toList());
  }

  Stream<List<String>> watchFollowing(String uid) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('following')
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.id).toList());
  }

  // --- Posts ---
  Future<String> createPost({
    required String uid,
    required String username,
    required String avatarUrl,
    required String imageUrl,
    required String caption,
  }) async {
    final ref = await _db.collection('posts').add({
      'uid': uid,
      'username': username,
      'avatarUrl': avatarUrl,
      'imageUrl': imageUrl,
      'caption': caption,
      'likesCount': 0,
      'commentsCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _db
        .collection('users')
        .doc(uid)
        .update({'postsCount': FieldValue.increment(1)});
    return ref.id;
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchFeed() {
    return _db
        .collection('posts')
        .orderBy('createdAt', descending: true)
        .limit(30)
        .snapshots();
  }

  Future<String> uploadPostImage(String uid, File file) async {
    final ref = _storage.ref(
        'posts/$uid/${DateTime.now().millisecondsSinceEpoch}.jpg');
    await ref.putFile(file);
    return await ref.getDownloadURL();
  }

  /// Atomic like/unlike: checks the like doc and updates the counter in one
  /// transaction so double taps cannot inflate/deflate `likesCount`.
  Future<void> toggleLike(String postId, String uid, bool like) async {
    final postRef = _db.collection('posts').doc(postId);
    final likeRef = postRef.collection('likes').doc(uid);
    await _db.runTransaction((tx) async {
      final likeSnap = await tx.get(likeRef);
      final postSnap = await tx.get(postRef);
      if (!postSnap.exists) return;
      final count = (postSnap.data()?['likesCount'] as int?) ?? 0;
      if (like && !likeSnap.exists) {
        tx.set(likeRef, {'likedAt': FieldValue.serverTimestamp()});
        tx.update(postRef, {'likesCount': count + 1});
      } else if (!like && likeSnap.exists) {
        tx.delete(likeRef);
        tx.update(postRef, {'likesCount': count > 0 ? count - 1 : 0});
      }
    });
  }

  /// Live true/false: has [uid] liked [postId]. Drives the heart icon state.
  Stream<bool> watchIsLiked(String postId, String uid) {
    return _db
        .collection('posts')
        .doc(postId)
        .collection('likes')
        .doc(uid)
        .snapshots()
        .map((d) => d.exists);
  }

  // --- Saved posts (bookmark) — stored per-user, not per-post ---
  Future<void> toggleSave(String uid, String postId, bool save) async {
    final ref =
        _db.collection('users').doc(uid).collection('saved').doc(postId);
    if (save) {
      await ref.set({'savedAt': FieldValue.serverTimestamp()});
    } else {
      await ref.delete();
    }
  }

  Stream<bool> watchIsSaved(String uid, String postId) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('saved')
        .doc(postId)
        .snapshots()
        .map((d) => d.exists);
  }

  Stream<List<String>> watchSavedPostIds(String uid) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('saved')
        .orderBy('savedAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.id).toList());
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> getPost(String postId) {
    return _db.collection('posts').doc(postId).get();
  }

  // --- Comments ---
  Future<void> addComment({
    required String postId,
    required String uid,
    required String username,
    required String text,
  }) async {
    final batch = _db.batch();
    final commentRef =
        _db.collection('posts').doc(postId).collection('comments').doc();
    batch.set(commentRef, {
      'uid': uid,
      'username': username,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(_db.collection('posts').doc(postId),
        {'commentsCount': FieldValue.increment(1)});
    await batch.commit();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchComments(String postId) {
    return _db
        .collection('posts')
        .doc(postId)
        .collection('comments')
        .orderBy('createdAt', descending: false)
        .snapshots();
  }

  // --- Stories (24-hour ephemeral, like real Instagram) ---
  Future<void> createStory({
    required String uid,
    required String username,
    required String avatarUrl,
    required String imageUrl,
  }) async {
    await _db.collection('stories').add({
      'uid': uid,
      'username': username,
      'avatarUrl': avatarUrl,
      'imageUrl': imageUrl,
      'createdAt': FieldValue.serverTimestamp(),
      'expiresAt': Timestamp.fromDate(
        DateTime.now().add(const Duration(hours: 24)),
      ),
    });
  }

  Future<String> uploadStoryImage(String uid, File file) async {
    final ref = _storage.ref(
        'stories/$uid/${DateTime.now().millisecondsSinceEpoch}.jpg');
    await ref.putFile(file);
    return await ref.getDownloadURL();
  }

  /// Active (non-expired) stories, newest first. Group by uid client-side
  /// to build one story-ring per user, like real Instagram's feed row.
  Stream<QuerySnapshot<Map<String, dynamic>>> watchActiveStories() {
    return _db
        .collection('stories')
        .where('expiresAt', isGreaterThan: Timestamp.now())
        .orderBy('expiresAt', descending: true)
        .snapshots();
  }

  // --- User search (prefix match on username, Instagram-style search tab) ---
  Future<List<AppUser>> searchUsers(String queryText) async {
    if (queryText.trim().isEmpty) return [];
    final q = queryText.trim().toLowerCase();
    final snap = await _db
        .collection('users')
        .orderBy('usernameLower')
        .startAt([q])
        .endAt(['$q\uf8ff'])
        .limit(20)
        .get();
    return snap.docs.map((d) => AppUser.fromMap(d.data(), d.id)).toList();
  }
}
