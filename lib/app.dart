import 'dart:async';

import 'package:flutter/material.dart';

import 'core/auth_client.dart';
import 'core/auth_controller.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';

const ink = Color(0xFF173C48);
const teal = Color(0xFF176F70);
const canvas = Color(0xFFF6F7F3);

class TemiApp extends StatefulWidget {
  const TemiApp({super.key, this.controller});
  final AuthController? controller;
  @override
  State<TemiApp> createState() => _TemiAppState();
}

class _TemiAppState extends State<TemiApp> {
  late final AuthController auth;
  @override
  void initState() {
    super.initState();
    auth =
        widget.controller ??
        AuthController(client: AuthClient(), store: SecureSessionStore());
    unawaited(auth.restore());
  }

  @override
  void dispose() {
    auth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Temi Care',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: teal,
        primary: teal,
        surface: canvas,
      ),
      scaffoldBackgroundColor: canvas,
      textTheme: ThemeData.light().textTheme.apply(
        bodyColor: ink,
        displayColor: ink,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFD9E1DC)),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 18,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
    ),
    home: AnimatedBuilder(
      animation: auth,
      builder: (context, _) {
        if (auth.initializing) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (auth.user == null) return LoginScreen(auth: auth);
        return HomeScreen(
          key: ValueKey(auth.user!.id),
          auth: auth,
          enableLiveUpdates: widget.controller == null,
        );
      },
    ),
  );
}

class ErrorNotice extends StatelessWidget {
  const ErrorNotice(this.message, {super.key});
  final String message;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFEDE8),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        message,
        style: const TextStyle(color: Color(0xFF913B2E), height: 1.5),
      ),
    ),
  );
}
