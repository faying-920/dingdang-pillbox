import 'package:flutter/material.dart';

import 'pages/main_shell.dart';
import 'services/notification_service.dart';
import 'services/preference_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await PreferenceService.instance.load();
  await NotificationService.instance.init();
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
      // 监听大字模式开关，给整棵界面注入字号缩放比例。
      builder: (context, child) {
        return ValueListenableBuilder<bool>(
          valueListenable: PreferenceService.instance.largeFont,
          builder: (context, largeFont, _) {
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(
                  PreferenceService.instance.textScaleFactor,
                ),
              ),
              child: child!,
            );
          },
        );
      },
      home: const MainShell(),
    );
  }
}
