import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/config.dart';
import '../core/theme.dart';
import '../services/svc.dart';
import '../widgets/bondhon_logo.dart';
import '../widgets/common.dart';
import 'guest_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(), _email = TextEditingController(), _phone = TextEditingController();
  final _pw = TextEditingController(), _pw2 = TextEditingController();
  bool _signup = false, _busy = false, _agree = false, _show = false;

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _pw, _pw2]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _run(Future<void> Function() fn) async {
    setState(() => _busy = true);
    await guarded(context, fn);
    if (mounted) setState(() => _busy = false);
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    if (_signup && !_agree) return snack(context, 'Please accept the Terms and Privacy Policy.', err: true);
    _run(() async {
      if (_signup) {
        await Svc.signUp(name: _name.text.trim(), email: _email.text.trim(), phone: _phone.text.trim(), pw: _pw.text);
      } else {
        await Svc.signIn(_email.text.trim(), _pw.text);
      }
    });
  }

  String? _req(String? v) => (v == null || v.trim().isEmpty) ? 'Required' : null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _form,
                child: Column(children: [
                  const BondhonBrand(logoSize: 84, showTagline: false),
                  const SizedBox(height: 10),
                  Text('Bondhon e Swagoto', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text('Bondhutter sathe jukto hou', style: TextStyle(color: Theme.of(context).hintColor, fontSize: 15)),
                  const SizedBox(height: 20),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text(_signup ? 'Notun Account (Sign Up)' : 'Login koro', style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 12),
                        if (_signup) ...[
                          TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'Pura naam (Full name)'), textCapitalization: TextCapitalization.words,
                              validator: (v) => (v == null || v.trim().length < 2) ? 'Enter your full name' : null),
                          const SizedBox(height: 12),
                        ],
                        TextFormField(controller: _email, decoration: const InputDecoration(labelText: 'Email address'), keyboardType: TextInputType.emailAddress, autofillHints: const [AutofillHints.email],
                            validator: (v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v?.trim() ?? '') ? null : 'Enter a valid email'),
                        const SizedBox(height: 12),
                        if (_signup) ...[
                          TextFormField(controller: _phone, decoration: const InputDecoration(labelText: 'Mobile number'), keyboardType: TextInputType.phone,
                              validator: (v) => RegExp(r'^\+?[0-9 ()-]{7,16}$').hasMatch(v?.trim() ?? '') ? null : 'Enter a valid mobile number'),
                          const SizedBox(height: 12),
                        ],
                        TextFormField(
                          controller: _pw, obscureText: !_show,
                          decoration: InputDecoration(labelText: 'Password', suffixIcon: IconButton(icon: Icon(_show ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => _show = !_show))),
                          validator: (v) => (v == null || v.length < (_signup ? 8 : 1)) ? (_signup ? 'At least 8 characters' : 'Required') : null,
                        ),
                        if (_signup) ...[
                          const SizedBox(height: 12),
                          TextFormField(controller: _pw2, obscureText: !_show, decoration: const InputDecoration(labelText: 'Password abar likho (Confirm)'),
                              validator: (v) => v != _pw.text ? 'Passwords do not match' : _req(v)),
                          Row(children: [
                            Checkbox(value: _agree, onChanged: (v) => setState(() => _agree = v ?? false)),
                            Expanded(
                              child: Wrap(children: [
                                const Text('I agree to the '),
                                InkWell(onTap: () => launchUrl(Uri.parse(Config.termsUrl)), child: const Text('Terms', style: TextStyle(color: bondhonPink))),
                                const Text(' and '),
                                InkWell(onTap: () => launchUrl(Uri.parse(Config.privacyUrl)), child: const Text('Privacy Policy', style: TextStyle(color: bondhonPink))),
                              ]),
                            ),
                          ]),
                        ],
                        const SizedBox(height: 14),
                        GradientButton(
                          onPressed: _busy ? null : _submit,
                          child: _busy ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text(_signup ? 'Sign Up (Notun account)' : 'Log In'),
                        ),
                        if (!_signup) ...[
                          const SizedBox(height: 8),
                          OutlinedButton.icon(onPressed: _busy ? null : () => _run(Svc.google), icon: const Icon(Icons.g_mobiledata, size: 28), label: const Text('Google diye Continue koro')),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: _busy ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GuestScreen())),
                            icon: const Icon(Icons.visibility_outlined),
                            label: const Text('Guest hisebe Dekho'),
                          ),
                          TextButton(
                            onPressed: () {
                              final e = _email.text.trim();
                              if (e.isEmpty) return snack(context, 'Enter your email first.', err: true);
                              _run(() async {
                                await Svc.reset(e);
                                if (mounted) snack(context, 'Password reset email sent.');
                              });
                            },
                            child: const Text('Password bhule gechho?'),
                          ),
                        ],
                        TextButton(
                          onPressed: () => setState(() => _signup = !_signup),
                          child: Text(_signup ? 'Already account ache? Log in' : 'Notun account khulo'),
                        ),
                      ]),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
