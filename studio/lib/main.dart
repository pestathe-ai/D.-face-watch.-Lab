import 'package:flutter/material.dart';

import 'ui/editor_page.dart';

void main() => runApp(const DFaceStudioApp());

/// Colori del marchio Dom Studio.
class Brand {
  static const blue = Color(0xFF1D3A8A);
  static const orange = Color(0xFFF28C38);
  static const paper = Color(0xFFFFF8F0);
  static const ink = Color(0xFF14213D);
}

class DFaceStudioApp extends StatelessWidget {
  const DFaceStudioApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(seedColor: Brand.blue, brightness: Brightness.dark)
        .copyWith(primary: const Color(0xFF8FB0FF), secondary: Brand.orange);
    return MaterialApp(
      title: 'D. Face Studio',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF0B0F1A),
      ),
      home: const EditorPage(),
    );
  }
}
