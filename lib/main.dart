import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'auth_screens.dart';
import 'core.dart';
import 'firebase_options.dart'; // gerado por `flutterfire configure`
import 'my_screens.dart';
import 'rides_screens.dart';
import 'settings_screens.dart';
import 'social_screens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const UniGoApp());
}

class UniGoApp extends StatelessWidget {
  const UniGoApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'UniGo',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        home: const AuthGate(),
      );
}

/// Só entra no app quem está autenticado e com e-mail institucional verificado (RF02, RF03).
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (c, s) {
          if (s.connectionState == ConnectionState.waiting) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          final u = s.data;
          return (u != null && u.emailVerified) ? const HomeShell() : const LoginScreen();
        },
      );
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _i = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: _i, children: const [RidesScreen(), MyRidesScreen(), NotificationsScreen(), SettingsScreen()]),
        bottomNavigationBar: StreamBuilder<Snap>(
          stream: Api.myNotifications(),
          builder: (c, s) {
            final n = s.data?.docs.where((d) => d.data()['lida'] != true).length ?? 0;
            Widget sino(IconData i) => Badge(isLabelVisible: n > 0, label: Text('$n'), child: Icon(i));
            return NavigationBar(
              selectedIndex: _i,
              onDestinationSelected: (v) => setState(() => _i = v),
              destinations: [
                const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Caronas'),
                const NavigationDestination(icon: Icon(Icons.directions_car_outlined), selectedIcon: Icon(Icons.directions_car), label: 'Minhas caronas'),
                NavigationDestination(icon: sino(Icons.notifications_outlined), selectedIcon: sino(Icons.notifications), label: 'Avisos'),
                const NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Ajustes'),
              ],
            );
          },
        ),
      );
}
