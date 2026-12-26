import 'package:flutter/material.dart';

import '../widgets_auth_gate.dart';
import 'club_screen.dart';
import 'offers_screen.dart';
import 'profile_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      const OffersScreen(),
      AuthGate(builder: (_) => const ClubScreen()),
      const ProfileScreen(),
    ];
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const Row(children: [
          CircleAvatar(backgroundColor: Color(0xFF087A45), child: Icon(Icons.sports_soccer, color: Colors.white)),
          SizedBox(width: 10),
          Expanded(child: Text('FUSSBALL-BÖRSE\nDEUTSCHLAND', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, height: 1.05, letterSpacing: .35))),
        ]),
      ),
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (v) => setState(() => _tab = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.search), label: 'Spielgesuche'),
          NavigationDestination(icon: Icon(Icons.shield_outlined), selectedIcon: Icon(Icons.shield), label: 'Mein Verein'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profil'),
        ],
      ),
    );
  }
}
