import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api.dart';
import '../location.dart';
import '../models.dart';
import '../theme.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:ui' show ImageFilter;
import '../widgets/card_deck.dart';
import '../widgets/framing.dart';
import '../widgets/trust.dart';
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
  bool tamil = false; // English first for now; the language switch lives in the explore sheet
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
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() => saved = (p.getStringList('saved') ?? []).toSet());
      if (p.getString('lang') == 'ta') {
        tamil = true;
        _reload();
      }
    });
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
        cur = 0;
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
    feedKey.currentState?.toIndex(0);
    setState(() {
      read = 0;
      cur = 0;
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


  // Where you are in the edition, and which story is on screen.
  int cur = 0;
  final feedKey = GlobalKey<StoryFeedState>();
  static const _months = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];
  static const _days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];

  String get _editionLine {
    final n = DateTime.now();
    final part = n.hour < 12 ? 'MORNING' : n.hour < 17 ? 'AFTERNOON' : 'EVENING';
    return '${_days[n.weekday - 1]} ${n.day} ${_months[n.month - 1]} · $part EDITION';
  }

  void _framing(DeckCard c) => showFramingSheet(context, api: widget.api, cardId: c.id);

  void _shareTop(List<DeckCard> cards) => SharePlus.instance.share(ShareParams(
      text: "Today's top 3 · $district\n\n${cards.take(3).indexed.map((e) => '${e.$1 + 1}. ${e.$2.headline}').join('\n')}"));

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    const headerH = 196.0; // masthead + rings + chips
    final barH = 64 + bottom + 10;
    return Scaffold(
      backgroundColor: Brand.ink,
      body: FutureBuilder(
        future: load,
        builder: (context, snap) {
          if (snap.hasError) return ColoredBox(color: Brand.paper, child: SafeArea(child: _error()));
          final loading = !snap.hasData;
          final (rings, all) = snap.data ?? (const <Ring>[], const <DeckCard>[]);
          final cards = _filter(all, section);
          assignLayouts(cards);
          final done = !loading && cur >= cards.length;
          final light = done; // the caught-up page is paper, so the overlay turns dark-on-light
          return Stack(children: [
            Positioned.fill(
              child: loading
                  ? ColoredBox(color: Brand.paper, child: SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(18, headerH, 18, 90), child: const DeckSkeleton())))
                  : StoryFeed(
                      key: feedKey,
                      cards: cards,
                      district: district,
                      top: top + headerH,
                      bottom: barH,
                      onOpen: _open,
                      onFraming: _framing,
                      onShareTop: () => _shareTop(cards),
                      onIndex: (i) {
                        setState(() {
                          cur = i;
                          read = i;
                        });
                        _prefetch(cards, i + 1);
                      },
                      onRefresh: _reload,
                      onSave: _save,
                    ),
            ),
            // Masthead, edition, progress, trending rings and sections, over the top of the photo.
            Positioned(
              top: 0, left: 0, right: 0,
              child: IgnorePointer(
                ignoring: false,
                child: Padding(
                  padding: EdgeInsets.only(top: top + 6),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _masthead(cards, light),
                    const SizedBox(height: 10),
                    SizedBox(height: 78, child: _rings(rings, light)),
                    if (!loading) _chips(all, light),
                  ]),
                ),
              ),
            ),
            // The frosted pill bar.
            Positioned(left: 16, right: 16, bottom: bottom + 10, child: _pillBar(all, light)),
            if (pendingNew > 0)
              Positioned(
                top: top + headerH + 4, left: 0, right: 0,
                child: Center(child: Material(
                  color: Brand.ink,
                  shape: const StadiumBorder(),
                  elevation: 4,
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: _showPending,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      child: Text('↑ $pendingNew new stories', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                    ),
                  ),
                )),
              ),
          ]);
        },
      ),
    );
  }

  Widget _masthead(List<DeckCard> cards, bool light) {
    final fg = light ? Brand.ink : Colors.white;
    final n = cards.length;
    final shown = n == 0 ? 0 : (cur + 1).clamp(1, n);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Rypple', style: Brand.serif(36, color: fg)),
          const SizedBox(height: 3),
          Text(offline ? 'OFFLINE · EDITION FROM ${_hm(editionAt)}' : _editionLine,
              style: Brand.label(color: fg.withValues(alpha: .8), size: 10.5)),
        ])),
        if (n > 0)
          SizedBox(
            width: 70,
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('$shown of $n', style: TextStyle(color: fg, fontSize: 12.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: (shown / n).clamp(0.0, 1.0)),
                  duration: const Duration(milliseconds: 300),
                  builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 3,
                      backgroundColor: fg.withValues(alpha: .25), color: fg),
                ),
              ),
            ]),
          ),
      ]),
    );
  }

  Widget _pillBar(List<DeckCard> all, bool light) {
    Widget icon(IconData i, VoidCallback onTap, {bool on = false, String? label}) => Semantics(
          button: true,
          label: label,
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              width: 46, height: 46,
              decoration: BoxDecoration(color: on ? Colors.white : Colors.transparent, shape: BoxShape.circle),
              child: Icon(i, size: 22, color: on ? Brand.ink : Colors.white),
            ),
          ),
        );
    Widget frost(Widget child) => ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: (light ? Brand.ink : const Color(0xFF1C1C1C)).withValues(alpha: light ? .92 : .55),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: Colors.white.withValues(alpha: .14)),
              ),
              child: child,
            ),
          ),
        );
    return Row(children: [
      Expanded(child: frost(Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        icon(Icons.article_outlined, () => feedKey.currentState?.toStart(), on: true, label: 'Feed'),
        icon(Icons.radio_button_checked, _explore, label: 'District and sections'),
        icon(Icons.bar_chart_rounded, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MediaIndexScreen(api: widget.api))), label: 'Media report card'),
        icon(saved.isEmpty ? Icons.bookmark_border : Icons.bookmark, () => _savedSheet(all), label: 'Saved'),
      ]))),
      const SizedBox(width: 10),
      frost(icon(Icons.search, () => _search(all), label: 'Search')),
    ]);
  }

  // District, language and the method, in one quiet sheet.
  void _explore() => showModalBottomSheet(
        context: context,
        backgroundColor: Brand.paper,
        builder: (_) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 12),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Your edition', style: Brand.serif(28)),
              const SizedBox(height: 14),
              ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.place_outlined), title: const Text('District'),
                  trailing: Text(district, style: const TextStyle(fontWeight: FontWeight.w700)), onTap: () {
                Navigator.pop(context);
                _pickDistrict();
              }),
              ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.translate), title: const Text('Language'),
                  trailing: Text(tamil ? 'தமிழ்' : 'English', style: const TextStyle(fontWeight: FontWeight.w700)), onTap: () async {
                Navigator.pop(context);
                tamil = !tamil;
                (await SharedPreferences.getInstance()).setString('lang', tamil ? 'ta' : 'en');
                _reload();
              }),
              ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.balance), title: const Text('How we judge framing'), onTap: () {
                Navigator.pop(context);
                showMethod(context, tamil);
              }),
            ]),
          ),
        ),
      );

  void _savedSheet(List<DeckCard> all) {
    final list = all.where((c) => saved.contains(c.id)).toList();
    showModalBottomSheet(
      context: context,
      backgroundColor: Brand.paper,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .6,
        builder: (context, scroll) => ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(22, 22, 22, 24), children: [
          Text('Saved', style: Brand.serif(28)),
          const SizedBox(height: 6),
          if (list.isEmpty) const Text('Press and hold a story to save it for later.', style: TextStyle(color: Brand.mute)),
          for (final c in list) _row(c, () {
            Navigator.pop(context);
            _open(c);
          }),
        ]),
      ),
    );
  }

  Future<void> _search(List<DeckCard> all) => Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true, builder: (_) => _SearchScreen(cards: all, row: _row, onOpen: _open)));

  Widget _row(DeckCard c, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: 64, height: 64, child: CardPhoto(c.imageUrl, c.scope))),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((c.outlet ?? '').split(':').first.toUpperCase(), style: Brand.outlet(size: 11)),
              const SizedBox(height: 3),
              Text(c.headline, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, height: 1.3)),
            ])),
          ]),
        ),
      );

  Widget _chips(List<DeckCard> all, bool light) {
    final secs = _sections(all).where((s) => s.$1 != 'saved').toList();
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
        itemCount: secs.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final (id, label) = secs[i];
          final on = id == section;
          final fg = light ? Brand.ink : Colors.white;
          return GestureDetector(
            onTap: () {
              setState(() {
                section = id;
                read = 0;
                cur = 0;
              });
              feedKey.currentState?.toIndex(0);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? fg : fg.withValues(alpha: .14),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: on ? (light ? Colors.white : Brand.ink) : fg)),
            ),
          );
        },
      ),
    );
  }

  Widget _rings(List<Ring> rings, bool light) => ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        itemCount: rings.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) {
          final r = rings[i];
          final fresh = !seen.contains(r.id);
          final fg = light ? Brand.ink : Colors.white;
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
              width: 58,
              child: Column(children: [
                Container(
                  width: 54, height: 54,
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: fresh ? fg : fg.withValues(alpha: .35), width: 2)),
                  child: ClipOval(child: CardPhoto(r.imageUrl, r.badge)),
                ),
                const SizedBox(height: 5),
                Text(r.label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fresh ? fg : fg.withValues(alpha: .6))),
              ]),
            ),
          );
        },
      );

  Widget _error() => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(t("Couldn't load the news. Check your connection.", 'செய்திகளை ஏற்ற முடியவில்லை. இணைப்பைச் சரிபார்க்கவும்.')),
          TextButton(onPressed: _reload, child: Text(t('Try again', 'மீண்டும் முயற்சிக்கவும்'))),
        ]),
      );
}

