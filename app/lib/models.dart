class DeckCard {
  final String id, storyId, style, scope, headline;
  final String? bigNumber, sideGovt, sideOpp, recordShows, imageUrl, imageCredit, outlet;
  final String topic;
  final int sourceCount;
  final DateTime createdAt;
  // Style lines (any may be missing): why it matters here, three steps (what / why / next), a quote,
  // a live timeline, a news-channel video.
  final String? whyHere, quote, quoteBy, summary;
  final List<String>? steps;
  final List<({String time, String text})>? timeline;
  final Map<String, dynamic>? video;
  /// Hoax check: {status: false|misleading|confirmed|single, outlets, by, url}.
  final Map<String, dynamic>? check;
  /// How this story's reports frame it: supportive / neutral / critical counts.
  final Map<String, int> framing;
  /// The layout shown in the deck: the card's own style, varied so plain photo cards don't run in a row.
  late String layout = style;

  DeckCard.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        storyId = j['story_id'],
        style = j['style'],
        scope = j['scope'],
        headline = j['headline'],
        bigNumber = j['big_number'],
        sideGovt = j['side_govt'],
        sideOpp = j['side_opp'],
        recordShows = j['record_shows'],
        imageUrl = j['image_url'],
        imageCredit = j['image_credit'],
        outlet = j['outlet'],
        topic = j['topic'] ?? 'general',
        sourceCount = j['source_count'] ?? 0,
        createdAt = DateTime.parse(j['created_at']),
        whyHere = j['why_here'],
        summary = j['summary'],
        quote = j['quote'],
        quoteBy = j['quote_by'],
        steps = (j['steps'] as List?)?.cast<String>(),
        timeline = (j['timeline'] as List?)
            ?.map((t) => (time: (t['time'] ?? '') as String, text: (t['text'] ?? '') as String))
            .toList(),
        video = j['video'] as Map<String, dynamic>?,
        check = j['check'] as Map<String, dynamic>?,
        framing = {
          for (final k in const ['supportive', 'neutral', 'critical'])
            k: ((j['framing'] as Map?)?[k] as num?)?.toInt() ?? (k == 'neutral' ? (j['source_count'] ?? 1) as int : 0)
        };
}

/// Plain photo cards in a row take turns as magazine and explainer cards, when they have the lines for it.
void assignLayouts(List<DeckCard> cards) {
  var run = 0;
  String prev = '';
  for (final c in cards) {
    c.layout = c.style;
    // Two big-number cards in a row lose their punch: the second shows as a photo card.
    if (c.style == 'number' && prev == 'number') c.layout = 'photo';
    prev = c.layout;
    if (c.layout == 'photo' && c.style == 'number') { run = 0; continue; }
    if (c.style != 'photo') { run = 0; continue; }
    final turn = run++ % 3;
    if (turn == 1 && c.whyHere != null) c.layout = 'magazine';
    if (turn == 2 && (c.steps?.length ?? 0) == 3) c.layout = 'explainer';
  }
}

class Ring {
  final String id, label, scope, topic;
  final String? imageUrl;
  final List<({String title, String text, String cardId, String? imageUrl})> slides;

  Ring.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        label = j['label'],
        scope = j['scope'],
        topic = j['topic'] ?? 'general',
        imageUrl = j['image_url'],
        slides = [
          for (final s in j['slides'] as List)
            (title: s['title'] as String, text: (s['text'] ?? '') as String, cardId: s['card_id'] as String, imageUrl: s['image_url'] as String?)
        ];

  /// Politics rings get the ink/white outline, everything else its scope colour.
  String get badge => topic == 'politics' ? 'pol' : scope;
}

String scopeName(String s, {String district = '', bool tamil = false}) => switch (s) {
      'local' => district,
      'tn' => tamil ? 'தமிழ்நாடு' : 'Tamil Nadu',
      'india' => tamil ? 'இந்தியா' : 'India',
      'world' => tamil ? 'உலகம்' : 'World',
      _ => tamil ? 'அரசியல்' : 'Politics',
    };
