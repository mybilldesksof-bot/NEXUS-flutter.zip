import 'package:flutter/material.dart';

import 'coin_store.dart';
import 'core/theme.dart';
import 'widgets/common.dart' show confirmDialog, snack;

const kAiGreeting =
    'Hello! Ami tomar AI Assistant. Ami tomake Bondhon App use korte help korte pari. Tumi ki jante chao? - Reels, Chat, Serial Adda, Profile?';

const kQuickChips = ['Reels koi pabo?', 'Friend kivabe banabo?', 'Profile kivabe bodlabo?', 'Serial Adda ki?'];

const _kDemoAssets = {
  GenKind.image: 'assets/demo/demo_image.png',
  GenKind.cartoon: 'assets/demo/demo_cartoon.png',
  GenKind.video: 'assets/demo/demo_video.png',
};

const _kExamples = {
  GenKind.image: 'Amar Photo ta Sari pore dao',
  GenKind.cartoon: 'Amar ekta Cartoon baniye dao',
  GenKind.video: 'Ekta Funny Video baniye dao',
};

// ---------------------------------------------------------------------------
// Offline FAQ. Answers describe what THIS version of the app really has.
// When you add Reels / Chat / Serial Adda, edit the matching answers below.
// ---------------------------------------------------------------------------
class _Faq {
  final List<String> keys;
  final String answer;
  const _Faq(this.keys, this.answer);
}

const _faqs = <_Faq>[
  _Faq(['reel'],
      'Reels ei app version-e ekhono nei. Ekhon Home feed-e bondhuder text ar photo post dekhte paro, ar nijeo photo post korte paro.'),
  _Faq(['serial', 'adda'],
      'Serial Adda ei app version-e ekhono nei. Ekhon Home feed-e post, comment ar reply diye bondhuder sathe adda dite paro.'),
  _Faq(['chat', 'message', 'inbox'],
      'Chat / Message screen ei version-e ekhono nei. Ekhon bondhur post-e comment kore kotha bolte paro.'),
  _Faq(['friend', 'bondhu'],
      'Friend banate: 1) Upore Search icon-e tap koro. 2) Bondhur naam ba @username likho. 3) "Add Friend" tap koro. Se Confirm korle tomra bondhu. "Friends" tab-e Friend requests ar People you may know-o dekhte pabe.'),
  _Faq(['profile', 'bio', 'cover'],
      'Profile bodlate: Menu tab-e tomar naam-er upor tap koro, tarpor "Edit Profile". Okhane naam, username, bio, location, education, workplace bodlate paro. Profile photo ba Cover photo bodlate camera icon-e tap koro.'),
  _Faq(['post', 'likhbo', 'upload'],
      'Post korte nicher "Post" (+) button tap koro. Kichu likho ba 10 ta porjonto photo dao, audience (Public / Friends / Only me) thik koro, tarpor "Post" tap koro.'),
  _Faq(['notification', 'alert'],
      'Notification dekhte nicher "Alerts" tab-e jao. Friend request, like, comment sob ekhane ashe. "Mark all as read" diye sob porha kore nite paro.'),
  _Faq(['block', 'report', 'hide', 'harass'],
      'Kono post-er ... menu theke "Report post", "Hide post" ba "Block" korte paro. Profile theke-o Report ba Block kora jay. Block kora kauke Menu > Blocked users theke Unblock korte paro.'),
  _Faq(['privacy', 'public', 'private'],
      'Post-er audience: Public (sobai), Friends (shudhu bondhu), Only me (shudhu tumi). Profile "Friends only" korle search-e tomake paoa jabe na. Edit Profile-e Profile privacy dekho.'),
  _Faq(['password', 'email', 'delete', 'deactivate', 'account'],
      'Password ba email bodlate, account deactivate ba permanently delete korte: Menu > Account settings.'),
  _Faq(['dark', 'light', 'theme'], 'Menu > Theme theke Light, Dark ba System select koro.'),
  _Faq(['coin', 'cartoon', 'image', 'video', 'ai '],
      'AI Image / Cartoon / Video-r jonno Coin lage. Image 1 Coin, Cartoon 2 Coin, Video 5 Coin. Protidin 1 ta Image free. Coin lagle "Coin Kino" tap koro. Ekhon sob Demo mode-e, real AI pore chalu hobe.'),
];

const _kFallback =
    'Ami eta bujhte pari ni. Niche theke ekta suggestion tap koro, ba Friend, Profile, Post, Notification, Block, Coin niye jiggesh koro.';

