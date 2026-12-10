import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';
import '../models/username_taken_exception.dart';

class AuthService {
  // Lazy getters so unit/widget tests can build screens without a live
  // Firebase app; the plugin is only touched when an auth call is made.
  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseFirestore get _db => FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // --- Sign up ---
  Future<User?> signUp({
    required String email,
    required String password,
    required String username,
  }) async {
    final cleanName = username.trim();
    final usernameLower = cleanName.toLowerCase();

    final cred = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final uid = cred.user!.uid;

    final newUser = AppUser(
      uid: uid,
      username: cleanName,
      email: email,
      createdAt: DateTime.now(),
    );

    try {
      // Claim users/{uid} and the unique usernames/{name} handle atomically.
      // If the handle was taken between signup and here, the whole write is
      // rejected and the freshly-created auth user is rolled back below.
      await _db.runTransaction((tx) async {
        final nameRef = _db.collection('usernames').doc(usernameLower);
        final nameSnap = await tx.get(nameRef);
        if (nameSnap.exists) {
          throw UsernameTakenException(cleanName);
        }
        tx.set(nameRef, {'uid': uid});
        tx.set(_db.collection('users').doc(uid), newUser.toMap());
      });
    } catch (e) {
      // Don't leave an auth account without a profile behind.
      try {
        await cred.user!.delete();
      } catch (_) {}
      rethrow;
    }

    try {
      await cred.user!.sendEmailVerification();
    } catch (_) {
      // Verification email is best-effort; the user can resend from Settings.
    }
    return cred.user;
  }

  // --- Login ---
  Future<User?> login({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return cred.user;
    } on FirebaseAuthMultiFactorException {
      // Caller must handle the MFA second-factor challenge (e.resolver).
      rethrow;
    }
  }

  // --- MFA: enroll phone as second factor ---
  // Requires Firebase project on Identity Platform (Blaze plan).
  Future<void> enrollPhoneMfa({
    required String phoneNumber,
    required Function(String verificationId) onCodeSent,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('No signed-in user to enroll MFA for.');

    final session = await user.multiFactor.getSession();

    await _auth.verifyPhoneNumber(
      multiFactorSession: session,
      phoneNumber: phoneNumber,
      verificationCompleted: (PhoneAuthCredential credential) async {
        await user.multiFactor.enroll(
          PhoneMultiFactorGenerator.getAssertion(credential),
        );
      },
      verificationFailed: (FirebaseAuthException e) {
        throw e;
      },
      codeSent: (String verificationId, int? resendToken) {
        onCodeSent(verificationId);
      },
      codeAutoRetrievalTimeout: (String verificationId) {},
    );
  }

  Future<void> finishPhoneMfaEnrollment({
    required String verificationId,
    required String smsCode,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('No signed-in user.');

    final credential = PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode,
    );
    final assertion = PhoneMultiFactorGenerator.getAssertion(credential);
    await user.multiFactor.enroll(assertion, displayName: 'Primary phone');
  }

  // --- MFA: resolve second-factor challenge during login ---
  Future<UserCredential> resolveMfaSignIn({
    required MultiFactorResolver resolver,
    required String verificationId,
    required String smsCode,
  }) async {
    final credential = PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode,
    );
    final assertion = PhoneMultiFactorGenerator.getAssertion(credential);
    return await resolver.resolveSignIn(assertion);
  }

  Future<void> logout() async => _auth.signOut();

  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(email: email);
  }
}
