import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../widgets/bondhon_logo.dart';

/// "Guest hisebe Dekho": a read-only welcome tour shown WITHOUT signing in.
/// The backend only serves content to signed-in users, so this screen makes no
/// Firebase calls and shows no real user data. It only explains what Bondhon offers.
class GuestScreen extends StatelessWidget {
  const GuestScreen({super.key});

  static const _items = [
    (Icons.dynamic_feed, 'Bondhuder Feed', 'Bondhuder post, photo ar update ek jaygay.'),
    (Icons.people, 'Bondhu banao', 'Manush khujo, friend request pathao, mutual bondhu dekho.'),
    (Icons.favorite, 'Like, Comment, Share', 'Reaction dao, comment koro, post share koro.'),
    (Icons.notifications, 'Notification', 'Notun request, like ar comment sathe sathe jano.'),
    (Icons.lock, 'Privacy ar Safety', 'Nijer post-er audience thik koro, Block ar Report kore nijeke surokkhito rakho.'),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Guest hisebe Dekho', style: TextStyle(fontSize: 20, color: null))),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(padding: const EdgeInsets.all(16), children: [
              const Center(child: BondhonBrand(logoSize: 72)),
              const SizedBox(height: 16),
              Text('Bondhon e ki ki pabe', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              for (final i in _items)
                Card(
                  child: ListTile(
                    leading: CircleAvatar(backgroundColor: bondhonPink.withValues(alpha: 0.12), child: Icon(i.$1, color: bondhonPink)),
                    title: Text(i.$2, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(i.$3),
                  ),
                ),
              const SizedBox(height: 8),
              const Text('Post dekhte ba bondhu banate Login ba Sign Up korte hobe.', textAlign: TextAlign.center),
              const SizedBox(height: 12),
              GradientButton(onPressed: () => Navigator.pop(context), child: const Text('Login / Sign Up koro')),
            ]),
          ),
        ),
      );
}
