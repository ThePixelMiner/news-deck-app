import 'package:flutter/material.dart';
import '../api.dart';
import '../location.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/card_deck.dart';
import '../widgets/cards.dart';
import 'opened_card.dart';
import 'ring_viewer.dart';

/// Home: name, district chip, language switch, trending rings, the deck.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.api});
  final Api api;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String district = 'Chennai';
  bool tamil = true;
  late Future<(List<Ring>, List<DeckCard>)> load = _load();

  @override
  void initState() {
    super.initState();
    _locate();
  }

  // Show a deck straight away; meanwhile use the saved district or the phone's location.
  // If location is refused or far from every district, ask the reader to pick.
  Future<void> _locate() async {
    final d = await savedOrNearestDistrict().timeout(const Duration(seconds: 20), onTimeout: () => null);
    if (!mounted) return;
    if (d == null) return _pickDistrict();
    if (d != district) setState(() {
      district = d;
      load = _load();
    });
  }

  Future<void> _pickDistrict() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Brand.paper,
      builder: (_) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(padding: EdgeInsets.all(18), child: Text('Your district', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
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
    setState(() {
      district = picked;
      load = _load();
    });
  }
  final seen = <String>{};

  Future<(List<Ring>, List<DeckCard>)> _load() async {
    final lang = tamil ? 'ta' : 'en';
    return (await widget.api.rings(district, lang), await widget.api.deck(district, lang));
  }

  void _open(DeckCard c) => Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true, builder: (_) => OpenedCard(api: widget.api, cardId: c.id, district: district, tamil: tamil)));

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: FutureBuilder(
            future: load,
            builder: (context, snap) {
              if (snap.hasError) return _error();
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final (rings, cards) = snap.data!;
              return Column(children: [
                _bar(),
                SizedBox(height: 96, child: _rings(rings, cards)),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
                    child: CardDeck(cards: cards, district: district, tamil: tamil, onOpen: _open),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Text('Swipe any way for the next card · Tap to open',
                      style: TextStyle(fontSize: 13, color: Brand.mute, fontWeight: FontWeight.w500)),
                ),
              ]);
            },
          ),
        ),
      );

  Widget _bar() => Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
        child: Row(children: [
          const CircleAvatar(radius: 13, backgroundColor: Brand.ink, child: CircleAvatar(radius: 6, backgroundColor: Brand.local)),
          const SizedBox(width: 8),
          const Text('Name pending', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
          const Spacer(),
          OutlinedButton.icon(
            onPressed: _pickDistrict,
            icon: CustomPaint(size: const Size(13, 13), painter: ScopeShape('local')),
            label: Text(district),
            style: OutlinedButton.styleFrom(foregroundColor: Brand.ink, side: const BorderSide(color: Brand.ink, width: 1.5)),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            tooltip: 'Switch headline language',
            style: IconButton.styleFrom(backgroundColor: Brand.ink),
            onPressed: () => setState(() {
              tamil = !tamil;
              load = _load();
            }),
            icon: Text(tamil ? 'EN' : 'த', style: const TextStyle(color: Brand.paper, fontWeight: FontWeight.w700)),
          ),
        ]),
      );

  Widget _rings(List<Ring> rings, List<DeckCard> cards) => ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        itemCount: rings.length,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (_, i) {
          final r = rings[i];
          final outline = seen.contains(r.id) ? Brand.line : (r.badge == 'pol' ? Brand.ink : Brand.scope(r.scope));
          return GestureDetector(
            onTap: () {
              setState(() => seen.add(r.id));
              Navigator.of(context).push(PageRouteBuilder(
                opaque: false,
                pageBuilder: (_, __, ___) => RingViewer(
                  rings: rings,
                  start: i,
                  district: district,
                  onOpenStory: (ring) {
                    Navigator.of(context).pop();
                    final match = cards.where((c) => c.storyId == ring.storyId);
                    if (match.isNotEmpty) _open(match.first);
                  },
                ),
              ));
            },
            child: SizedBox(
              width: 64,
              child: Column(children: [
                Container(
                  width: 58,
                  height: 58,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: outline, width: 3)),
                  child: ClipOval(child: CardPhoto(r.imageUrl, r.badge)),
                ),
                const SizedBox(height: 5),
                Text(r.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ]),
            ),
          );
        },
      );

  Widget _error() => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text("Couldn't load the news. Check your connection."),
          TextButton(onPressed: () => setState(() => load = _load()), child: const Text('Try again')),
        ]),
      );
}
