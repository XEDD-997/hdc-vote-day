import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import '../config.dart';
import '../data/firebase_repo.dart';
import '../models.dart';
import '../theme.dart';
import 'home.dart';

class Splash extends StatelessWidget {
  const Splash({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: brand,
      body: Center(child: CircularProgressIndicator(color: Colors.white)),
    );
  }
}

/// Signed out -> login. Signed in -> check approval.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Splash();
        }
        final user = snap.data;
        if (user == null) return const LoginScreen();
        return AccessGate(key: ValueKey(user.uid), user: user);
      },
    );
  }
}

/// Only emails the admin has approved can see the list. The database rules
/// enforce the same thing on the server.
class AccessGate extends StatefulWidget {
  const AccessGate({super.key, required this.user});
  final User user;

  @override
  State<AccessGate> createState() => _AccessGateState();
}

class _AccessGateState extends State<AccessGate> {
  late final Stream<String?> _role;
  late final FirebaseRepo _repo;

  @override
  void initState() {
    super.initState();
    _repo = FirebaseRepo(widget.user);
    final key = emailKey(widget.user.email ?? '');
    _role = FirebaseDatabase.instance
        .ref('allowed/$key')
        .onValue
        .map((e) => e.snapshot.value?.toString());
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<String?>(
      stream: _role,
      builder: (context, snap) {
        if (snap.hasError) {
          return PendingScreen(
            user: widget.user,
            problem: 'Could not check access: ${snap.error}',
          );
        }
        if (snap.connectionState == ConnectionState.waiting) {
          return const Splash();
        }
        final role = snap.data;
        if (role == 'admin' || role == 'volunteer') {
          return HomeScreen(repo: _repo, isAdmin: role == 'admin');
        }
        return PendingScreen(user: widget.user);
      },
    );
  }
}

/// Asks an admin for access. Skipped when this email already has access, so
/// an admin never sees (and can't accidentally "approve") themselves.
Future<void> sendAccessRequest(User user, {String? name}) async {
  final email = user.email ?? '';
  final key = emailKey(email);
  final role = await FirebaseDatabase.instance.ref('allowed/$key').get();
  if (role.value != null) return;
  await FirebaseDatabase.instance.ref('requests/$key').set({
    'email': email,
    'name': name ?? user.displayName ?? '',
    'at': ServerValue.timestamp,
  });
}

class PendingScreen extends StatefulWidget {
  const PendingScreen({super.key, required this.user, this.problem});
  final User user;
  final String? problem;

  @override
  State<PendingScreen> createState() => _PendingScreenState();
}

class _PendingScreenState extends State<PendingScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.problem == null) {
      sendAccessRequest(widget.user).then((_) {}, onError: (Object _) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.hourglass_top, size: 56, color: goldInk),
              const SizedBox(height: 16),
              const Text(
                'Waiting for approval',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Text(
                widget.problem ??
                    'Your request has been sent. Ask the admin to approve\n'
                        '${widget.user.email}\n\nThis screen opens the list '
                        'by itself once you are approved.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: muted, height: 1.4),
              ),
              const SizedBox(height: 28),
              OutlinedButton(
                onPressed: () => FirebaseAuth.instance.signOut(),
                child: const Text('Sign out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _creating = false;
  bool _busy = false;
  bool _hide = true;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String _message(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-credential':
        case 'wrong-password':
        case 'user-not-found':
          return 'Wrong email or password.';
        case 'email-already-in-use':
          return 'This email already has an account. Sign in instead.';
        case 'weak-password':
          return 'Use a password with at least 6 characters.';
        case 'invalid-email':
          return 'That email address is not valid.';
        case 'network-request-failed':
          return 'No internet connection.';
        default:
          return e.message ?? e.code;
      }
    }
    return e.toString();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    final name = _name.text.trim();
    if (email.isEmpty || password.isEmpty || (_creating && name.isEmpty)) {
      setState(() => _error = _creating
          ? 'Enter your name, email and a password.'
          : 'Enter your email and password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_creating) {
        final cred = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(email: email, password: password);
        final user = cred.user;
        if (user != null) {
          await user.updateDisplayName(name);
          await sendAccessRequest(user, name: name)
              .then((_) {}, onError: (Object _) {});
        }
      } else {
        await FirebaseAuth.instance
            .signInWithEmailAndPassword(email: email, password: password);
      }
    } catch (e) {
      if (mounted) setState(() => _error = _message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() => _error = 'Type your email first, then tap Forgot password.');
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Password reset email sent to $email')));
    } catch (e) {
      if (mounted) setState(() => _error = _message(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: brand,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 28, 22, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x40000000),
                          blurRadius: 24,
                          offset: Offset(0, 10),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(30),
                      child: Image.asset('assets/logo.png',
                          width: 112, height: 112, fit: BoxFit.cover),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  AppConfig.appName,
                  textAlign: TextAlign.center,
                  style: txt(34,
                      weight: FontWeight.w800, color: Colors.white, spacing: -1),
                ),
                const SizedBox(height: 2),
                Text(
                  AppConfig.listTitle,
                  textAlign: TextAlign.center,
                  style: txt(15, weight: FontWeight.w600, color: mint),
                ),
                const SizedBox(height: 28),
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x40000000),
                        blurRadius: 30,
                        offset: Offset(0, 14),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _creating ? 'Create your account' : 'Sign in',
                        style: txt(21, weight: FontWeight.w800, spacing: -0.3),
                      ),
                      const SizedBox(height: 14),
                      if (_creating) ...[
                        TextField(
                          controller: _name,
                          textCapitalization: TextCapitalization.words,
                          decoration: field(
                              label: 'Your name', icon: Icons.person_outline),
                        ),
                        const SizedBox(height: 10),
                      ],
                      TextField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        decoration:
                            field(label: 'Email', icon: Icons.alternate_email),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _password,
                        obscureText: _hide,
                        onSubmitted: (_) => _submit(),
                        decoration: field(
                          label: 'Password',
                          icon: Icons.lock_outline,
                          suffix: IconButton(
                            icon: Icon(_hide
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined),
                            onPressed: () => setState(() => _hide = !_hide),
                          ),
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 10),
                        Text(_error!,
                            style: TextStyle(color: Colors.red.shade700)),
                      ],
                      const SizedBox(height: 16),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: _busy ? null : _submit,
                        child: _busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : Text(_creating ? 'Create account' : 'Sign in'),
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                  _creating = !_creating;
                                  _error = null;
                                }),
                        child: Text(_creating
                            ? 'I already have an account'
                            : 'New volunteer? Create an account'),
                      ),
                      if (!_creating)
                        TextButton(
                          onPressed: _busy ? null : _reset,
                          child: const Text('Forgot password'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            ),
          ),
        ),
      ),
    );
  }
}
