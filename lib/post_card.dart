import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../screens/compose_screen.dart';
import '../screens/profile_screen.dart';
import '../services/svc.dart';
import 'common.dart';

const kReactions = {'like': '👍', 'love': '❤️', 'haha': '😂', 'wow': '😮', 'sad': '😢', 'angry': '😡'};
const kReasons = {
  'fake_account': 'Fake account', 'harassment': 'Harassment', 'spam': 'Spam',
  'inappropriate_photos': 'Inappropriate photos', 'hate_speech': 'Hate speech', 'other': 'Other violation',
};

Future<void> showReportSheet(BuildContext context, {required String type, required String targetId, required String targetUserId}) async {
  String reason = 'spam';
  final details = TextEditingController();
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Report $type', style: Theme.of(ctx).textTheme.titleLarge),
          RadioGroup<String>(
            groupValue: reason,
            onChanged: (v) => setS(() => reason = v!),
            child: Column(children: [for (final e in kReasons.entries) RadioListTile<String>(dense: true, value: e.key, title: Text(e.value))]),
          ),
          TextField(controller: details, maxLength: 1000, maxLines: 2, decoration: const InputDecoration(hintText: 'Details (optional)')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () async {
              final ok = await guarded(ctx, () => Svc.report(type: type, targetId: targetId, targetUserId: targetUserId, reason: reason, details: details.text.trim()));
              if (ok && ctx.mounted) {
                Navigator.pop(ctx);
                snack(context, 'Thanks. Our team will review this report.');
              }
            },
            child: const Text('Submit report'),
          ),
        ]),
      ),
    ),
  );
}

class PostCard extends StatefulWidget {
  final M post;
  final VoidCallback onRemoved;
  const PostCard({super.key, required this.post, required this.onRemoved});
  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  late M p = widget.post;
  M? _author;
  String? _react;
  late int _likes = (p['likesCount'] ?? 0) as int;
  late int _comments = (p['commentsCount'] ?? 0) as int;

  bool get _mine => p['authorId'] == Svc.uid;

  @override
  void initState() {
    super.initState();
    Svc.user(p['authorId']).then((u) => mounted ? setState(() => _author = u) : null);
    Svc.myReaction(p['id']).then((r) => mounted ? setState(() => _react = r) : null);
  }

  Future<void> _setReaction(String r) async {
    final prev = _react;
    await guarded(context, () async {
      await Svc.react(p['id'], prev, r);
      setState(() {
        if (prev == r) {
          _react = null;
          _likes--;
        } else {
          if (prev == null) _likes++;
          _react = r;
        }
      });
    });
  }

