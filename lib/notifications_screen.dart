import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../services/svc.dart';
import '../widgets/common.dart';
import 'profile_screen.dart';

const _text = {
  'friend_request': 'sent you a friend request',
  'friend_accepted': 'accepted your friend request',
  'like': 'reacted to your post',
  'comment': 'commented on your post',
  'reply': 'replied to your comment',
  'friend_post': 'shared a new post',
  'mention': 'mentioned you in a comment',
};

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 0),
        child: Row(children: [
          Expanded(child: Text('Notifications', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold))),
          TextButton(
            onPressed: () => guarded(context, () async {
              await Svc.call('markAllNotificationsRead');
              if (context.mounted) snack(context, 'All marked as read.');
            }),
            child: const Text('Mark all as read'),
          ),
        ]),
      ),
      Expanded(
        child: StreamBuilder<QuerySnapshot<M>>(
          stream: Svc.notifications(),
          builder: (_, s) {
            if (s.hasError) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(errText(s.error!), style: const TextStyle(color: Colors.red))));
            if (!s.hasData) return ListView(padding: const EdgeInsets.all(10), children: const [SkeletonCard(), SkeletonCard()]);
            final docs = s.data!.docs.where((d) => !Rel.blocked.contains(d.data()['fromUid'])).toList();
            if (docs.isEmpty) return const EmptyState('No notifications yet.', icon: Icons.notifications_none);
            return ListView.builder(
              itemCount: docs.length,
              itemBuilder: (_, i) => _NotifTile(id: docs[i].id, n: docs[i].data()),
            );
          },
        ),
      ),
    ]);
  }
}

class _NotifTile extends StatelessWidget {
  final String id;
  final M n;
  const _NotifTile({required this.id, required this.n});

  @override
  Widget build(BuildContext context) {
    final unread = n['read'] != true;
    final from = n['fromUid'] as String?;
    return FutureBuilder<M?>(
      future: from == null ? Future.value(null) : Svc.user(from),
      builder: (_, s) {
        final u = s.data;
        final isAnn = from == null;
        return Container(
          color: unread ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.08) : null,
          child: ListTile(
            leading: isAnn ? const CircleAvatar(child: Icon(Icons.campaign)) : Avatar(u, radius: 24),
            title: isAnn
                ? Text(n['title'] ?? 'Announcement', style: const TextStyle(fontWeight: FontWeight.bold))
                : RichText(text: TextSpan(style: DefaultTextStyle.of(context).style, children: [
                    TextSpan(text: u?['fullName'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                    TextSpan(text: ' ${_text[n['type']] ?? ''}'),
                  ])),
            subtitle: Text(isAnn ? '${n['body'] ?? ''}\n${timeAgo(n['createdAt'])}' : timeAgo(n['createdAt'])),
            isThreeLine: isAnn,
            trailing: unread ? const Icon(Icons.circle, size: 10, color: bondhonPink) : null,
            onTap: () async {
              if (unread) await Svc.db.collection('notifications').doc(id).update({'read': true}).catchError((_) {});
              if (!context.mounted) return;
              if (from != null && (n['type'] == 'friend_request' || n['type'] == 'friend_accepted')) {
                Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(uid: from)));
              }
            },
          ),
        );
      },
    );
  }
}
