import 'package:flutter/material.dart';
import '../../../services/auth_service.dart';
import '../../core/theme.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    required this.authService,
    required this.onAuthenticated,
    this.onContinueAsGuest,
    this.initialSignUp = false,
  });

  final RiderAuthService authService;
  final VoidCallback onAuthenticated;
  final VoidCallback? onContinueAsGuest;
  final bool initialSignUp;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  late bool _isSignUp = widget.initialSignUp;
  bool _obscurePassword = true;
  bool _acceptedTerms = false;
  bool _isLoading = false;
  String? _statusNotice;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _statusNotice = null;
      _isLoading = true;
    });

    if (_isSignUp) {
      if (!_acceptedTerms) {
        setState(() {
          _isLoading = false;
          _statusNotice = 'Please accept Terms and Privacy Policy to continue.';
        });
        return;
      }
      if (_passwordCtrl.text != _confirmCtrl.text) {
        setState(() {
          _isLoading = false;
          _statusNotice = 'Passwords do not match.';
        });
        return;
      }
    }

    final ok = _isSignUp
        ? await widget.authService.registerWithEmail(
            email: _emailCtrl.text,
            password: _passwordCtrl.text,
            displayName: _nameCtrl.text,
          )
        : await widget.authService.signInWithEmail(
            email: _emailCtrl.text,
            password: _passwordCtrl.text,
          );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (ok) {
      widget.onAuthenticated();
    } else {
      setState(() {
        _statusNotice = widget.authService.lastError ?? 'Authentication failed.';
      });
    }
  }

  Future<void> _showForgotPassword() async {
    final email = _emailCtrl.text.trim();
    setState(() {
      _statusNotice = null;
      _isLoading = true;
    });
    final ok = await widget.authService.sendPasswordResetEmail(email);
    if (!mounted) return;
    setState(() => _isLoading = false);

    final msg = ok
        ? 'If an account exists for $email, a password reset link has been sent.'
        : (widget.authService.lastError ??
            'Could not send password reset email.');
    setState(() => _statusNotice = ok ? null : msg);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
    if (ok && mounted) {
      await _showEnterResetTokenDialog();
    }
  }

  Future<void> _showEnterResetTokenDialog() async {
    final tokenCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    String? err;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Reset Password'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Paste the reset token from your email (or click the link in the email).',
                style: TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: tokenCtrl,
                decoration: const InputDecoration(labelText: 'Reset token'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: passCtrl,
                obscureText: true,
                decoration:
                    const InputDecoration(labelText: 'New password (6+ chars)'),
              ),
              if (err != null) ...[
                const SizedBox(height: 8),
                Text(err!, style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 12)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
            FilledButton(
              onPressed: () async {
                final ok = await widget.authService.confirmPasswordReset(
                  token: tokenCtrl.text,
                  newPassword: passCtrl.text,
                );
                if (!ctx.mounted) return;
                if (ok) {
                  Navigator.pop(ctx);
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Password updated! You can now sign in.'),
                    ),
                  );
                } else {
                  setDialogState(() {
                    err = widget.authService.lastError ?? 'Reset failed.';
                  });
                }
              },
              child: const Text('Update Password'),
            ),
          ],
        ),
      ),
    );
    tokenCtrl.dispose();
    passCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.asset(
                  'assets/images/auth_riders.png',
                  height: 120,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _isSignUp ? 'Create your rider account' : 'Welcome back, rider',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 6),
              Text(
                _isSignUp
                    ? 'Sync your rides, groups, and safety contacts securely.'
                    : 'Sign in to access your groups, garage, and emergency card.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 24),
              if (_isSignUp) ...[
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Rider Name',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email Address',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _passwordCtrl,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: 'Password (6+ characters)',
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: IconButton(
                    tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
              ),
              if (_isSignUp) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _confirmCtrl,
                  obscureText: _obscurePassword,
                  decoration: const InputDecoration(
                    labelText: 'Confirm Password',
                    prefixIcon: Icon(Icons.lock_reset_rounded),
                  ),
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _acceptedTerms,
                  onChanged: (v) => setState(() => _acceptedTerms = v ?? false),
                  title: const Text(
                    'I agree to the Terms & Privacy Policy (location is shared only inside active rides).',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
              ] else
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _showForgotPassword,
                    child: const Text('Forgot password?'),
                  ),
                ),
              if (_statusNotice != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AlongsideTheme.emergencyRed.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: AlongsideTheme.emergencyRed,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _statusNotice!,
                          style: const TextStyle(
                            color: AlongsideTheme.emergencyRed,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton(
                  onPressed: _isLoading ? null : _submit,
                  child: _isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : Text(_isSignUp ? 'Create Account' : 'Sign In'),
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: TextButton(
                  onPressed: () => setState(() {
                    _isSignUp = !_isSignUp;
                    _statusNotice = null;
                  }),
                  child: Text(
                    _isSignUp
                        ? 'Already have an account? Sign In'
                        : 'New to Alongside? Sign Up',
                  ),
                ),
              ),
              if (widget.onContinueAsGuest != null)
                Center(
                  child: TextButton(
                    onPressed: widget.onContinueAsGuest,
                    child: const Text('Continue with local offline profile'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
