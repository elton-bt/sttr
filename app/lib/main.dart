import 'package:flutter/material.dart';
import 'app_shell.dart';

void main() {
  runApp(const PingPongBotApp());
}

class PingPongBotApp extends StatelessWidget {
  const PingPongBotApp({super.key});

  @override
  Widget build(BuildContext context) {
    const defaultBtnBg = Color(0xFF24344d);
    const defaultBtnFg = Colors.white;

    return MaterialApp(
      title: 'STTRobot',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF17c3b2),
          secondary: Color(0xFFff9f1c),
          surface: Color(0xFF0f1624),
          onPrimary: Colors.black,
          onSecondary: Colors.black,
        ),
        scaffoldBackgroundColor: const Color(0xFF0b1020),
        textTheme: const TextTheme(
          displaySmall: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: 0.4),
          headlineSmall: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: 0.3),
          bodyMedium: TextStyle(fontSize: 14, letterSpacing: 0.25),
        ),

        cardTheme: CardThemeData(
          color: const Color(0xFF11182a),
          elevation: 6,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),

        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: defaultBtnBg,
            foregroundColor: defaultBtnFg,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ),
      home: const AppShell(),
    );
  }
}
