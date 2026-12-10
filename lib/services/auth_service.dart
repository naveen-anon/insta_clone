import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // --- Sign up ---
  Future<User?> signUp({
    required String email,
    required String password,
    required String username,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final uid = cred.user!.uid;

    final newUser = AppUser(
      uid: uid,
      username: username,
      email: email,
      createdAt: DateTime.now(),
    );

    await _db.collection('users').doc(uid).set(newUser.toMap());
    await cred.user!.sendEmailVerification();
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
