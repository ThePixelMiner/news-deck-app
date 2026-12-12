import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api.dart';
import '../location.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/card_deck.dart';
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

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: FutureBuilder(
            future: load,
            builder: (context, snap) {
              if (snap.hasError) return _error();
              final loading = !snap.hasData;
              final (rings, all) = snap.data ?? (const <Ring>[], const <DeckCard>[]);
              final cards = _filter(all, section);
              assignLayouts(cards);
              return Column(children: [
                _bar(),
                _edition(all, cards, loading),
                SizedBox(height: 92, child: loading ? _ringsSkeleton() : _rings(rings)),
                if (!loading) _chips(all),
                Expanded(
                  child: Stack(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
                    child: loading
                        ? const DeckSkeleton()
                        : CardDeck(
                            key: ValueKey('$district-$tamil-$section-${loadedAt.millisecondsSinceEpoch}'),
                            cards: cards,
                            district: district,
                            tamil: tamil,
                            onOpen: _open,
                            onIndex: (i) {
                              setState(() => read = i);
                              _prefetch(cards, i + 1);
                            },
                            onRefresh: _reload,
                            onSave: _save,
                          ),
                  ),
                  if (pendingNew > 0)
                    Positioned(
                      top: 18, left: 0, right: 0,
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
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    loading || read >= cards.length ? ' ' : '${read + 1} / ${cards.length}  ·  ${t('Swipe up for next · down to go back', 'மேலே ஸ்வைப்: அடுத்தது · கீழே: முந்தையது')}',
                    style: const TextStyle(fontSize: 12.5, color: Brand.mute, fontWeight: FontWeight.w600),
                  ),
                ),
              ]);
            },
          ),
        ),
      );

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

  // "Good evening, Chennai" + how much is new + a bar that fills as you read.
  Widget _edition(List<DeckCard> all, List<DeckCard> cards, bool loading) {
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
    final progress = cards.isEmpty ? 0.0 : (read / cards.length).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(greet.endsWith('in') || greet == 'இன்றிரவு' ? '$greet $district' : '$greet, $district', style: Brand.headline(26, tamil: tamil)),
        const SizedBox(height: 4),
        Text(
          loading
              ? t("Getting today's news…", 'இன்றைய செய்திகள் வருகின்றன…')
              : offline
                  ? t('Offline · edition from ${_hm(editionAt)}', 'இணையம் இல்லை · ${_hm(editionAt)} பதிப்பு')
                  : t('$today new today · about $mins min to catch up', 'இன்று $today புதியவை · சுமார் $mins நிமிடம்'),
          style: const TextStyle(fontSize: 13.5, color: Brand.mute, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: progress),
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 4, backgroundColor: Brand.line, color: Brand.local),
          ),
        ),
      ]),
    );
  }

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