String faqAnswer(String q) {
  final t = q.toLowerCase();
  for (final f in _faqs) {
    for (final k in f.keys) {
      if (t.contains(k)) return f.answer;
    }
  }
  return _kFallback;
}

/// Works out whether typed text asks for an Image / Cartoon / Video,
/// e.g. "Amar ekta Cartoon baniye dao". Returns null for ordinary questions.
GenKind? detectGenKind(String text) {
  final t = text.toLowerCase();
  const verbs = ['baniye', 'banao', 'banate', 'dao', 'den', 'generate', 'create', 'make', 'pore'];
  if (!verbs.any((v) => t.contains(v))) return null;
  if (t.contains('cartoon')) return GenKind.cartoon;
  if (t.contains('video')) return GenKind.video;
  const img = ['image', 'photo', 'sari', 'chobi', 'picture', 'pic'];
  if (img.any((v) => t.contains(v))) return GenKind.image;
  return null;
}

class _Msg {
  final bool ai;
  final String text;
  final GenKind? media;
  final String? caption;
  final bool coinPrompt;
  const _Msg.ai(this.text, {this.media, this.caption, this.coinPrompt = false}) : ai = true;
  const _Msg.user(this.text)
      : ai = false,
        media = null,
        caption = null,
        coinPrompt = false;
}

