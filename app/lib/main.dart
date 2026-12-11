import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'api.dart';
import 'theme.dart';
import 'screens/home.dart';

// On the web the app is served from the same bucket as the feed, so a relative path works.
const _feedBaseEnv = String.fromEnvironment('FEED_BASE');
final feedBase = _feedBaseEnv.isNotEmpty ? _feedBaseEnv : (kIsWeb ? '' : 'https://pub-6dbafb5f5bff48f6bd3ebb4ae13164e5.r2.dev');

void main() => runApp(const NewsDeckApp());

class NewsDeckApp extends StatelessWidget {
  const NewsDeckApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'News',
        debugShowCheckedModeBanner: false,
        theme: Brand.theme(),
        home: HomeScreen(api: Api(feedBase)),
      );
}
