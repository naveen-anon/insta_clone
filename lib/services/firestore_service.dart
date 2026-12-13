import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../models/user_model.dart';
import '../models/username_taken_exception.dart';

class FirestoreService {
  // Lazy getters so widgets/tests can construct the service without a live
  // Firebase app; the plugins are only touched when a call is made.
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  FirebaseStorage get _storage => FirebaseStorage.instance;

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
    final userRef = _db.collection('users').doc(uid);
    final newName = username?.trim();

    // Bio/avatar-only update (Edit profile always passes a username, but keep
    // this path safe for future callers).
    if (newName == null || newName.isEmpty) {
      final data = <String, dynamic>{};
      if (bio != null) data['bio'] = bio;
      if (avatarUrl != null) data['avatarUrl'] = avatarUrl;
      if (data.isNotEmpty) await userRef.update(data);
      return;
    }

    final newLower = newName.toLowerCase();
    await _db.runTransaction((tx) async {
      final userSnap = await tx.get(userRef);
      final oldData = userSnap.data() ?? const <String, dynamic>{};
      final oldLower = (oldData['usernameLower'] as String?) ??
          (oldData['username'] as String?)?.toLowerCase() ??
          '';

      if (oldLower != newLower) {
        final newNameRef = _db.collection('usernames').doc(newLower);
        final newNameSnap = await tx.get(newNameRef);
        if (newNameSnap.exists && newNameSnap.data()?['uid'] != uid) {
          throw UsernameTakenException(newName);
        }

        DocumentReference<Map<String, dynamic>>? oldNameRef;
        DocumentSnapshot<Map<String, dynamic>>? oldNameSnap;
        if (oldLower.isNotEmpty) {
          oldNameRef = _db.collection('usernames').doc(oldLower);
          oldNameSnap = await tx.get(oldNameRef);
        }

        if (!newNameSnap.exists) {
          tx.set(newNameRef, {'uid': uid});
        }
        if (oldNameRef != null &&
            oldNameSnap != null &&
            oldNameSnap.exists &&
            oldNameSnap.data()?['uid'] == uid) {
          tx.delete(oldNameRef);
        }
      }

      tx.update(userRef, {
        'username': newName,
        'usernameLower': newLower,
        if (bio != null) 'bio': bio,
        if (avatarUrl != null) 'avatarUrl': avatarUrl,
      });
    });
  }

  /// Backfills `usernameLower` + the unique handle doc for accounts created
  /// before username search/uniqueness existed. Safe to call on every launch.
  Future<void> ensureUserSearchFields(String uid) async {
    final userRef = _db.collection('users').doc(uid);
    final userSnap = await userRef.get();
    if (!userSnap.exists) return;
    final data = userSnap.data()!;
    final username = (data['username'] as String? ?? '').trim();
    if (username.isEmpty) return;
    final lower = username.toLowerCase();
    if (data['usernameLower'] == lower) return;

    await _db.runTransaction((tx) async {
      final nameRef = _db.collection('usernames').doc(lower);
      final nameSnap = await tx.get(nameRef);
      // Leave the handle alone if another account already owns it.
      if (nameSnap.exists && nameSnap.data()?['uid'] != uid) return;
      if (!nameSnap.exists) tx.set(nameRef, {'uid': uid});
      tx.update(userRef, {'usernameLower': lower});
    });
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
    String imagePath = '',
    required String caption,
  }) async {
    final ref = await _db.collection('posts').add({
      'uid': uid,
      'username': username,
      'avatarUrl': avatarUrl,
      'imageUrl': imageUrl,
      if (imagePath.isNotEmpty) 'imagePath': imagePath,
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

  Stream<QuerySnapshot<Map<String, dynamic>>> watchFeed({int limit = 30}) {
    return _db
        .collection('posts')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots();
  }

  /// Posts created by [uid], newest first, for the profile grid.
  Stream<QuerySnapshot<Map<String, dynamic>>> watchUserPosts(
    String uid, {
    int limit = 60,
  }) {
    return _db
        .collection('posts')
        .where('uid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots();
  }

  /// Live single post document, used by the post detail screen.
  Stream<DocumentSnapshot<Map<String, dynamic>>> watchPost(String postId) {
    return _db.collection('posts').doc(postId).snapshots();
  }

  Future<({String url, String path})> uploadPostImage(
      String uid, File file) async {
    final path = 'posts/$uid/${DateTime.now().millisecondsSinceEpoch}.jpg';
    final ref = _storage.ref(path);
    await ref.putFile(file);
    return (url: await ref.getDownloadURL(), path: path);
  }

  /// Deletes [postId] (owner only) along with its likes, comments, the
  /// author's saved bookmark, the Storage image and the posts counter.
  Future<void> deletePost(String postId) async {
    final postRef = _db.collection('posts').doc(postId);
    final snap = await postRef.get();
    if (!snap.exists) return;
    final data = snap.data()!;
    final uid = (data['uid'] as String?) ?? '';

    // Subcollections are not cascade-deleted by Firestore, and the rules let
    // the post owner remove other users' likes/comments while deleting.
    await _deleteAll(postRef.collection('likes'));
    await _deleteAll(postRef.collection('comments'));
    await postRef.delete();

    if (uid.isNotEmpty) {
      final userRef = _db.collection('users').doc(uid);
      final userSnap = await userRef.get();
      final count = (userSnap.data()?['postsCount'] as int?) ?? 0;
      await userRef.update({'postsCount': count > 0 ? count - 1 : 0});
      // Drop the author's own bookmark; other users' dangling saved ids are
      // already hidden by SavedPostsScreen when the post no longer exists.
      try {
        await userRef.collection('saved').doc(postId).delete();
      } catch (_) {
        // Not bookmarked; nothing to remove.
      }
    }

    final imagePath = (data['imagePath'] as String?)?.trim() ?? '';
    final path = imagePath.isNotEmpty
        ? imagePath
        : storagePathFromDownloadUrl((data['imageUrl'] as String?) ?? '');
    if (path != null && path.isNotEmpty) {
      try {
        await _storage.ref(path).delete();
      } catch (_) {
        // The file may already be gone; the post doc is what matters.
      }
    }
  }

  Future<void> _deleteAll(
      CollectionReference<Map<String, dynamic>> collection) async {
    const pageSize = 400;
    while (true) {
      final snap = await collection.limit(pageSize).get();
      if (snap.docs.isEmpty) return;
      final batch = _db.batch();
      for (final doc in snap.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
      if (snap.docs.length < pageSize) return;
    }
  }

  /// Recovers the Storage object path from a Firebase Storage download URL,
  /// for posts created before `imagePath` was stored on the document.
  static String? storagePathFromDownloadUrl(String url) {
    const marker = '/o/';
    final index = url.indexOf(marker);
    if (index < 0) return null;
    final encoded = url.substring(index + marker.length).split('?').first;
    if (encoded.isEmpty) return null;
    try {
      return Uri.decodeComponent(encoded);
    } catch (_) {
      return null;
    }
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
    required String imagePath,
  }) async {
    await _db.collection('stories').add({
      'uid': uid,
      'username': username,
      'avatarUrl': avatarUrl,
      'imageUrl': imageUrl,
      'imagePath': imagePath,
      'createdAt': FieldValue.serverTimestamp(),
      'expiresAt': Timestamp.fromDate(
        DateTime.now().add(const Duration(hours: 24)),
      ),
    });
  }

  Future<({String url, String path})> uploadStoryImage(
      String uid, File file) async {
    final path = 'stories/$uid/${DateTime.now().millisecondsSinceEpoch}.jpg';
    final ref = _storage.ref(path);
    await ref.putFile(file);
    return (url: await ref.getDownloadURL(), path: path);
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

  /// Deletes expired story docs (any signed-in user may clean these up via
  /// the rules TTL check) and removes the Storage file for the current user's
  /// own stories. Keeps the feed from accumulating dead documents forever.
  Future<void> cleanupExpiredStories({String? currentUid}) async {
    final snap = await _db
        .collection('stories')
        .where('expiresAt', isLessThanOrEqualTo: Timestamp.now())
        .limit(100)
        .get();
    if (snap.docs.isEmpty) return;

    if (currentUid != null) {
      for (final doc in snap.docs) {
        if (doc.data()['uid'] != currentUid) continue;
        final path = doc.data()['imagePath'];
        if (path is String && path.isNotEmpty) {
          try {
            await _storage.ref(path).delete();
          } catch (_) {
            // File may already be gone; deleting the doc is what matters.
          }
        }
      }
    }

    final batch = _db.batch();
    for (final doc in snap.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  // --- Direct messages (1:1) ---

  /// Deterministic conversation id shared by both participants.
  String conversationIdFor(String uidA, String uidB) {
    final ids = [uidA, uidB]..sort();
    return '${ids[0]}_${ids[1]}';
  }

  /// Conversations the user takes part in, newest activity first.
  Stream<QuerySnapshot<Map<String, dynamic>>> watchConversations(String uid) {
    return _db
        .collection('conversations')
        .where('participants', arrayContains: uid)
        .orderBy('updatedAt', descending: true)
        .limit(50)
        .snapshots();
  }

  /// Messages in [conversationId], newest first. The `participants` filter
  /// keeps the security-rule check provable for this list query (rules are
  /// not filters), and each message carries the participants array for it.
  Stream<QuerySnapshot<Map<String, dynamic>>> watchMessages({
    required String conversationId,
    required String uid,
    int limit = 100,
  }) {
    return _db
        .collection('conversations')
        .doc(conversationId)
        .collection('messages')
        .where('participants', arrayContains: uid)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots();
  }

  /// Appends [text] to the 1:1 thread, creating the conversation doc on the
  /// first message. The batch keeps the inbox preview in sync atomically.
  Future<void> sendMessage({
    required String fromUid,
    required String toUid,
    required String text,
  }) async {
    if (fromUid == toUid) return;
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final ids = [fromUid, toUid]..sort();
    final conversationRef =
        _db.collection('conversations').doc(conversationIdFor(fromUid, toUid));
    final messageRef = conversationRef.collection('messages').doc();

    final batch = _db.batch();
    batch.set(messageRef, {
      'senderId': fromUid,
      'participants': ids,
      'text': trimmed,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(
      conversationRef,
      {
        'participants': ids,
        'lastMessage': trimmed,
        'lastSenderId': fromUid,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    await batch.commit();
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