class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({super.key});
  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _msgs = <_Msg>[const _Msg.ai(kAiGreeting)];
  GenKind? _mode;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    CoinWallet.instance.load();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  void _openStore() => Navigator.push(context, MaterialPageRoute(builder: (_) => const CoinStoreScreen()));

  Future<void> _send(String raw, {bool faq = false}) async {
    final text = raw.trim();
    if (text.isEmpty || _busy) return;
    _input.clear();
    setState(() => _msgs.add(_Msg.user(text)));
    _scrollDown();
    final kind = faq ? null : (_mode ?? detectGenKind(text));
    if (kind == null) {
      setState(() => _msgs.add(_Msg.ai(faqAnswer(text))));
      _scrollDown();
      return;
    }
    await _generate(kind, text);
  }

  void _addCoinPrompt(GenKind kind) {
    final w = CoinWallet.instance;
    setState(() => _msgs.add(_Msg.ai(
          'Tomar Free limit sesh. 19 Takay 10 Coin kino, tahole ${kind.label} banate parbe\n(Tomar Coin: ${w.coins}. ${kind.label}-er jonno ${kind.cost} Coin lage.)',
          coinPrompt: true,
        )));
    _scrollDown();
  }

  Future<void> _generate(GenKind kind, String prompt) async {
    final w = CoinWallet.instance;
    if (!w.loaded) await w.load();
    if (!mounted) return;
    if (!w.loaded) {
      setState(() => _msgs.add(_Msg.ai('Coin server-e connect korte parlam na. Internet check kore abar chesta koro.')));
      _scrollDown();
      return;
    }
    if (!w.canAfford(kind)) return _addCoinPrompt(kind);

    final useFree = kind == GenKind.image && w.freeImageAvailable;
    final yes = await confirmDialog(
      context,
      '${kind.label} banabo?',
      useFree ? 'Ajker Free Image use hobe. Kono Coin kata hobe na.' : '${kind.label} banate ${kind.cost} Coin lagbe. Tomar Coin: ${w.coins}. Confirm koro?',
      ok: 'Confirm',
    );
    if (!mounted) return;
    if (!yes) {
      setState(() => _msgs.add(const _Msg.ai('Thik ache, cancel kora holo. Coin kata hoyni.')));
      _scrollDown();
      return;
    }

    setState(() => _busy = true);
    _scrollDown();
    // The server charges the coins (or the daily free image), runs the generator and refunds on failure.
    final res = await w.generate(kind, prompt);
    if (!mounted) return;
    setState(() => _busy = false);
    if (res.insufficient) return _addCoinPrompt(kind);
    if (!res.ok) {
      setState(() => _msgs.add(_Msg.ai('${res.error ?? 'Kichu ekta bhul hoyeche.'} Abar chesta korte paro, Coin double kata hobe na.')));
      _scrollDown();
      return;
    }
    final paid = res.usedFree ? 'Ajker Free Image use holo.' : '${res.cost} Coin kata holo. Baki Coin: ${w.coins}';
    setState(() => _msgs.add(_Msg.ai('Tomar request: "$prompt"\n$paid', media: kind, caption: 'Demo ${kind.label} - Real AI pore chalu hobe')));
    _scrollDown();
  }

  Widget _wallet() => ListenableBuilder(
        listenable: CoinWallet.instance,
        builder: (_, __) {
          final w = CoinWallet.instance;
          final failed = w.error != null && !w.loaded;
          String info;
          if (w.loading && !w.loaded) {
            info = 'Coin load hochhe...';
          } else if (failed) {
            info = 'Coin load hoyni';
          } else {
            info = w.freeImageAvailable ? 'Ajker Free Image: 1 ta baki' : 'Ajker Free Image sesh';
          }
          return Container(
            color: Theme.of(context).cardTheme.color ?? Colors.white,
            padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
            child: Row(children: [
              const Icon(Icons.monetization_on, color: Colors.amber),
              const SizedBox(width: 6),
              Text(w.loaded ? 'Tomar Coin: ${w.coins}' : 'Tomar Coin: --', style: const TextStyle(fontWeight: FontWeight.bold)),
              Expanded(child: Text(info, textAlign: TextAlign.right, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall)),
              if (failed) TextButton(onPressed: w.load, child: const Text('Retry')) else TextButton(onPressed: _openStore, child: const Text('Coin Kino')),
            ]),
          );
        },
      );

  Widget _media(_Msg m) {
    final kind = m.media!;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(alignment: Alignment.center, children: [
            Image.asset(
              _kDemoAssets[kind]!,
              width: 240,
              height: 240,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(width: 240, height: 240, color: Colors.black12, child: const Icon(Icons.image_not_supported)),
            ),
            if (kind == GenKind.video)
              GestureDetector(
                onTap: () => snack(context, 'Demo Video - Real AI pore chalu hobe'),
                child: const Icon(Icons.play_circle_fill, size: 64, color: Colors.white),
              ),
          ]),
        ),
        const SizedBox(height: 4),
        Text(m.caption ?? '', style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: Theme.of(context).hintColor)),
      ]),
    );
  }

  Widget _bubble(_Msg m) {
    final bubble = Container(
      constraints: const BoxConstraints(maxWidth: 320),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: m.ai ? (Theme.of(context).cardTheme.color ?? Colors.white) : bondhonPink,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(m.text, style: TextStyle(color: m.ai ? null : Colors.white)),
        if (m.media != null) _media(m),
        if (m.coinPrompt)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: FilledButton.icon(onPressed: _openStore, icon: const Icon(Icons.monetization_on, size: 18), label: const Text('Coin Kino')),
          ),
      ]),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: m.ai ? MainAxisAlignment.start : MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (m.ai)
            const Padding(
              padding: EdgeInsets.only(right: 6),
              child: CircleAvatar(radius: 14, backgroundColor: bondhonPurple, child: Icon(Icons.auto_awesome, size: 16, color: Colors.white)),
            ),
          Flexible(child: bubble),
        ],
      ),
    );
  }

  Widget _typing() => const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          SizedBox(width: 8),
          SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          SizedBox(width: 10),
          Text('Baniye dichhi...'),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final mode = _mode;
    return Scaffold(
      appBar: AppBar(title: const Text('AI Assistant', style: TextStyle(fontSize: 20, color: null))),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(children: [
              _wallet(),
              Expanded(
                child: ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.all(12),
                  itemCount: _msgs.length + (_busy ? 1 : 0),
                  itemBuilder: (_, i) => i < _msgs.length ? _bubble(_msgs[i]) : _typing(),
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  children: [
                    for (final c in kQuickChips)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(label: Text(c), onPressed: _busy ? null : () => _send(c, faq: true)),
                      ),
                  ],
                ),
              ),
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  children: [
                    for (final k in GenKind.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          avatar: Icon(k == GenKind.image ? Icons.image : (k == GenKind.cartoon ? Icons.emoji_emotions : Icons.videocam), size: 18),
                          label: Text('${k.label} (${k.cost} Coin)'),
                          selected: mode == k,
                          onSelected: _busy ? null : (s) => setState(() => _mode = s ? k : null),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 6, 8),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _send,
                      decoration: InputDecoration(hintText: mode == null ? 'Kichu jiggesh koro...' : 'Jemon: ${_kExamples[mode]}'),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.send),
                    color: bondhonPink,
                    onPressed: _busy ? null : () => _send(_input.text),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
