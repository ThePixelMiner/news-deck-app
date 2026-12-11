class DeckCard {
  final String id, storyId, style, scope, headline;
  final String? bigNumber, sideGovt, sideOpp, recordShows, imageUrl, outlet;
  final String topic;
  final int sourceCount;
  final DateTime createdAt;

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
        outlet = j['outlet'],
        topic = j['topic'] ?? 'general',
        sourceCount = j['source_count'] ?? 0,
        createdAt = DateTime.parse(j['created_at']);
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
