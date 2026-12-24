import 'dart:math';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

import 'core/theme.dart';
import 'services/svc.dart';
import 'widgets/bondhon_logo.dart';
import 'widgets/common.dart' show errText;

enum GenKind { image, cartoon, video }

extension GenKindX on GenKind {
  /// Coins needed for one generation.
  int get cost {
    switch (this) {
      case GenKind.image:
        return 1;
      case GenKind.cartoon:
        return 2;
      case GenKind.video:
        return 5;
    }
  }

  String get label {
    switch (this) {
      case GenKind.image:
        return 'Image';
      case GenKind.cartoon:
        return 'Cartoon';
      case GenKind.video:
        return 'Video';
    }
  }
}

class GenOutcome {
  final bool ok;
  final bool insufficient;
  final bool usedFree;
  final int cost;
  final String? error;
  const GenOutcome({this.ok = false, this.insufficient = false, this.usedFree = false, this.cost = 0, this.error});
}

/// Coin balance and daily free-image status for the signed-in user.
///
/// The SERVER is the only authority: the balance, the one-time 5 starter coins, the daily free
/// image (counted by server day, India time), deduction and refunds all live in Cloud Functions
/// (`getCoinWallet`, `generateAiMedia`) and Firestore collections that clients cannot write.
/// This class only caches what the server last said, so the UI can show it.
class CoinWallet extends ChangeNotifier {
  CoinWallet._();
  static final CoinWallet instance = CoinWallet._();

  String _uid = '';
  int _coins = 0;
  bool _freeImage = false;
  bool _loaded = false;
  bool _loading = false;
  String? _error;

  int get coins => _coins;
  bool get loaded => _loaded;
  bool get loading => _loading;
  String? get error => _error;
  bool get freeImageAvailable => _freeImage;

  /// Fetches the wallet from the server (creates it with the starter coins on first use).
  Future<void> load() async {
    if (_loading) return;
    final uid = Svc.uid;
    if (uid != _uid) {
      _uid = uid;
      _coins = 0;
      _freeImage = false;
      _loaded = false;
    }
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final r = Map<String, dynamic>.from(await Svc.call('getCoinWallet') as Map);
      _coins = (r['coins'] as num).toInt();
      _freeImage = r['freeImageAvailable'] == true;
      _loaded = true;
    } catch (e) {
      _error = errText(e);
    }
    _loading = false;
    notifyListeners();
  }

  /// Only a hint for the UI. The server re-checks everything.
  bool canAfford(GenKind k) => (k == GenKind.image && _freeImage) || _coins >= k.cost;

  static String _requestId() {
    final r = Random.secure();
    const c = 'abcdefghijklmnopqrstuvwxyz0123456789';
    return List.generate(24, (_) => c[r.nextInt(c.length)]).join();
  }

  /// Asks the server to generate. The server deducts coins (or uses the free image) and refunds
  /// automatically if generation fails. The same requestId is reused on a network retry, so a
  /// retry can never charge twice.
  Future<GenOutcome> generate(GenKind kind, String prompt) async {
    final id = _requestId();
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final r = Map<String, dynamic>.from(await Svc.call('generateAiMedia', {'kind': kind.name, 'prompt': prompt, 'requestId': id}) as Map);
        _coins = (r['coins'] as num).toInt();
        final usedFree = r['usedFree'] == true;
        if (kind == GenKind.image && usedFree) _freeImage = false;
        notifyListeners();
        if (r['status'] != 'completed') return const GenOutcome(error: 'Generation hoyni. Abar chesta koro.');
        return GenOutcome(ok: true, usedFree: usedFree, cost: (r['cost'] as num?)?.toInt() ?? 0);
      } on FirebaseFunctionsException catch (e) {
        if (attempt == 0 && (e.code == 'unavailable' || e.code == 'deadline-exceeded')) continue;
        if ((e.message ?? '').contains('INSUFFICIENT_COINS')) {
          await load();
          return const GenOutcome(insufficient: true);
        }
        if ((e.message ?? '').contains('EMAIL_NOT_VERIFIED')) return const GenOutcome(error: 'Aage email verify koro.');
        return GenOutcome(error: errText(e));
      } catch (e) {
        return GenOutcome(error: errText(e));
      }
    }
    return const GenOutcome(error: 'Network problem. Abar chesta koro.');
  }
}

class _Pack {
  final int coins;
  final int rupees;
  final String? tag;
  const _Pack(this.coins, this.rupees, [this.tag]);
}

const _packs = [
  _Pack(10, 19),
  _Pack(30, 49, 'Popular'),
  _Pack(100, 129, 'Best Value'),
];

class CoinStoreScreen extends StatelessWidget {
  const CoinStoreScreen({super.key});

  void _buy(BuildContext context, _Pack p) {
    // Real UPI payment is NOT connected yet. Nothing is charged and no coins are added.
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('UPI Payment Coming Soon'),
        content: Text('${p.coins} Coin (${p.rupees} Rs) kena ekhono chalu hoyni. Payment shighroi ashbe.'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Thik ache'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Coin Store', style: TextStyle(fontSize: 20, color: null))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            ListenableBuilder(
              listenable: CoinWallet.instance,
              builder: (_, __) => Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(gradient: bondhonGradient, borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  const Icon(Icons.monetization_on, color: Colors.amber, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Tomar Coin: ${CoinWallet.instance.loaded ? CoinWallet.instance.coins.toString() : '--'}', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                      Text(CoinWallet.instance.freeImageAvailable ? 'Ajker Free Image: 1 ta baki' : 'Ajker Free Image sesh', style: const TextStyle(color: Colors.white70)),
                    ]),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            Text('Coin Pack', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            for (final p in _packs)
              Card(
                child: ListTile(
                  leading: const CircleAvatar(backgroundColor: Color(0x1FE91E63), child: Icon(Icons.monetization_on, color: Colors.amber)),
                  title: Row(children: [
                    Text('${p.coins} Coin - ${p.rupees} Rs', style: const TextStyle(fontWeight: FontWeight.bold)),
                    if (p.tag != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(color: bondhonPurple, borderRadius: BorderRadius.circular(99)),
                        child: Text(p.tag!, style: const TextStyle(color: Colors.white, fontSize: 11)),
                      ),
                    ],
                  ]),
                  trailing: SizedBox(width: 92, child: GradientButton(onPressed: () => _buy(context, p), child: const Text('Kino'))),
                ),
              ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Koto Coin lage?', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  for (final k in GenKind.values) Text('${k.label}: ${k.cost} Coin'),
                  const SizedBox(height: 6),
                  const Text('Protidin 1 ta Image free. Cartoon ar Video-r jonno sobsomoy Coin lage.'),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
