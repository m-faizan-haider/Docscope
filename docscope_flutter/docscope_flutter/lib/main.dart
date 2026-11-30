import 'package:flutter/material.dart';
import 'services/api_service.dart';
import 'widgets/theme.dart';
import 'screens/login_screen.dart';
import 'screens/employee_shell.dart';
import 'screens/admin_shell.dart';
import 'screens/owner_shell.dart';

void main() {
  runApp(const DocScopeApp());
}

class DocScopeApp extends StatelessWidget {
  const DocScopeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DocScope',
      debugShowCheckedModeBanner: false,
      theme: DS.theme,
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  Future<void> _checkSession() async {
    try {
      await ApiService.loadSession().timeout(const Duration(seconds: 4));
    } catch (_) {
      // Fall through to LoginScreen if stored session prefs fail to load.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (!ApiService.isLoggedIn) {
      return LoginScreen(onLogin: () => setState(() {}));
    }

    if (ApiService.isOwner) {
      return OwnerShell(onLogout: () => setState(() {}));
    }

    if (ApiService.isAdmin) {
      return AdminShell(onLogout: () => setState(() {}));
    }

    return EmployeeShell(onLogout: () => setState(() {}));
  }
}

