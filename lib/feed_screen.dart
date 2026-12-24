import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/svc.dart';
import '../widgets/common.dart';
import '../widgets/post_card.dart';
import 'compose_screen.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});
  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  final _posts = <M>[];
  final _scroll = ScrollController();
  bool _public = false, _loading = false, _done = false, _first = true;
  Timestamp? _cursor;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) _load();
    });
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() {
      _posts.clear();
      _cursor = null;
      _done = false;
      _error = null;
      _first = true;
    });
    await _load();
  }

  Future<void> _load() async {
    if (_loading || _done) return;
    setState(() => _loading = true);
    try {
      final page = await Svc.feed(publicTab: _public, before: _cursor);
      if (page.length < (_public ? 1 : 1)) _done = true;
      if (page.isNotEmpty) {
        _posts.addAll(page);
        _cursor = page.last['createdAt'] as Timestamp?;
      }
    } catch (e) {
      _error = errText(e);
    }
    if (mounted) setState(() { _loading = false; _first = false; });
  }

  @override
  Widget build(BuildContext context) {
    final name = (Svc.me.displayName ?? '').split(' ').first;
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(10),
        children: [
          Card(
            child: ListTile(
              leading: FutureBuilder<M>(future: Svc.user(Svc.uid), builder: (_, s) => Avatar(s.data)),
              title: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(color: Theme.of(context).scaffoldBackgroundColor, borderRadius: BorderRadius.circular(99)),
                child: Text(name.isEmpty ? "What's on your mind?" : "What's on your mind, $name?", style: TextStyle(color: Theme.of(context).hintColor)),
              ),
              onTap: () => Navigator.push(context, MaterialPageRoute(fullscreenDialog: true, builder: (_) => const ComposeScreen())).then((v) {
                if (v == true) _refresh();
              }),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: SegmentedButton<bool>(
                segments: const [ButtonSegment(value: false, label: Text('Friends Feed')), ButtonSegment(value: true, label: Text('Public Posts'))],
                selected: {_public},
                onSelectionChanged: (v) {
                  _public = v.first;
                  _refresh();
                },
              ),
            ),
          ),
          if (_first) ...[const SkeletonCard(), const SkeletonCard()],
          if (_error != null) Card(child: Padding(padding: const EdgeInsets.all(14), child: Text(_error!, style: const TextStyle(color: Colors.red)))),
          for (final p in _posts)
            PostCard(
              key: ValueKey(p['id']),
              post: p,
              onRemoved: () => setState(() => _posts.removeWhere((x) => x['id'] == p['id'])),
            ),
          if (!_first && _posts.isEmpty && _error == null)
            EmptyState(_public ? 'No public posts yet.' : 'No posts yet. Add friends or create your first post!', icon: Icons.dynamic_feed),
          if (_loading && !_first) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}
