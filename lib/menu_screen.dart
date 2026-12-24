import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/config.dart';
import '../main.dart' show themeMode;
import '../services/svc.dart';
import '../widgets/common.dart';
import 'profile_screen.dart';

class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key});

  Widget _t(BuildContext c, IconData i, String t, VoidCallback f) => ListTile(leading: Icon(i), title: Text(t), onTap: f);
  void _push(BuildContext c, Widget w) => Navigator.push(c, MaterialPageRoute(builder: (_) => w));
  void _open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(10), children: [
      Card(
        child: FutureBuilder<M>(
          future: Svc.user(Svc.uid),
          builder: (_, s) => ListTile(
            leading: Avatar(s.data, radius: 28),
            title: Text(s.data?['fullName'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: const Text('See your profile'),
            onTap: () => _push(context, ProfileScreen(uid: Svc.uid)),
          ),
        ),
      ),
      Card(child: Column(children: [
        _t(context, Icons.block, 'Blocked users', () => _push(context, const BlockedScreen())),
        _t(context, Icons.manage_accounts_outlined, 'Account settings', () => _push(context, const AccountScreen())),
        ListTile(
          leading: const Icon(Icons.brightness_6_outlined),
          title: const Text('Theme'),
          trailing: ValueListenableBuilder<ThemeMode>(
            valueListenable: themeMode,
            builder: (_, m, __) => DropdownButton<ThemeMode>(
              value: m, underline: const SizedBox.shrink(),
              items: const [DropdownMenuItem(value: ThemeMode.system, child: Text('System')), DropdownMenuItem(value: ThemeMode.light, child: Text('Light')), DropdownMenuItem(value: ThemeMode.dark, child: Text('Dark'))],
              onChanged: (v) => themeMode.value = v!,
            ),
          ),
        ),
      ])),
      Card(child: Column(children: [
        _t(context, Icons.privacy_tip_outlined, 'Privacy Policy', () => _open(Config.privacyUrl)),
        _t(context, Icons.description_outlined, 'Terms and Conditions', () => _open(Config.termsUrl)),
        _t(context, Icons.groups_outlined, 'Community Guidelines', () => _open(Config.guidelinesUrl)),
        _t(context, Icons.delete_outline, 'Account deletion information', () => _open(Config.deleteAccountUrl)),
      ])),
      Card(child: _t(context, Icons.logout, 'Log out', Svc.signOut)),
    ]);
  }
}

class BlockedScreen extends StatefulWidget {
  const BlockedScreen({super.key});
  @override
  State<BlockedScreen> createState() => _BlockedScreenState();
}

class _BlockedScreenState extends State<BlockedScreen> {
  late Future<List<M>> _f = _load();
  Future<List<M>> _load() async {
    final s = await Svc.db.collection('blockedUsers').where('blockerId', isEqualTo: Svc.uid).get();
    return [for (final d in s.docs) await Svc.user(d.data()['blockedId'] as String)];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Blocked users', style: TextStyle(fontSize: 20, color: null))),
        body: FutureBuilder<List<M>>(
          future: _f,
          builder: (_, s) {
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
            if (s.data!.isEmpty) return const EmptyState("You haven't blocked anyone.", icon: Icons.block);
            return ListView(children: [
              for (final u in s.data!)
                ListTile(
                  leading: Avatar(u), title: Text(u['fullName'] ?? ''),
                  trailing: OutlinedButton(onPressed: () async { if (await guarded(context, () => Svc.unblock(u['id']))) setState(() => _f = _load()); }, child: const Text('Unblock')),
                ),
            ]);
          },
        ),
      );
}

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});
  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _newPw = TextEditingController(), _newEmail = TextEditingController();
  User get _u => Svc.me;

  /// Asks for the current password (email accounts) and re-authenticates.
  Future<bool> _reauth() async {
    if (!Svc.usesPassword) {
      try {
        await _u.reauthenticateWithProvider(GoogleAuthProvider());
        return true;
      } catch (e) {
        if (mounted) snack(context, errText(e), err: true);
        return false;
      }
    }
    final pw = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm your password'),
        content: TextField(controller: pw, obscureText: true, autofocus: true, decoration: const InputDecoration(labelText: 'Current password')),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm'))],
      ),
    );
    if (ok != true || !mounted) return false;
    return guarded(context, () => Svc.reauth(pw.text));
  }

  Widget _sec(String title, List<Widget> kids) => Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)), const SizedBox(height: 10), ...kids])));

  @override
  Widget build(BuildContext context) {
    final pw = Svc.usesPassword;
    return Scaffold(
      appBar: AppBar(title: const Text('Account', style: TextStyle(fontSize: 20, color: null))),
      body: ListView(padding: const EdgeInsets.all(10), children: [
        if (pw) _sec('Change password', [
          TextField(controller: _newPw, obscureText: true, decoration: const InputDecoration(labelText: 'New password (min 8 characters)')),
          const SizedBox(height: 10),
          FilledButton(onPressed: () async {
            if (_newPw.text.length < 8) return snack(context, 'Password must be at least 8 characters.', err: true);
            if (await _reauth() && mounted && await guarded(context, () => _u.updatePassword(_newPw.text))) { _newPw.clear(); if (mounted) snack(context, 'Password changed.'); }
          }, child: const Text('Update password')),
        ]),
        if (pw) _sec('Change email', [
          TextField(controller: _newEmail, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'New email address')),
          const SizedBox(height: 10),
          FilledButton(onPressed: () async {
            if (!_newEmail.text.contains('@')) return snack(context, 'Enter a valid email.', err: true);
            if (await _reauth() && mounted && await guarded(context, () => _u.verifyBeforeUpdateEmail(_newEmail.text.trim()))) { if (mounted) snack(context, 'Check your new email to confirm the change.'); }
          }, child: const Text('Send confirmation')),
        ]),
        _sec('Download my data', [
          const Text('Get a JSON copy of your profile, posts, comments and friends.'),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: () => guarded(context, () async {
            final d = await Svc.call('exportMyData');
            await Share.share(const JsonEncoder.withIndent('  ').convert(d), subject: 'bondhon-data.json');
          }), child: const Text('Export')),
        ]),
        _sec('Deactivate account', [
          const Text('Hide your account. You can reactivate it by logging in again.'),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: () async {
            if (await confirmDialog(context, 'Deactivate account?', 'Your profile and posts will be hidden until you log in again.', ok: 'Deactivate')) {
              if (mounted) await guarded(context, () async { await Svc.call('deactivateMyAccount'); await Svc.signOut(); });
            }
          }, child: const Text('Deactivate')),
        ]),
        _sec('Delete account permanently', [
          const Text('Removes your profile, posts, comments, friendships, messages and photos. This cannot be undone.'),
          const SizedBox(height: 10),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: _delete,
            child: const Text('Delete my account'),
          ),
        ]),
      ]),
    );
  }

  Future<void> _delete() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete account?'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('This permanently deletes your account and data. Type DELETE to confirm.'),
          const SizedBox(height: 10),
          TextField(controller: c, decoration: const InputDecoration(hintText: 'DELETE')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700), onPressed: () => Navigator.pop(ctx, c.text.trim() == 'DELETE'), child: const Text('Delete forever')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (!await _reauth() || !mounted) return;
    await _u.getIdToken(true);
    if (!mounted) return;
    if (await guarded(context, () => Svc.call('deleteMyAccount', {'confirm': 'DELETE'}))) {
      await Svc.signOut().catchError((_) {});
    }
  }
}
