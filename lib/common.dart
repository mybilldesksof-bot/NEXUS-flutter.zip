import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

String timeAgo(dynamic ts) {
  if (ts is! Timestamp) return 'just now';
  final t = ts.toDate();
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'just now';
  if (d.inHours < 1) return '${d.inMinutes}m';
  if (d.inDays < 1) return '${d.inHours}h';
  if (d.inDays < 7) return '${d.inDays}d';
  return '${t.day}/${t.month}/${t.year}';
}

String initials(String? name) {
  final parts = (name ?? '?').trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  return parts.take(2).map((p) => p[0].toUpperCase()).join();
}

String errText(Object e) {
  if (e is FirebaseFunctionsException) return e.message ?? e.code;
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Wrong email or password.';
      case 'email-already-in-use':
        return 'This email is already registered.';
      case 'weak-password':
        return 'Password must be at least 8 characters.';
      case 'requires-recent-login':
        return 'Please log in again and retry.';
      case 'too-many-requests':
        return 'Too many attempts. Try again later.';
    }
    return e.message ?? e.code;
  }
  if (e is FirebaseException) {
    if (e.code == 'permission-denied') return 'Not allowed.';
    if (e.code == 'failed-precondition') return 'Missing Firestore index. Deploy firestore.indexes.json and wait a few minutes.';
    return e.message ?? e.code;
  }
  return e.toString();
}

void snack(BuildContext c, String m, {bool err = false}) {
  if (!c.mounted) return;
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m), backgroundColor: err ? Colors.red.shade700 : null));
}

/// Runs [fn], shows an error snackbar on failure. Returns true if it succeeded.
Future<bool> guarded(BuildContext c, Future<void> Function() fn) async {
  try {
    await fn();
    return true;
  } catch (e) {
    snack(c, errText(e), err: true);
    return false;
  }
}

Future<bool> confirmDialog(BuildContext c, String title, String body, {String ok = 'Confirm', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (_) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: Colors.red.shade700) : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return r ?? false;
}

class Avatar extends StatelessWidget {
  final Map<String, dynamic>? user;
  final double radius;
  const Avatar(this.user, {super.key, this.radius = 20});
  @override
  Widget build(BuildContext context) {
    final url = (user?['photoUrl'] as String?) ?? '';
    return CircleAvatar(
      radius: radius,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      backgroundImage: url.isNotEmpty ? CachedNetworkImageProvider(url) : null,
      child: url.isEmpty
          ? Text(initials(user?['fullName'] as String?), style: TextStyle(fontSize: radius * 0.7, fontWeight: FontWeight.bold))
          : null,
    );
  }
}

class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key});
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.surfaceContainerHighest;
    Widget bar(double w, double h) => Container(width: w, height: h, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(6)));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [CircleAvatar(radius: 20, backgroundColor: c), const SizedBox(width: 10), Column(crossAxisAlignment: CrossAxisAlignment.start, children: [bar(120, 12), const SizedBox(height: 6), bar(70, 10)])]),
          const SizedBox(height: 12),
          bar(double.infinity, 140),
        ]),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final String text;
  final IconData icon;
  const EmptyState(this.text, {super.key, this.icon = Icons.inbox_outlined});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: Column(children: [Icon(icon, size: 44, color: Theme.of(context).hintColor), const SizedBox(height: 8), Text(text, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).hintColor))]),
      );
}