  void _pickReaction() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            for (final e in kReactions.entries)
              InkWell(
                borderRadius: BorderRadius.circular(30),
                onTap: () {
                  Navigator.pop(ctx);
                  _setReaction(e.key);
                },
                child: Padding(padding: const EdgeInsets.all(6), child: Text(e.value, style: const TextStyle(fontSize: 30))),
              ),
          ]),
        ),
      ),
    );
  }

  Future<void> _delete() async {
    if (!await confirmDialog(context, 'Delete post?', 'This cannot be undone.', ok: 'Delete', danger: true)) return;
    if (!mounted) return;
    if (await guarded(context, () => Svc.db.collection('posts').doc(p['id']).delete())) widget.onRemoved();
  }

  Future<void> _edit() async {
    final t = TextEditingController(text: p['text'] ?? '');
    String privacy = p['privacy'];
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Edit post', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 8),
            TextField(controller: t, maxLines: 5, maxLength: 5000),
            PrivacyDropdown(value: privacy, onChanged: (v) => setS(() => privacy = v)),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () async {
                final ok = await guarded(ctx, () => Svc.db.collection('posts').doc(p['id']).update({'text': t.text.trim(), 'privacy': privacy, 'updatedAt': FieldValue.serverTimestamp()}));
                if (ok && ctx.mounted) {
                  Navigator.pop(ctx);
                  setState(() => p = {...p, 'text': t.text.trim(), 'privacy': privacy, 'updatedAt': Timestamp.now()});
                }
              },
              child: const Text('Save'),
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _share() async {
    if (!Svc.me.emailVerified) return snack(context, 'Verify your email first.', err: true);
    final t = TextEditingController();
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Share post', style: Theme.of(ctx).textTheme.titleLarge),
          TextField(controller: t, maxLines: 3, maxLength: 1000, decoration: const InputDecoration(hintText: 'Say something about this…')),
          FilledButton(
            onPressed: () async {
              final ok = await guarded(ctx, () => Svc.createPost(
                    text: t.text.trim(), images: const [], privacy: 'friends',
                    shared: {'postId': p['id'], 'authorName': _author?['fullName'] ?? '', 'text': (() { final t = (p['text'] ?? '') as String; return t.length > 500 ? t.substring(0, 500) : t; })()},
                  ));
              if (ok && ctx.mounted) {
                Navigator.pop(ctx);
                snack(context, 'Shared with your friends.');
              }
            },
            child: const Text('Share now'),
          ),
        ]),
      ),
    );
  }

  void _openProfile() => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(uid: p['authorId'])));

  @override
  Widget build(BuildContext context) {
    final imgs = List<String>.from(p['imageUrls'] ?? const []);
    final privIcon = {'public': Icons.public, 'friends': Icons.people, 'private': Icons.lock}[p['privacy']];
    final shared = p['shared'] as Map?;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ListTile(
          leading: GestureDetector(onTap: _openProfile, child: Avatar(_author)),
          title: GestureDetector(onTap: _openProfile, child: Text(_author?['fullName'] ?? '…', style: const TextStyle(fontWeight: FontWeight.bold))),
          subtitle: Row(children: [Text(timeAgo(p['createdAt'])), const Text(' · '), Icon(privIcon, size: 13), if (p['updatedAt'] != null) const Text(' · edited')]),
          trailing: PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'edit') _edit();
              if (v == 'delete') _delete();
              if (v == 'hide') {
                if (await guarded(context, () => Svc.hidePost(p['id']))) widget.onRemoved();
              }
              if (v == 'report') showReportSheet(context, type: 'post', targetId: p['id'], targetUserId: p['authorId']);
              if (v == 'block') {
                if (await confirmDialog(context, 'Block ${_author?['fullName']}?', 'You will no longer see each other\'s content and any friendship will be removed.', ok: 'Block', danger: true)) {
                  if (mounted && await guarded(context, () => Svc.block(p['authorId']))) widget.onRemoved();
                }
              }
            },
            itemBuilder: (_) => _mine
                ? const [PopupMenuItem(value: 'edit', child: Text('Edit post')), PopupMenuItem(value: 'delete', child: Text('Delete post'))]
                : [
                    const PopupMenuItem(value: 'hide', child: Text('Hide post')),
                    const PopupMenuItem(value: 'report', child: Text('Report post')),
                    PopupMenuItem(value: 'block', child: Text('Block ${_author?['fullName'] ?? 'user'}')),
                  ],
          ),
        ),
        if ((p['text'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: Text(p['text'])),
        if (shared != null)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(border: Border.all(color: Theme.of(context).dividerColor), borderRadius: BorderRadius.circular(12)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${shared['authorName']}', style: const TextStyle(fontWeight: FontWeight.bold)),
              Text('${shared['text'] ?? ''}'),
            ]),
          ),
        if (imgs.isNotEmpty) _Images(imgs),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(_likes > 0 ? '${_react != null ? kReactions[_react] : '👍'} $_likes' : '', style: TextStyle(color: Theme.of(context).hintColor)),
            Text(_comments > 0 ? '$_comments comments' : '', style: TextStyle(color: Theme.of(context).hintColor)),
          ]),
        ),
        const Divider(height: 1),
        Row(children: [
          Expanded(
            child: TextButton.icon(
              onPressed: () => _setReaction(_react ?? 'like'),
              onLongPress: _pickReaction,
              icon: Text(_react != null ? kReactions[_react]! : '👍', style: const TextStyle(fontSize: 18)),
              label: Text(_react != null ? _react![0].toUpperCase() + _react!.substring(1) : 'Like'),
            ),
          ),
          Expanded(
            child: TextButton.icon(
              onPressed: () => showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                builder: (_) => CommentsSheet(postId: p['id'], onCount: (d) => setState(() => _comments += d)),
              ),
              icon: const Icon(Icons.mode_comment_outlined, size: 18),
              label: const Text('Comment'),
            ),
          ),
          if (p['privacy'] != 'private') Expanded(child: TextButton.icon(onPressed: _share, icon: const Icon(Icons.share_outlined, size: 18), label: const Text('Share'))),
        ]),
      ]),
    );
  }
}