class _SearchScreen extends StatefulWidget {
  const _SearchScreen({required this.cards, required this.row, required this.onOpen});
  final List<DeckCard> cards;
  final Widget Function(DeckCard, VoidCallback) row;
  final void Function(DeckCard) onOpen;

  @override
  State<_SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<_SearchScreen> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final words = q.toLowerCase().split(' ').where((w) => w.isNotEmpty).toList();
    final hits = words.isEmpty
        ? <DeckCard>[]
        : widget.cards.where((c) {
            final t = '${c.headline} ${c.summary ?? ''} ${c.outlet ?? ''}'.toLowerCase();
            return words.every(t.contains);
          }).toList();
    return Scaffold(
      backgroundColor: Brand.paper,
      appBar: AppBar(
        backgroundColor: Brand.paper,
        title: TextField(
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Search today\'s stories', border: InputBorder.none),
          onChanged: (v) => setState(() => q = v),
        ),
      ),
      body: ListView(padding: const EdgeInsets.symmetric(horizontal: 20), children: [
        if (words.isNotEmpty && hits.isEmpty) const Padding(padding: EdgeInsets.only(top: 30), child: Text('Nothing in today\'s edition matches.', style: TextStyle(color: Brand.mute))),
        for (final c in hits) widget.row(c, () {
          Navigator.pop(context);
          widget.onOpen(c);
        }),
      ]),
    );
  }
}
