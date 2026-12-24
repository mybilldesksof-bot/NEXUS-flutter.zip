import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/svc.dart';
import '../widgets/common.dart';
import '../widgets/person_tile.dart';

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});
  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  late Future<_Data> _f = _load();

  Future<_Data> _load() async {
    await Rel.load();
    final req = await Svc.db.collection('friendRequests').where('toUid', isEqualTo: Svc.uid).where('status', isEqualTo: 'pending').orderBy('createdAt', descending: true).limit(30).get();
    final reqUsers = <M>[];
    for (final d in req.docs) {
      final from = d.data()['fromUid'] as String;
      if (!Rel.blocked.contains(from)) reqUsers.add(await Svc.user(from));
    }
    final sug = await Svc.suggestions();
    final sugRel = <String, String>{for (final u in sug) u['id']: await Rel.of(u['id'])};
    final friends = <M>[for (final id in Rel.friends) if (!Rel.blocked.contains(id)) await Svc.user(id)];
    return _Data(reqUsers, sug, sugRel, friends);
  }

  void _reload() {
    Svc.forget(Svc.uid);
    setState(() => _f = _load());
  }

  Widget _section(String title, List<Widget> kids, String empty) => Card(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 4), child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold))),
          if (kids.isEmpty) EmptyState(empty) else ...kids,
        ]),
      );

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: () async {
          _reload();
          await _f;
        },
        child: FutureBuilder<_Data>(
          future: _f,
          builder: (_, s) {
            if (s.hasError) return ListView(children: [Padding(padding: const EdgeInsets.all(24), child: Text(errText(s.error!), style: const TextStyle(color: Colors.red)))]);
            if (!s.hasData) return ListView(padding: const EdgeInsets.all(10), children: const [SkeletonCard(), SkeletonCard()]);
            final d = s.data!;
            return ListView(padding: const EdgeInsets.all(10), children: [
              _section('Friend requests', [for (final u in d.requests) PersonTile(user: u, rel: 'received', onChanged: _reload)], 'No pending requests.'),
              _section('People you may know', [for (final u in d.suggestions) PersonTile(user: u, rel: d.sugRel[u['id']] ?? 'none', onChanged: _reload)], 'No suggestions right now.'),
              _section('Your friends (${d.friends.length})', [for (final u in d.friends) PersonTile(user: u, rel: 'friend', onChanged: _reload)], 'You have no friends yet. Use search to find people.'),
              const SizedBox(height: 30),
            ]);
          },
        ),
      );
}

class _Data {
  final List<M> requests, suggestions, friends;
  final Map<String, String> sugRel;
  _Data(this.requests, this.suggestions, this.sugRel, this.friends);
}
