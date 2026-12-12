import 'dart:math';
import 'package:flutter/material.dart';
import '../models.dart';
import '../theme.dart';
import 'cards.dart';
import 'trust.dart';
import 'video_player.dart';

/// One story, filling the screen: the picture on top, then the headline, the 60-word summary and why it
/// matters here. The top half changes with the story: photo, a big number, a quote, a live timeline, a video.
class StoryPage extends StatelessWidget {
  const StoryPage(this.card, {super.key, required this.district, required this.tamil, required this.active, required this.onOpen, this.topInset = 0});
  final DeckCard card;
  final String district;
  final bool tamil, active;
  final VoidCallback onOpen;
  final double topInset;

  String t(String en, String ta) => tamil ? ta : en;
  bool get _video => card.layout == 'video' && card.video != null;
  bool get _number => card.layout == 'number' && (card.bigNumber ?? '').isNotEmpty;
  bool get _quote => card.layout == 'quote' && card.quote != null;
  bool get _live => card.layout == 'developing' && (card.timeline?.length ?? 0) >= 2;

  double get _headSize {
    final n = card.headline.length;
    final base = tamil ? 22.0 : 26.0;
    return n > 90 ? base * .8 : n > 60 ? base * .9 : base;
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: Brand.paper,
        child: LayoutBuilder(builder: (context, box) {
          final topH = box.maxHeight * (_video ? .5 : .42);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(height: topH, child: _top(context)),
            Expanded(child: _body(context)),
          ]);
        }),
      );

  // ── top half ───────────────────────────────────────────────────────────
  Widget _top(BuildContext context) {
    final badge = Positioned(left: 16, bottom: 12, child: ScopeBadge(card.topic == 'politics' && card.layout == 'sides' ? 'pol' : card.scope, district: district, tamil: tamil));
    final flagged = card.check?['status'] == 'false' || card.check?['status'] == 'misleading';
    final flag = flagged ? Positioned(right: 14, bottom: 12, child: CheckChip(card.check, tamil: tamil)) : const SizedBox.shrink();
    if (_number) {
      final on = Brand.onScope(card.scope);
      return Stack(fit: StackFit.expand, children: [
        CardPhoto(card.imageUrl, card.scope),
        ColoredBox(color: Brand.scope(card.scope).withValues(alpha: card.imageUrl == null ? 1 : .88)),
        Padding(
          padding: EdgeInsets.fromLTRB(18, topInset + 16, 18, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ScopeBadge(card.scope, district: district, tamil: tamil),
            const Spacer(),
            FittedBox(child: CountUp(card.bigNumber!, active: active, style: Brand.headline(96, color: on).copyWith(height: .95))),
          ]),
        ),
        flag,
      ]);
    }
    if (_quote) {
      return Stack(fit: StackFit.expand, children: [
        SlowZoom(active: active, child: ColorFiltered(colorFilter: const ColorFilter.matrix(<double>[
          .2126, .7152, .0722, 0, 0, .2126, .7152, .0722, 0, 0, .2126, .7152, .0722, 0, 0, 0, 0, 0, 1, 0]), child: CardPhoto(card.imageUrl, card.scope))),
        const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [Color(0xF0141414), Color(0x55141414)]))),
        Padding(
          padding: EdgeInsets.fromLTRB(18, topInset + 12, 18, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
            Text('“', style: Brand.headline(72, color: Brand.tn).copyWith(height: .8)),
            Flexible(child: Text(card.quote!, maxLines: 5, overflow: TextOverflow.ellipsis,
                style: Brand.headline(card.quote!.length > 110 ? 20 : 24, color: Colors.white, tamil: RegExp(r'[஀-௿]').hasMatch(card.quote!)))),
            if (card.quoteBy != null) ...[
              const SizedBox(height: 6),
              Text('— ${card.quoteBy}', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 13)),
            ],
          ]),
        ),
        flag,
      ]);
    }
    return Stack(fit: StackFit.expand, children: [
      SlowZoom(active: active, child: CardPhoto(_video ? 'https://i.ytimg.com/vi/${card.video!['id']}/hqdefault.jpg' : card.imageUrl, card.scope)),
      // a soft shade under the status bar so the time stays readable on bright photos
      const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, .28], colors: [Color(0x66000000), Colors.transparent]))),
      if (_video)
        Center(child: GestureDetector(
          onTap: () => VideoScreen.open(context, videoId: card.video!['id'] as String, headline: card.headline,
              channel: (card.video!['channel'] ?? 'News channel') as String, onReadStory: onOpen),
          child: Container(
            width: 66, height: 66,
            decoration: const BoxDecoration(color: Color(0xEEFFFFFF), shape: BoxShape.circle),
            child: const Icon(Icons.play_arrow_rounded, size: 44, color: Brand.ink),
          ),
        )),
      if (_live)
        Positioned(left: 16, top: topInset + 14, child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: Brand.local, borderRadius: BorderRadius.circular(99)),
          child: Text(t('● LIVE · updated ${_ago(card.createdAt)}', '● நேரலை · ${_ago(card.createdAt)}'),
              style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800)),
        )),
      badge,
      flag,
    ]);
  }

  // ── text half ──────────────────────────────────────────────────────────
  Widget _body(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(card.headline, maxLines: 4, overflow: TextOverflow.ellipsis, style: Brand.headline(_headSize, tamil: tamil)),
          const SizedBox(height: 10),
          Expanded(
            child: ClipRect(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (_live)
                  for (final (i, e) in card.timeline!.take(4).indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(margin: const EdgeInsets.only(top: 5, right: 10), width: 8, height: 8,
                            decoration: BoxDecoration(shape: BoxShape.circle, color: i == 0 ? Brand.local : Brand.line)),
                        Expanded(child: Text.rich(TextSpan(children: [
                          TextSpan(text: '${e.time}  ', style: const TextStyle(fontWeight: FontWeight.w800, color: Brand.mute)),
                          TextSpan(text: e.text),
                        ]), style: TextStyle(fontSize: 14.5, height: 1.35, fontWeight: i == 0 ? FontWeight.w700 : FontWeight.w500))),
                      ]),
                    )
                else if ((card.summary ?? '').isNotEmpty)
                  // Whole lines only: as many as fit, ending in "…" rather than a half-cut line.
                  Flexible(child: LayoutBuilder(builder: (context, box) {
                    final size = tamil ? 15.0 : 16.0;
                    final line = size * 1.5 * MediaQuery.textScalerOf(context).scale(1);
                    return Text(card.summary!, maxLines: max(1, (box.maxHeight / line).floor()), overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: size, height: 1.5, color: const Color(0xFF222222)));
                  })),
                if (card.whyHere != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.only(left: 10),
                    decoration: const BoxDecoration(border: Border(left: BorderSide(color: Brand.local, width: 3))),
                    child: Text.rich(TextSpan(children: [
                      TextSpan(text: t('Why it matters here: ', 'இங்கே ஏன் முக்கியம்: '), style: const TextStyle(color: Brand.local, fontWeight: FontWeight.w800)),
                      TextSpan(text: card.whyHere),
                    ]), maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, height: 1.4, color: Color(0xFF333333))),
                  ),
                ],
              ]),
            ),
          ),
          _foot(),
        ]),
      );

  Widget _foot() {
    final meta = [
      if (card.outlet != null) card.outlet!.split(':').first,
      _ago(card.createdAt),
      card.sourceCount == 1 ? t('1 source', '1 மூலம்') : t('${card.sourceCount} sources', '${card.sourceCount} மூலங்கள்'),
    ].join(' · ');
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 10, 0, 14),
        child: Row(children: [
          Expanded(child: Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Brand.mute, fontWeight: FontWeight.w600))),
          Text(t('More ›', 'மேலும் ›'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Brand.ink)),
        ]),
      ),
    );
  }
}

String _ago(DateTime t) {
  final m = DateTime.now().difference(t).inMinutes;
  if (m < 60) return '$m min';
  if (m < 60 * 24) return '${m ~/ 60} hr';
  return '${m ~/ 1440} d';
}
