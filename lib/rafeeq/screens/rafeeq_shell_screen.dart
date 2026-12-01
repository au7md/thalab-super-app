import 'package:flutter/material.dart';
import '../widgets/rafeeq_theme.dart';
import 'rafeeq_home_screen.dart';
import 'quran_hub_screen.dart';
import 'adhkar_tasbih_hub_screen.dart';
import '../ramadan/ramadan_hub_screen.dart';

class RafeeqShellScreen extends StatefulWidget {
  const RafeeqShellScreen({super.key});

  @override
  State<RafeeqShellScreen> createState() => _RafeeqShellScreenState();
}

class _RafeeqShellScreenState extends State<RafeeqShellScreen> {
  int _currentIndex = 0;

  final List<Widget> _pages = const [
    RafeeqHomeScreen(),
    QuranHubScreen(),
    AdhkarTasbihHubScreen(),
    RamadanHubScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: IndexedStack(
          index: _currentIndex,
          children: _pages,
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (index) => setState(() => _currentIndex = index),
          backgroundColor: Colors.white,
          elevation: 8,
          indicatorColor: RafeeqTheme.primaryAmber.withOpacity(0.15),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.mosque_outlined),
              selectedIcon: Icon(Icons.mosque, color: RafeeqTheme.primaryAmber),
              label: 'الرئيسية',
            ),
            NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book, color: RafeeqTheme.primaryAmber),
              label: 'المصحف',
            ),
            NavigationDestination(
              icon: Icon(Icons.fingerprint_outlined),
              selectedIcon: Icon(Icons.fingerprint, color: RafeeqTheme.primaryAmber),
              label: 'الأذكار والسبحة',
            ),
            NavigationDestination(
              icon: Icon(Icons.nights_stay_outlined),
              selectedIcon: Icon(Icons.nights_stay, color: RafeeqTheme.ramadanGold),
              label: 'ركن رمضان',
            ),
          ],
        ),
      ),
    );
  }
}
