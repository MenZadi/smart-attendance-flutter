import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'activity_page.dart';
import 'home_page.dart';
import 'profile_page.dart';
import 'recap_page.dart';

/// Kerangka setelah login: empat tab dengan navigasi di bawah.
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.user, required this.onLogout});

  final Map<String, dynamic> user;
  final VoidCallback onLogout;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;
  int _version = 0; // naik setiap ada absen baru, agar Rekap ikut dimuat ulang

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: IndexedStack(
          index: _index,
          children: [
            HomePage(
              user: widget.user,
              onSeeRecap: () => setState(() => _index = 1),
              onChanged: () => setState(() => _version++),
            ),
            RecapPage(refreshKey: _version),
            ActivityPage(user: widget.user),
            ProfilePage(user: widget.user, onLogout: widget.onLogout),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Beranda',
            ),
            NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month),
              label: 'Rekap',
            ),
            NavigationDestination(
              icon: Icon(Icons.assignment_outlined),
              selectedIcon: Icon(Icons.assignment),
              label: 'Kegiatan',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profil',
            ),
          ],
        ),
      ),
    );
  }
}