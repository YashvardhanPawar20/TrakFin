import 'package:flutter/material.dart';
import '../screens/home_screen.dart';
import '../screens/dashboard_screen.dart';
import '../screens/settings_screen.dart';
import '../theme/app_theme.dart';

class MainLayout extends StatefulWidget {
  const MainLayout({super.key});

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  int _selectedIndex = 0;
  
  final List<Widget> _screens = [
    const HomeScreen(),
    const DashboardScreen(),
    const SettingsScreen(),
  ];
  
  final List<String> _titles = [
    "TrakFin Capture",
    "Analysis",
    "Settings",
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
    Navigator.pop(context); // Close Drawer
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_selectedIndex]),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
      ),
      drawer: Drawer(
        backgroundColor: const Color(0xFF1E1E1E),
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(
                color: Theme.of(context).primaryColor,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  const Icon(Icons.mic_none_outlined, color: Colors.white, size: 48),
                  const SizedBox(height: 10),
                  Text(
                    'TrakFin',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: Icon(Icons.home, color: _selectedIndex == 0 ? TrakFinTheme.accentColor : Colors.grey),
              title: Text('Capture', style: TextStyle(color: _selectedIndex == 0 ? TrakFinTheme.accentColor : Colors.white)),
              onTap: () => _onItemTapped(0),
            ),
            ListTile(
              leading: Icon(Icons.bar_chart, color: _selectedIndex == 1 ? TrakFinTheme.accentColor : Colors.grey),
              title: Text('Dashboard', style: TextStyle(color: _selectedIndex == 1 ? TrakFinTheme.accentColor : Colors.white)),
              onTap: () => _onItemTapped(1),
            ),
            const Divider(color: Colors.grey),
            ListTile(
              leading: Icon(Icons.settings, color: _selectedIndex == 2 ? TrakFinTheme.accentColor : Colors.grey),
              title: Text('Settings', style: TextStyle(color: _selectedIndex == 2 ? TrakFinTheme.accentColor : Colors.white)),
              onTap: () => _onItemTapped(2),
            ),
          ],
        ),
      ),
      body: _screens[_selectedIndex],
    );
  }
}
