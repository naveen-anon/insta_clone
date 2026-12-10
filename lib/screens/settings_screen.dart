import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/auth_service.dart';
import '../widgets/clay_container.dart';
import 'login_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _auth = AuthService();
  String? _status;
  bool _emailVerified = false;

  @override
  void initState() {
    super.initState();
    _refreshEmailStatus();
  }

  Future<void> _refreshEmailStatus() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await user.reload();
    } catch (_) {
      // Offline: fall back to the cached value.
    }
    final refreshed = FirebaseAuth.instance.currentUser;
    if (mounted) {
      setState(() => _emailVerified = refreshed?.emailVerified ?? false);
    }
  }

  Future<void> _resendVerification() async {
    try {
      await FirebaseAuth.instance.currentUser?.sendEmailVerification();
      if (mounted) setState(() => _status = 'Verification email sent.');
    } catch (e) {
      if (mounted) setState(() => _status = 'Error: $e');
    }
  }

  Future<void> _resetPassword() async {
    final email = FirebaseAuth.instance.currentUser?.email;
    if (email == null) return;
    try {
      await _auth.resetPassword(email);
      if (mounted) {
        setState(() => _status = 'Password reset email sent to $email');
      }
    } catch (e) {
      if (mounted) setState(() => _status = 'Error: $e');
    }
  }

  Future<void> _logout() async {
    await _auth.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE0E5EC),
      appBar: AppBar(
          title: const Text('Settings'),
          backgroundColor: Colors.transparent,
          elevation: 0),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Security',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            ClayContainer(
              borderRadius: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        _emailVerified ? Icons.verified : Icons.warning_amber,
                        color: _emailVerified ? Colors.green : Colors.orange,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(_emailVerified
                            ? 'Email verified'
                            : 'Email not verified'),
                      ),
                    ],
                  ),
                  if (!_emailVerified) ...[
                    const SizedBox(height: 10),
                    ElevatedButton(
                      onPressed: _resendVerification,
                      child: const Text('Resend verification email'),
                    ),
                  ],
                  const SizedBox(height: 14),
                  const Text(
                    'Two-factor authentication (SMS) needs the Firebase '
                    'Blaze (pay-as-you-go) plan — Identity Platform phone '
                    'second-factor isn\'t available on the free Spark plan. '
                    'The code for it already exists in auth_service.dart — '
                    'enable it later by upgrading the Firebase project and '
                    'turning Phone sign-in on in the console.',
                    style: TextStyle(color: Colors.black54, fontSize: 12.5),
                  ),
                  if (_status != null) ...[
                    const SizedBox(height: 10),
                    Text(_status!,
                        style: const TextStyle(color: Colors.black87)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Text('Account',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            ClayContainer(
              borderRadius: 20,
              child: Column(
                children: [
                  ListTile(
                    title: const Text('Reset password'),
                    leading: const Icon(Icons.lock_reset),
                    onTap: _resetPassword,
                  ),
                  const Divider(),
                  ListTile(
                    title: const Text('Log out'),
                    leading: const Icon(Icons.logout),
                    onTap: _logout,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
