import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../ai_assistant.dart';
import '../core/theme.dart';
import '../services/svc.dart';
import '../widgets/common.dart';
import 'compose_screen.dart';
import 'feed_screen.dart';
import 'friends_screen.dart';
import 'menu_screen.dart';
import 'notifications_screen.dart';
import 'search_screen.dart';

/// Mobile: bottom navigation (Home, Friends, Create Post, Notifications, Menu).
/// Desktop / tablet (>= 900 px): top app bar + side navigation rail.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _i = 0; // 0 home, 1 friends, 2 notifications, 3 menu
  bool _ready = false;
  int _feedRev = 0; // bump to reload the feed after posting
  User get _u => Svc.me;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    try {
      await _u.reload();
      await Svc.db.collection('users').doc(Svc.uid).update({'lastActiveAt': FieldValue.serverTimestamp()});
    } catch (_) {}
    try {
      await Rel.load();
    } catch (_) {}
    Svc.registerPush();
    if (mounted) setState(() => _ready = true);
  }

  void _compose() => Navigator.push(context, MaterialPageRoute(fullscreenDialog: true, builder: (_) => const ComposeScreen())).then((posted) {
        if (posted == true) setState(() { _i = 0; _feedRev++; });
      });

  /// Floating AI Assistant button, shown on the Home tab only.
  Widget? _aiFab() => _i != 0
      ? null
      : FloatingActionButton(
          heroTag: 'ai_fab',
          tooltip: 'AI Assistant',
          backgroundColor: bondhonPurple,
          foregroundColor: Colors.white,
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AiAssistantScreen())),
          child: const Icon(Icons.auto_awesome),
        );

  Widget _page() {
    switch (_i) {
      case 0:
        return FeedScreen(key: ValueKey('feed$_feedRev'));
      case 1:
        return const FriendsScreen();
      case 2:
        return const NotificationsScreen();
      default:
        return const MenuScreen();
    }
  }

  Widget _banner() {
    if (_u.emailVerified) return const SizedBox.shrink();
    return MaterialBanner(
      backgroundColor: const Color(0xFFFFF4D6),
      content: const Text('Verify your email to post, comment and add friends.', style: TextStyle(color: Color(0xFF5B4300))),
      actions: [
        TextButton(onPressed: () => guarded(context, () async { await _u.sendEmailVerification(); if (mounted) snack(context, 'Verification email sent.'); }), child: const Text('Resend')),
        TextButton(onPressed: () async { await _u.getIdToken(true); await _u.reload(); if (mounted) setState(() {}); }, child: const Text("I've verified")),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final wide = MediaQuery.of(context).size.width >= 900;
    final body = Column(children: [
      _banner(),
      Expanded(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 680), child: _page()))),
    ]);
    final badge = StreamBuilder<int>(
      stream: Svc.unreadCount(),
      builder: (_, s) {
        final n = s.data ?? 0;
        return Badge(isLabelVisible: n > 0, label: Text(n > 99 ? '99+' : '$n'), child: const Icon(Icons.notifications_outlined));
      },
    );

    final appBar = AppBar(
      title: const Text('Bondhon'),
      actions: [
        IconButton(icon: const Icon(Icons.search), tooltip: 'Search', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchScreen()))),
        if (wide) IconButton(icon: const Icon(Icons.add_circle_outline), tooltip: 'Create post', onPressed: _compose),
      ],
    );

    if (wide) {
      return Scaffold(
        appBar: appBar,
        floatingActionButton: _aiFab(),
        body: Row(children: [
          NavigationRail(
            extended: true,
            selectedIndex: _i,
            onDestinationSelected: (v) => setState(() => _i = v),
            destinations: [
              const NavigationRailDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: Text('Home')),
              const NavigationRailDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: Text('Friends')),
              NavigationRailDestination(icon: badge, label: const Text('Notifications')),
              const NavigationRailDestination(icon: Icon(Icons.menu), label: Text('Menu')),
            ],
          ),
          Expanded(child: body),
        ]),
      );
    }

    // Mobile: 5 destinations, the middle one opens the composer instead of a tab.
    final navIndex = _i >= 2 ? _i + 1 : _i;
    return Scaffold(
      appBar: appBar,
      floatingActionButton: _aiFab(),
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navIndex,
        onDestinationSelected: (v) {
          if (v == 2) return _compose();
          setState(() => _i = v > 2 ? v - 1 : v);
        },
        destinations: [
          const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          const NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'Friends'),
          NavigationDestination(
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: const BoxDecoration(gradient: bondhonGradient, shape: BoxShape.circle),
              child: const Icon(Icons.add, color: Colors.white),
            ),
            label: 'Post',
          ),
          NavigationDestination(icon: badge, label: 'Alerts'),
          const NavigationDestination(icon: Icon(Icons.menu), label: 'Menu'),
        ],
      ),
    );
  }
}
