import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/theme.dart';
import '../services/svc.dart';
import '../widgets/common.dart';
import '../widgets/person_tile.dart';
import '../widgets/post_card.dart';

class ProfileScreen extends StatefulWidget {
  final String uid;
  const ProfileScreen({super.key, required this.uid});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  M? _u;
  String _rel = 'none';
  String _tab = 'posts';
  List<M>? _posts;
  String? _error;

  bool get _own => widget.uid == Svc.uid;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      Svc.forget(widget.uid);
      final s = await Svc.db.collection('users').doc(widget.uid).get();
      if (!s.exists) throw 'This profile is not available.';
      _u = {'id': s.id, ...s.data()!};
      _rel = await Rel.of(widget.uid);
      _posts = _rel == 'blocked' ? [] : await Svc.postsOf(widget.uid, _rel);
      _error = null;
    } catch (e) {
      _error = e is String ? e : errText(e);
    }
    if (mounted) setState(() {});
  }

  Future<void> _changeImage(bool cover) async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (f == null || !mounted) return;
    snack(context, 'Uploading…');
    if (await guarded(context, () => Svc.setProfileImage(f, cover: cover))) {
      if (mounted) snack(context, 'Updated.');
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) return Scaffold(appBar: AppBar(), body: EmptyState(_error!, icon: Icons.person_off));
    final u = _u;
    if (u == null) return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
    final cover = (u['coverUrl'] ?? '') as String;
    final photo = (u['photoUrl'] ?? '') as String;
    return Scaffold(
      appBar: AppBar(title: Text(u['fullName'] ?? '', style: const TextStyle(fontSize: 20, color: null))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  // Cover photo with the circular profile photo overlapping the bottom-left corner.
                  Stack(clipBehavior: Clip.none, children: [
                    Container(
                      height: 190, width: double.infinity,
                      decoration: BoxDecoration(
                        gradient: bondhonGradient,
                        image: cover.isNotEmpty ? DecorationImage(image: CachedNetworkImageProvider(cover), fit: BoxFit.cover) : null,
                      ),
                    ),
                    if (_own) Positioned(right: 10, bottom: 10, child: FilledButton.tonalIcon(onPressed: () => _changeImage(true), icon: const Icon(Icons.camera_alt, size: 16), label: const Text('Cover'))),
                    Positioned(
                      left: 16, bottom: -60,
                      child: Stack(children: [
                        CircleAvatar(radius: 64, backgroundColor: Theme.of(context).cardTheme.color, child: Avatar(u, radius: 60)),
                        if (_own) Positioned(right: 0, bottom: 0, child: CircleAvatar(radius: 18, child: IconButton(padding: EdgeInsets.zero, iconSize: 18, icon: const Icon(Icons.camera_alt), onPressed: () => _changeImage(false)))),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 68),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(u['fullName'] ?? '', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                      Text('@${u['username']} · ${u['friendsCount'] ?? 0} friends · ${u['postsCount'] ?? 0} posts', style: TextStyle(color: Theme.of(context).hintColor)),
                      if ((u['bio'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(u['bio'])),
                      const SizedBox(height: 10),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        if (_own) FilledButton.icon(onPressed: _editProfile, icon: const Icon(Icons.edit, size: 16), label: const Text('Edit Profile')),
                        if (!_own && _rel != 'blocked') ...friendActions(context, widget.uid, _rel, _load),
                        if (!_own && _rel != 'blocked') OutlinedButton(onPressed: () => showReportSheet(context, type: 'user', targetId: widget.uid, targetUserId: widget.uid), child: const Text('Report')),
                        if (!_own && _rel != 'blocked')
                          OutlinedButton(
                            onPressed: () async {
                              if (await confirmDialog(context, 'Block ${u['fullName']}?', 'You will no longer see each other\'s content and any friendship will be removed.', ok: 'Block', danger: true)) {
                                if (mounted && await guarded(context, () => Svc.block(widget.uid))) _load();
                              }
                            },
                            child: const Text('Block'),
                          ),
                        if (!_own && _rel == 'blocked')
                          FilledButton(onPressed: () async { if (await guarded(context, () => Svc.unblock(widget.uid))) _load(); }, child: const Text('Unblock')),
                      ]),
                      const SizedBox(height: 8),
                    ]),
                  ),
                  Row(children: [for (final t in ['posts', 'about', 'friends']) Expanded(child: TextButton(
                    onPressed: () => setState(() => _tab = t),
                    style: TextButton.styleFrom(shape: const RoundedRectangleBorder(), foregroundColor: _tab == t ? null : Theme.of(context).hintColor),
                    child: Container(padding: const EdgeInsets.symmetric(vertical: 6), decoration: BoxDecoration(border: Border(bottom: BorderSide(width: 3, color: _tab == t ? Theme.of(context).colorScheme.primary : Colors.transparent))), child: Center(child: Text(t[0].toUpperCase() + t.substring(1)))),
                  ))]),
                ]),
              ),
              if (_rel == 'blocked') const EmptyState('You blocked this user.', icon: Icons.block) else _body(u),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _body(M u) {
    if (_tab == 'about') {
      Widget row(IconData i, String? t) => (t == null || t.isEmpty) ? const SizedBox.shrink() : ListTile(leading: Icon(i), title: Text(t));
      final any = [u['workplace'], u['education'], u['location'], u['gender']].any((x) => (x ?? '').toString().isNotEmpty);
      return Card(child: Column(children: [
        row(Icons.work_outline, (u['workplace'] ?? '') == '' ? null : 'Works at ${u['workplace']}'),
        row(Icons.school_outlined, (u['education'] ?? '') == '' ? null : 'Studied at ${u['education']}'),
        row(Icons.location_on_outlined, (u['location'] ?? '') == '' ? null : 'Lives in ${u['location']}'),
        row(Icons.person_outline, u['gender']),
        if (!any) const EmptyState('No details added.'),
      ]));
    }
    if (_tab == 'friends') {
      if (!_own) return EmptyState('${u['friendsCount'] ?? 0} friends. Only the owner can see the full list.', icon: Icons.people_outline);
      return FutureBuilder<List<M>>(
        future: Future.wait([for (final id in Rel.friends) Svc.user(id)]),
        builder: (_, s) => !s.hasData ? const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
            : s.data!.isEmpty ? const EmptyState('No friends yet.')
            : Card(child: Column(children: [for (final f in s.data!) PersonTile(user: f, rel: 'friend', onChanged: _load)])),
      );
    }
    final posts = _posts;
    if (posts == null) return const SkeletonCard();
    if (posts.isEmpty) return const EmptyState('No posts to show.', icon: Icons.article_outlined);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Column(children: [for (final p in posts) PostCard(key: ValueKey(p['id']), post: p, onRemoved: () => setState(() => posts.removeWhere((x) => x['id'] == p['id'])))]),
    );
  }

  Future<void> _editProfile() async {
    final u = _u!;
    final priv = await Svc.db.collection('userPrivate').doc(Svc.uid).get();
    final c = {for (final k in ['fullName', 'username', 'bio', 'location', 'education', 'workplace', 'gender']) k: TextEditingController(text: (u[k] ?? '').toString())};
    final dob = TextEditingController(text: (priv.data()?['dob'] ?? '').toString());
    String privacy = u['profilePrivacy'] ?? 'public';
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Edit profile', style: Theme.of(ctx).textTheme.titleLarge),
              for (final e in {'fullName': 'Full name', 'username': 'Username', 'bio': 'Bio', 'location': 'Location', 'education': 'Education', 'workplace': 'Workplace', 'gender': 'Gender (optional)'}.entries)
                Padding(padding: const EdgeInsets.only(top: 10), child: TextField(controller: c[e.key], maxLength: e.key == 'bio' ? 300 : 80, maxLines: e.key == 'bio' ? 3 : 1, decoration: InputDecoration(labelText: e.value, counterText: ''))),
              Padding(padding: const EdgeInsets.only(top: 10), child: TextField(controller: dob, decoration: const InputDecoration(labelText: 'Date of birth (private, YYYY-MM-DD)'), keyboardType: TextInputType.datetime)),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: privacy,
                decoration: const InputDecoration(labelText: 'Profile privacy'),
                items: const [DropdownMenuItem(value: 'public', child: Text('Public (searchable)')), DropdownMenuItem(value: 'friends', child: Text('Friends only (hidden from search)'))],
                onChanged: (v) => setS(() => privacy = v!),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () async {
                  final name = c['fullName']!.text.trim();
                  final uname = c['username']!.text.trim().toLowerCase();
                  if (name.length < 2) return snack(ctx, 'Name is too short.', err: true);
                  if (!RegExp(r'^[a-z0-9_.]{3,30}$').hasMatch(uname)) return snack(ctx, 'Username: 3-30 letters, numbers, . or _', err: true);
                  final ok = await guarded(ctx, () async {
                    await Svc.db.collection('users').doc(Svc.uid).update({
                      'fullName': name, 'nameLower': name.toLowerCase(), 'username': uname, 'usernameLower': uname,
                      'bio': c['bio']!.text.trim(), 'location': c['location']!.text.trim(), 'education': c['education']!.text.trim(),
                      'workplace': c['workplace']!.text.trim(), 'gender': c['gender']!.text.trim(), 'profilePrivacy': privacy,
                    });
                    await Svc.db.collection('userPrivate').doc(Svc.uid).set({'dob': dob.text.trim()}, SetOptions(merge: true));
                  });
                  if (ok && ctx.mounted) {
                    Navigator.pop(ctx);
                    _load();
                  }
                },
                child: const Text('Save'),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
