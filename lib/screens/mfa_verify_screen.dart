import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/auth_service.dart';
import '../widgets/clay_container.dart';
import 'feed_screen.dart';

/// Shown mid-login when Firebase throws FirebaseAuthMultiFactorException,
/// i.e. the account has a phone second-factor enrolled and must confirm it.
class MfaVerifyScreen extends StatefulWidget {
  final MultiFactorResolver resolver;
  const MfaVerifyScreen({super.key, required this.resolver});

  @override
  State<MfaVerifyScreen> createState() => _MfaVerifyScreenState();
}

class _MfaVerifyScreenState extends State<MfaVerifyScreen> {
  final _auth = AuthService();
  final _codeCtrl = TextEditingController();
  String? _verificationId;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _sendCode();
  }

  Future<void> _sendCode() async {
    final hint = widget.resolver.hints.first as PhoneMultiFactorInfo;
    await FirebaseAuth.instance.verifyPhoneNumber(
      multiFactorSession: widget.resolver.session,
      multiFactorInfo: hint,
      phoneNumber: null, // not needed when multiFactorInfo is provided
      verificationCompleted: (_) {},
      verificationFailed: (e) => setState(() => _error = e.message),
      codeSent: (verificationId, _) =>
          setState(() => _verificationId = verificationId),
      codeAutoRetrievalTimeout: (_) {},
    );
  }

  Future<void> _verify() async {
    if (_verificationId == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _auth.resolveMfaSignIn(
        resolver: widget.resolver,
        verificationId: _verificationId!,
        smsCode: _codeCtrl.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const FeedScreen()),
        (_) => false,
      );
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE0E5EC),
      appBar: AppBar(title: const Text('Verify it\'s you'), backgroundColor: Colors.transparent, elevation: 0),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ClayContainer(
            borderRadius: 28,
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Enter the 6-digit code sent to your phone'),
                const SizedBox(height: 16),
                TextField(
                  controller: _codeCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'SMS code'),
                ),
                const SizedBox(height: 16),
                if (_error != null)
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _loading ? null : _verify,
                    child: _loading
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Verify'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
