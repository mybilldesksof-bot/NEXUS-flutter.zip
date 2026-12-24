import 'package:flutter/material.dart';

import '../services/svc.dart';
import '../widgets/common.dart';
import '../widgets/person_tile.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _c = TextEditingController();
  List<M>? _res;
  final _rel = <String, String>{};
  bool _busy = false;
  String _last = '';

  Future<void> _search(String q) async {
    q = q.trim();
    if (q.length < 2) {
      setState(() => _res = null);
      return;
    }
    _last = q;
    setState(() => _busy = true);
    try {
      final r = await Svc.searchUsers(q);
      for (final u in r) {
        _rel[u['id']] = await Rel.of(u['id']);
      }
      if (mounted && _last == q) setState(() => _res = r);
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: TextField(
            controller: _c, autofocus: true, textInputAction: TextInputAction.search,
            decoration: const InputDecoration(hintText: 'Search people or @username', border: InputBorder.none),
            onChanged: (v) => Future.delayed(const Duration(milliseconds: 400), () { if (_c.text == v) _search(v); }),
            onSubmitted: _search,
          ),
        ),
        body: _busy && _res == null
            ? const Center(child: CircularProgressIndicator())
            : _res == null
                ? const EmptyState('Type at least 2 letters to find people.', icon: Icons.search)
                : _res!.isEmpty
                    ? EmptyState('No people found for “${_c.text}”.', icon: Icons.person_search)
                    : ListView(children: [for (final u in _res!) PersonTile(user: u, rel: _rel[u['id']] ?? 'none', onChanged: () => _search(_c.text))]),
      );
}
