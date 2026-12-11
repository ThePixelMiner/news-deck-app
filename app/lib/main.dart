import 'package:flutter/material.dart';
import 'api.dart';
import 'theme.dart';
import 'screens/home.dart';

const apiBase = String.fromEnvironment('API_BASE', defaultValue: 'http://10.0.2.2:8080');

void main() => runApp(const NewsDeckApp());

class NewsDeckApp extends StatelessWidget {
  const NewsDeckApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'News',
        debugShowCheckedModeBanner: false,
        theme: Brand.theme(),
        home: HomeScreen(api: Api(apiBase)),
      );
}
