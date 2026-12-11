import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:ui' show PointerDeviceKind;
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
        // Let a mouse drag scroll and pull, like a finger, so the web build behaves like the phone.
        scrollBehavior: const MaterialScrollBehavior().copyWith(dragDevices: PointerDeviceKind.values.toSet()),
        home: HomeScreen(api: Api(feedBase)),
        // On a wide screen (desktop browser) show the app at phone width, centred.
        builder: (context, child) => ColoredBox(
          color: const Color(0xFFE7E2DA),
          child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: child)),
        ),
      );
}
