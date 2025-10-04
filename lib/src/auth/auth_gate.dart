// lib/src/auth/auth_gate.dart
import 'dart:html' as html; // ok on web; remove if you target mobile too
import 'package:flutter/material.dart';
import 'package:get_storage/get_storage.dart';

import '../pages/login_page.dart';
import '../app_shell.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _box = GetStorage();
  late bool _loggedIn;
  VoidCallback? _unsubscribe;

  @override
  void initState() {
    super.initState();
    _loggedIn = _readToken() != null;

    // React to token changes (when login/logout occurs)
    _unsubscribe = _box.listenKey('jwt', (value) {
      final hasToken = (value is String) && value.isNotEmpty;
      if (hasToken != _loggedIn && mounted) {
        setState(() => _loggedIn = hasToken);
      }
    });
  }

  String? _readToken() {
    // Prefer GetStorage, but fall back to browser localStorage if used elsewhere
    final fromBox = _box.read('jwt');
    if (fromBox is String && fromBox.isNotEmpty) return fromBox;
    final fromWeb = html.window.localStorage['jwt'];
    return (fromWeb != null && fromWeb.isNotEmpty) ? fromWeb : null;
  }

  @override
  void dispose() {
    // get_storage returns a function to cancel; guard for null
    _unsubscribe?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _loggedIn ? const AppShell() : const LoginPage();
  }
}