class _Images extends StatelessWidget {
  final List<String> urls;
  const _Images(this.urls);
  @override
  Widget build(BuildContext context) {
    Widget img(String u, {double? h}) => GestureDetector(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(), backgroundColor: Colors.black, body: Center(child: InteractiveViewer(child: CachedNetworkImage(imageUrl: u)))))),
          child: CachedNetworkImage(imageUrl: u, fit: BoxFit.cover, width: double.infinity, height: h, placeholder: (_, __) => Container(height: h ?? 200, color: Colors.black12)),
        );
    if (urls.length == 1) return img(urls.first, h: 360);
    return GridView.count(
      crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 2, crossAxisSpacing: 2,
      children: urls.take(4).map((u) => img(u)).toList(),
    );
  }
}

class CommentsSheet extends StatefulWidget {
  final String postId;
  final void Function(int delta) onCount;
  const CommentsSheet({super.key, required this.postId, required this.onCount});
  @override
  State<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<CommentsSheet> {
  final _t = TextEditingController();
  List<M>? _all;
  String? _replyTo, _replyName;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await Svc.db.collection('comments').where('postId', isEqualTo: widget.postId).orderBy('createdAt').limit(200).get();
      final list = s.docs.map((d) => <String, dynamic>{'id': d.id, ...d.data()}).where((c) => !Rel.blocked.contains(c['authorId'])).toList();
      await Future.wait(list.map((c) => Svc.user(c['authorId'])));
      if (mounted) setState(() => _all = list);
    } catch (e) {
      if (mounted) {
        snack(context, errText(e), err: true);
        setState(() => _all = []);
      }
    }
  }

  Future<void> _send() async {
    final text = _t.text.trim();
    if (text.isEmpty) return;
    if (!Svc.me.emailVerified) return snack(context, 'Verify your email first.', err: true);
    final ok = await guarded(context, () => Svc.db.collection('comments').add({
          'postId': widget.postId, 'authorId': Svc.uid, 'parentId': _replyTo, 'text': text, 'createdAt': FieldValue.serverTimestamp(),
        }));
    if (ok) {
      _t.clear();
      widget.onCount(1);
      setState(() { _replyTo = null; _replyName = null; });
      _load();
    }
  }

  Widget _tile(M c, {bool reply = false}) {
    return FutureBuilder<M>(
      future: Svc.user(c['authorId']),
      builder: (_, s) {
        final u = s.data;
        return Padding(
          padding: EdgeInsets.only(left: reply ? 44 : 12, right: 12, top: 6, bottom: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Avatar(u, radius: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: Theme.of(context).scaffoldBackgroundColor, borderRadius: BorderRadius.circular(14)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(u?['fullName'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)), Text(c['text'])]),
                ),
                Row(children: [
                  Text(timeAgo(c['createdAt']), style: Theme.of(context).textTheme.bodySmall),
                  TextButton(onPressed: () => setState(() { _replyTo = c['parentId'] ?? c['id']; _replyName = u?['fullName']; }), child: const Text('Reply')),
                  if (c['authorId'] == Svc.uid)
                    TextButton(
                      onPressed: () async {
                        if (await guarded(context, () => Svc.db.collection('comments').doc(c['id']).delete())) {
                          widget.onCount(-1);
                          _load();
                        }
                      },
                      child: const Text('Delete'),
                    )
                  else
                    TextButton(onPressed: () => showReportSheet(context, type: 'comment', targetId: c['id'], targetUserId: c['authorId']), child: const Text('Report')),
                ]),
              ]),
            ),
          ]),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.75,
        child: Column(children: [
          const Padding(padding: EdgeInsets.all(12), child: Text('Comments', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
          Expanded(
            child: all == null
                ? const Center(child: CircularProgressIndicator())
                : all.isEmpty
                    ? const EmptyState('No comments yet. Be the first!', icon: Icons.mode_comment_outlined)
                    : ListView(children: [
                        for (final c in all.where((c) => c['parentId'] == null)) ...[
                          _tile(c),
                          for (final r in all.where((r) => r['parentId'] == c['id'])) _tile(r, reply: true),
                        ]
                      ]),
          ),
          if (_replyName != null)
            ListTile(dense: true, title: Text('Replying to $_replyName'), trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() { _replyTo = null; _replyName = null; }))),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              Expanded(child: TextField(controller: _t, maxLength: 2000, decoration: const InputDecoration(hintText: 'Write a comment…', counterText: ''))),
              IconButton(icon: const Icon(Icons.send), color: Theme.of(context).colorScheme.primary, onPressed: _send),
            ]),
          ),
        ]),
      ),
    );
  }
}
