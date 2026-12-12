import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api.dart';
import '../location.dart';
import '../models.dart';
import '../theme.dart';
import 'package:share_plus/share_plus.dart';
import '../widgets/card_deck.dart';
import '../widgets/story_feed.dart';
import '../widgets/cards.dart';
import 'opened_card.dart';
import 'ring_viewer.dart';

/// Home = today's edition for your district: a greeting that says how much is new and how long it takes,
/// topic rings to catch up fast, section chips, and the deck with a progress bar to "caught up".
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.api});
  final Api api;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  String district = 'Chennai';
  bool tamil = true;
  String section = 'all';
  int read = 0;
  DateTime loadedAt = DateTime.now();
  Map<String, DeckCard> byId = {};
  Set<String> saved = {};
  // Instant and offline: the edition kept on the phone shows first; the network copy follows.
  bool offline = false;
  DateTime? editionAt;
  (List<Ring>, List<DeckCard>)? pending; // a newer edition that arrived while you were reading
  int pendingNew = 0;
  late Future<(List<Ring>, List<DeckCard>)> load = _load();
  final seen = <String>{};

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) { if (mounted) setState(() => saved = (p.getStringList('saved') ?? []).toSet()); });
    WidgetsBinding.instance.addObserver(this);
    _locate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Coming back to the app after a while: fetch the latest edition.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed && DateTime.now().difference(loadedAt).inMinutes >= 10) _reload();
  }

  void _reload() => setState(() {
        read = 0;
        cur = -1;
        controls = false;
        load = _load();
      });

  Future<(List<Ring>, List<DeckCard>)> _load() async {
    loadedAt = DateTime.now();
    pending = null;
    pendingNew = 0;
    final lang = tamil ? 'ta' : 'en';
    final kept = await widget.api.cachedEdition(district, lang);
    if (kept != null) {
      // Show what's on the phone straight away, then refresh quietly.
      editionAt = kept.$3;
      unawaited(_refresh(district, lang, kept.$2));
      return _use((kept.$1, kept.$2));
    }
    final fresh = await _fetch(district, lang);
    offline = false;
    editionAt = DateTime.now();
    return _use(fresh);
  }

  Future<(List<Ring>, List<DeckCard>)> _fetch(String d, String lang) async {
    final r = await Future.wait([widget.api.rings(d, lang), widget.api.deck(d, lang)]);
    return (r[0] as List<Ring>, r[1] as List<DeckCard>);
  }

  (List<Ring>, List<DeckCard>) _use((List<Ring>, List<DeckCard>) e) {
    byId = {for (final c in e.$2) c.id: c};
    _prefetch(e.$2, 0);
    return e;
  }

  Future<void> _refresh(String d, String lang, List<DeckCard> shown) async {
    try {
      final fresh = await _fetch(d, lang);
      if (!mounted || d != district || lang != (tamil ? 'ta' : 'en')) return;
      final ids = shown.map((c) => c.id).toSet();
      final newCount = fresh.$2.where((c) => !ids.contains(c.id)).length;
      setState(() {
        offline = false;
        editionAt = DateTime.now();
        if (newCount == 0) return;
        if (read == 0) {
          // Not reading yet: swap in the fresh edition without a jump.
          loadedAt = DateTime.now();
          load = Future.value(_use(fresh));
        } else {
          pending = fresh;
          pendingNew = newCount;
        }
      });
    } catch (_) {
      if (mounted) setState(() => offline = true);
    }
  }

  void _showPending() {
    final p = pending;
    if (p == null) return;
    setState(() {
      read = 0;
      loadedAt = DateTime.now();
      pending = null;
      pendingNew = 0;
      load = Future.value(_use(p));
    });
  }

  // Load the next few stories' photos and texts so they open instantly, even offline later.
  void _prefetch(List<DeckCard> cards, int from) {
    for (final c in cards.skip(from).take(4)) {
      if (c.imageUrl != null && mounted) precacheImage(photoProvider(c.imageUrl!), context).catchError((_) {});
    }
    for (final c in cards.skip(from).take(3)) {
      unawaited(widget.api.prefetchCard(c.id));
    }
  }

  Future<void> _locate() async {
    final d = await savedOrNearestDistrict().timeout(const Duration(seconds: 20), onTimeout: () => null);
    if (!mounted) return;
    if (d == null) return _pickDistrict();
    if (d != district) {
      district = d;
      _reload();
    }
  }

  Future<void> _pickDistrict() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Brand.paper,
      builder: (_) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(padding: const EdgeInsets.all(18), child: Text(t('Your district', 'உங்கள் மாவட்டம்'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
          for (final d in districts.keys)
            ListTile(
              title: Text(d),
              trailing: d == district ? const Icon(Icons.check) : null,
              onTap: () => Navigator.pop(context, d),
            ),
        ]),
      ),
    );
    if (picked == null) return;
    await saveDistrict(picked);
    if (picked == district) return;
    district = picked;
    section = 'all';
    _reload();
  }
  void _open(DeckCard c) => _openId(c.id);

  // Long-press a card: save it for later (or take it out of Saved).
  Future<void> _save(DeckCard c) async {
    final was = saved.contains(c.id);
    setState(() => was ? saved.remove(c.id) : saved.add(c.id));
    (await SharedPreferences.getInstance()).setStringList('saved', saved.toList());
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        content: Text(was ? t('Removed from Saved', 'சேமித்தவையிலிருந்து நீக்கப்பட்டது') : t('Saved for later', 'பின்னர் படிக்க சேமிக்கப்பட்டது')),
      ));
  }
  void _openId(String id) => Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true, builder: (_) => OpenedCard(api: widget.api, cardId: id, district: district, tamil: tamil, deckCard: byId[id])));

  String t(String en, String ta) => tamil ? ta : en;
  String _hm(DateTime? d) => d == null ? '' : '${d.hour}:${d.minute.toString().padLeft(2, '0')}';

  // Sections: your district, the state, the country, the world, and the big interest topics.
  List<(String, String)> _sections(List<DeckCard> cards) {
    final all = <(String, String)>[
      ('all', t('All', 'அனைத்தும்')),
      ('local', district),
      ('tn', t('Tamil Nadu', 'தமிழ்நாடு')),
      ('india', t('India', 'இந்தியா')),
      ('world', t('World', 'உலகம்')),
      ('sports', t('Sports', 'விளையாட்டு')),
      ('cinema', t('Cinema', 'சினிமா')),
      ('business', t('Business', 'வணிகம்')),
      ('saved', t('Saved', 'சேமித்தவை')),
    ];
    return all.where((s) => s.$1 == 'all' || _filter(cards, s.$1).length >= (s.$1 == 'saved' ? 1 : 2)).toList();
  }

  List<DeckCard> _filter(List<DeckCard> cards, String s) => switch (s) {
        'all' => cards,
        'saved' => cards.where((c) => saved.contains(c.id)).toList(),
        'local' || 'tn' || 'india' || 'world' => cards.where((c) => c.scope == s).toList(),
        _ => cards.where((c) => c.topic == s).toList(),
      };

  // The current story (-1 on the edition cover) and whether the controls are showing.
  int cur = -1;
  bool controls = false;
  final feedKey = GlobalKey<StoryFeedState>();

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: Brand.paper,
      body: FutureBuilder(
        future: load,
        builder: (context, snap) {
          if (snap.hasError) return SafeArea(child: _error());
          final loading = !snap.hasData;
          final (rings, all) = snap.data ?? (const <Ring>[], const <DeckCard>[]);
          final cards = _filter(all, section);
          assignLayouts(cards);
          final story = cur >= 0 && cur < cards.length ? cards[cur] : null;
          final progress = cards.isEmpty ? 0.0 : ((cur + 1) / cards.length).clamp(0.0, 1.0);
          return Stack(children: [
            // The story fills the screen. Everything else waits behind a tap.
            Positioned.fill(
              child: loading
                  ? SafeArea(child: Padding(padding: const EdgeInsets.all(18), child: const DeckSkeleton()))
                  : StoryFeed(
                      key: feedKey,
                      cards: cards,
                      cover: _cover(rings, all, cards, top),
                      district: district,
                      tamil: tamil,
                      topInset: top,
                      onOpen: _open,
                      onTap: () => setState(() => controls = !controls),
                      onIndex: (i) {
                        setState(() {
                          cur = i;
                          read = i < 0 ? 0 : i;
                          controls = false;
                        });
                        if (i >= 0) _prefetch(cards, i + 1);
                      },
                      onRefresh: _reload,
                      onSave: _save,
                    ),
            ),
            // A hairline that fills as you read.
            if (!loading && cur >= 0)
              Positioned(
                top: top, left: 0, right: 0,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: progress),
                  duration: const Duration(milliseconds: 300),
                  builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 2.5, backgroundColor: Colors.transparent, color: Brand.local),
                ),
              ),
            // Tap once: the controls slide in. Tap again: gone.
            Positioned(
              top: 0, left: 0, right: 0,
              child: IgnorePointer(
                ignoring: !controls,
                child: AnimatedSlide(
                  offset: controls ? Offset.zero : const Offset(0, -1),
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  child: Container(
                    padding: EdgeInsets.only(top: top, bottom: 8),
                    decoration: const BoxDecoration(color: Brand.paper, boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 18)]),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      _bar(),
                      if (rings.isNotEmpty) SizedBox(height: 92, child: _rings(rings)),
                      if (!loading) _chips(all),
                    ]),
                  ),
                ),
              ),
            ),
            if (story != null)
              Positioned(
                left: 0, right: 0, bottom: 0,
                child: IgnorePointer(
                  ignoring: !controls,
                  child: AnimatedSlide(
                    offset: controls ? Offset.zero : const Offset(0, 1),
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    child: Container(
                      padding: EdgeInsets.fromLTRB(8, 6, 8, bottom + 6),
                      decoration: const BoxDecoration(color: Brand.ink),
                      child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                        _action(Icons.ios_share, t('Share', 'பகிர்'), () => _share(story)),
                        _action(saved.contains(story.id) ? Icons.bookmark : Icons.bookmark_border,
                            saved.contains(story.id) ? t('Saved', 'சேமித்தது') : t('Save', 'சேமி'), () => _save(story)),
                        _action(Icons.layers_outlined, t('${story.sourceCount} sources', '${story.sourceCount} ஆதாரங்கள்'), () => _open(story)),
                        _action(Icons.balance, t('How they tell it', 'எப்படிச் சொல்கிறார்கள்'), () => _open(story)),
                      ]),
                    ),
                  ),
                ),
              ),
            if (pendingNew > 0)
              Positioned(
                top: top + 12, left: 0, right: 0,
                child: Center(child: Material(
                  color: Brand.local,
                  shape: const StadiumBorder(),
                  elevation: 4,
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: _showPending,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      child: Text(t('↑ $pendingNew new stories', '↑ $pendingNew புதிய செய்திகள்'),
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                    ),
                  ),
                )),
              ),
          ]);
        },
      ),
    );
  }

  Widget _action(IconData icon, String label, VoidCallback onTap) => Expanded(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, color: Colors.white, size: 22),
              const SizedBox(height: 4),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      );

  void _share(DeckCard c) => SharePlus.instance.share(ShareParams(text: '${c.headline}${c.summary == null ? '' : '\n\n${c.summary}'}'));

  // The edition cover: what's new for you, how long it takes, the trending topics and the top three.
  Widget _cover(List<Ring> rings, List<DeckCard> all, List<DeckCard> cards, double top) {
    final h = DateTime.now().hour;
    final greet = h >= 5 && h < 12
        ? t('Good morning', 'காலை வணக்கம்')
        : h >= 12 && h < 17
            ? t('Good afternoon', 'மதிய வணக்கம்')
            : h >= 17 && h < 22
                ? t('Good evening', 'மாலை வணக்கம்')
                : t('Tonight in', 'இன்றிரவு');
    final today = all.where((c) => DateTime.now().difference(c.createdAt).inHours < 24).length;
    final mins = (cards.length * 12 / 60).ceil().clamp(1, 99);
    return Container(
      color: Brand.paper,
      padding: EdgeInsets.only(top: top),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _bar(),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 22, 18, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(greet.endsWith('in') || greet == 'இன்றிரவு' ? '$greet $district' : '$greet,\n$district', style: Brand.headline(40, tamil: tamil)),
            const SizedBox(height: 8),
            Text(
              offline
                  ? t('Offline · edition from ${_hm(editionAt)}', 'இணையம் இல்லை · ${_hm(editionAt)} பதிப்பு')
                  : t('$today new today · about $mins min to catch up', 'இன்று $today புதியவை · சுமார் $mins நிமிடம்'),
              style: const TextStyle(fontSize: 15, color: Brand.mute, fontWeight: FontWeight.w600),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        if (rings.isNotEmpty) SizedBox(height: 92, child: _rings(rings)),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
          child: Text(t('TOP RIGHT NOW', 'இப்போது முக்கியம்'), style: const TextStyle(fontSize: 12, letterSpacing: 1.2, fontWeight: FontWeight.w800, color: Brand.mute)),
        ),
        for (final (i, c) in cards.take(3).indexed)
          InkWell(
            onTap: () => _open(c),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 26, child: Text('${i + 1}', style: Brand.headline(22, color: Brand.scope(c.scope)))),
                Expanded(child: Text(c.headline, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, height: 1.3, fontWeight: FontWeight.w700))),
              ]),
            ),
          ),
        const Spacer(),
        Center(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 28),
            child: Column(children: [
              const Icon(Icons.keyboard_arrow_up, size: 30),
              Text(t('Swipe up to start', 'தொடங்க மேலே ஸ்வைப் செய்யுங்கள்'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _bar() => Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
        child: Row(children: [
          const CircleAvatar(radius: 13, backgroundColor: Brand.ink, child: CircleAvatar(radius: 6, backgroundColor: Brand.local)),
          const SizedBox(width: 8),
          const Text('Name pending', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, letterSpacing: -.2)),
          const Spacer(),
          _pill(
            onTap: _pickDistrict,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              CustomPaint(size: const Size(11, 11), painter: ScopeShape('local')),
              const SizedBox(width: 6),
              Text(district, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              const Icon(Icons.expand_more, size: 16),
            ]),
          ),
          const SizedBox(width: 8),
          _pill(
            dark: true,
            onTap: () {
              tamil = !tamil;
              _reload();
            },
            child: Text(tamil ? 'EN' : 'த', style: const TextStyle(color: Brand.paper, fontWeight: FontWeight.w800, fontSize: 13)),
          ),
        ]),
      );

  Widget _pill({required Widget child, required VoidCallback onTap, bool dark = false}) => Material(
        color: dark ? Brand.ink : Colors.transparent,
        shape: StadiumBorder(side: BorderSide(color: Brand.ink, width: dark ? 0 : 1.5)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7), child: child),
        ),
      );

  Widget _chips(List<DeckCard> all) {
    final secs = _sections(all);
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
        itemCount: secs.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final (id, label) = secs[i];
          final on = id == section;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: BoxDecoration(
              color: on ? Brand.ink : Colors.transparent,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: on ? Brand.ink : Brand.line, width: 1.5),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: () => setState(() {
                section = id;
                read = 0;
                cur = -1;
              }),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: on ? Brand.paper : Brand.ink)),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _rings(List<Ring> rings) => ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        itemCount: rings.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) {
          final r = rings[i];
          final fresh = !seen.contains(r.id);
          return GestureDetector(
            onTap: () {
              setState(() => seen.add(r.id));
              Navigator.of(context).push(PageRouteBuilder(
                opaque: false,
                transitionDuration: const Duration(milliseconds: 220),
                pageBuilder: (_, __, ___) => RingViewer(
                  rings: rings,
                  start: i,
                  district: district,
                  onOpenStory: (cardId) {
                    Navigator.of(context).pop();
                    _openId(cardId);
                  },
                ),
                transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .94, end: 1.0).animate(a), child: child)),
              ));
            },
            child: SizedBox(
              width: 62,
              child: Column(children: [
                Container(
                  width: 58,
                  height: 58,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: fresh ? (r.badge == 'pol' ? Brand.ink : Brand.scope(r.scope)) : Brand.line, width: fresh ? 3 : 2),
                  ),
                  child: ClipOval(child: CardPhoto(r.imageUrl, r.badge)),
                ),
                const SizedBox(height: 5),
                Text(r.label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fresh ? Brand.ink : Brand.mute)),
              ]),
            ),
          );
        },
      );

  Widget _ringsSkeleton() => ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        itemCount: 6,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, __) => const Pulse(child: CircleAvatar(radius: 29, backgroundColor: Brand.line)),
      );

  Widget _error() => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(t("Couldn't load the news. Check your connection.", 'செய்திகளை ஏற்ற முடியவில்லை. இணைப்பைச் சரிபார்க்கவும்.')),
          TextButton(onPressed: _reload, child: Text(t('Try again', 'மீண்டும் முயற்சிக்கவும்'))),
        ]),
      );
}
