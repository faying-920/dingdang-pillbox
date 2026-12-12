import 'package:flutter/material.dart';

import 'pages/main_shell.dart';

void main() {
  runApp(const DingdangApp());
}

class DingdangApp extends StatelessWidget {
  const DingdangApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '叮当药匣',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF5B8DD9),
        ),
        scaffoldBackgroundColor: const Color(0xFFF7F4EE),
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
        ),
        useMaterial3: true,
      ),
      home: const MainShell(),
    );
  }
}
