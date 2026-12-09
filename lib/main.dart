import 'package:material_ui/material_ui.dart';

import 'ui/home_screen.dart';

void main() {
  runApp(const TowerInspectApp());
}

const medesaNavy = Color(0xFF1B2A6B);

class TowerInspectApp extends StatelessWidget {
  const TowerInspectApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tower Inspect',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: medesaNavy),
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder(), isDense: true),
        visualDensity: VisualDensity.standard,
      ),
      home: const HomeScreen(),
    );
  }
}
