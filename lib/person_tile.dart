import 'package:flutter/material.dart';

import '../screens/profile_screen.dart';
import '../services/svc.dart';
import 'common.dart';

/// Friend action buttons for [rel] (none | sent | received | friend). Calls [onChanged] after success.
List<Widget> friendActions(BuildContext context, String uid, String rel, VoidCallback onChanged) {
  Future<void> run(Future<void> Function() fn, {String? ok}) async {
    if (await guarded(context, fn)) {
      if (ok != null && context.mounted) snack(context, ok);
      await Rel.load();
      onChanged();
    }
  }

  switch (rel) {
    case 'none':
      return [FilledButton(onPressed: () {
        if (!Svc.me.emailVerified) return snack(context, 'Verify your email first.', err: true);
        run(() => Svc.sendRequest(uid), ok: 'Friend request sent.');
      }, child: const Text('Add Friend'))];
    case 'sent':
      return [OutlinedButton(onPressed: () => run(() => Svc.cancelRequest(uid)), child: const Text('Cancel request'))];
    case 'received':
      return [
        FilledButton(onPressed: () => run(() => Svc.respond(uid, true), ok: 'You are now friends.'), child: const Text('Confirm')),
        const SizedBox(width: 6),
        OutlinedButton(onPressed: () => run(() => Svc.respond(uid, false)), child: const Text('Delete')),
      ];
    case 'friend':
      return [OutlinedButton(onPressed: () async {
        if (await confirmDialog(context, 'Unfriend?', 'Remove this person from your friends?', ok: 'Unfriend', danger: true)) run(() => Svc.unfriend(uid));
      }, child: const Text('Unfriend'))];
  }
  return [];
}

class PersonTile extends StatelessWidget {
  final M user;
  final String rel;
  final VoidCallback onChanged;
  const PersonTile({super.key, required this.user, required this.rel, required this.onChanged});
  @override
  Widget build(BuildContext context) => ListTile(
        leading: Avatar(user, radius: 26),
        title: Text(user['fullName'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('@${user['username'] ?? ''}'),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(uid: user['id']))).then((_) => onChanged()),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: friendActions(context, user['id'], rel, onChanged)),
      );
}
