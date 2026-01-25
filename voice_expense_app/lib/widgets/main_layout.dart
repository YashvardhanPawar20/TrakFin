import 'package:flutter/material.dart';
import '../screens/home_screen.dart';
import '../screens/dashboard_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/budget_screen.dart';
import '../screens/notifications_screen.dart';
import '../screens/calendar_screen.dart';
import '../services/preferences_service.dart';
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
    const BudgetScreen(),
    const NotificationsScreen(),
    const CalendarScreen(),
    const SettingsScreen(),
  ];
  
  final List<String> _titles = [
    "TrakFin Home",
    "Spend Analysis",
    "Budget & Balance",
    "Notifications",
    "Calendar",
    "Settings",
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
    Navigator.pop(context); // Close Drawer
  }

  void _showThemeDialog() {
    final prefs = PreferencesService();
    
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: TrakFinTheme.getSurface(context),
        title: Text(
          'Choose Theme',
          style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildThemeOption(
              icon: Icons.phone_android,
              title: 'System Default',
              mode: AppThemeMode.system,
              currentMode: prefs.themeMode,
            ),
            _buildThemeOption(
              icon: Icons.dark_mode,
              title: 'Dark Mode',
              mode: AppThemeMode.dark,
              currentMode: prefs.themeMode,
            ),
            _buildThemeOption(
              icon: Icons.light_mode,
              title: 'Light Mode',
              mode: AppThemeMode.light,
              currentMode: prefs.themeMode,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThemeOption({
    required IconData icon,
    required String title,
    required AppThemeMode mode,
    required AppThemeMode currentMode,
  }) {
    final isSelected = mode == currentMode;
    
    return ListTile(
      leading: Icon(
        icon,
        color: isSelected ? TrakFinTheme.getAccentColor(context) : TrakFinTheme.getTextSecondary(context),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: isSelected ? TrakFinTheme.getAccentColor(context) : TrakFinTheme.getTextPrimary(context),
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      trailing: isSelected
          ? Icon(Icons.check_circle, color: TrakFinTheme.getAccentColor(context))
          : null,
      onTap: () async {
        await PreferencesService().setThemeMode(mode);
        Navigator.pop(context);
        Navigator.pop(context); // Close drawer too
        setState(() {});
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = TrakFinTheme.isDarkMode(context);
    
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_selectedIndex]),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
      ),
      drawer: Drawer(
        backgroundColor: TrakFinTheme.getSurface(context),
        child: Column(
          children: [
            // Header
            DrawerHeader(
              decoration: BoxDecoration(
                gradient: TrakFinTheme.getPrimaryGradient(context),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Icon(
                    Icons.mic_none_outlined, 
                    color: isDark ? Colors.black : Colors.white, 
                    size: 48,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'TrakFin',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: isDark ? Colors.black : Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            
            // Main Menu Items
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _buildDrawerItem(
                    icon: Icons.home,
                    title: 'Home',
                    index: 0,
                  ),
                  _buildDrawerItem(
                    icon: Icons.pie_chart,
                    title: 'Spend Analysis',
                    index: 1,
                  ),
                  _buildDrawerItem(
                    icon: Icons.account_balance_wallet,
                    title: 'Budget & Balance',
                    index: 2,
                  ),
                  _buildDrawerItem(
                    icon: Icons.notifications_outlined,
                    title: 'Notification Manager',
                    index: 3,
                  ),
                  _buildDrawerItem(
                    icon: Icons.calendar_month,
                    title: 'Calendar',
                    index: 4,
                  ),
                  // Theme Selection
                  ListTile(
                    leading: Icon(Icons.palette, color: TrakFinTheme.getTextSecondary(context)),
                    title: Text(
                      'Theme',
                      style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
                    ),
                    trailing: Text(
                      _getThemeName(PreferencesService().themeMode),
                      style: TextStyle(
                        color: TrakFinTheme.getTextSecondary(context),
                        fontSize: 12,
                      ),
                    ),
                    onTap: _showThemeDialog,
                  ),
                ],
              ),
            ),
            
            // Footer - Settings
            Divider(color: TrakFinTheme.getTextSecondary(context).withValues(alpha: 0.3), height: 1),
            _buildDrawerItem(
              icon: Icons.settings,
              title: 'Settings',
              index: 5,
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
      body: _screens[_selectedIndex],
    );
  }

  String _getThemeName(AppThemeMode mode) {
    switch (mode) {
      case AppThemeMode.dark:
        return 'Dark';
      case AppThemeMode.light:
        return 'Light';
      default:
        return 'System';
    }
  }

  Widget _buildDrawerItem({
    required IconData icon,
    required String title,
    required int index,
  }) {
    final isSelected = _selectedIndex == index;
    
    return ListTile(
      leading: Icon(
        icon,
        color: isSelected ? TrakFinTheme.getAccentColor(context) : TrakFinTheme.getTextSecondary(context),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: isSelected ? TrakFinTheme.getAccentColor(context) : TrakFinTheme.getTextPrimary(context),
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
      selected: isSelected,
      onTap: () => _onItemTapped(index),
    );
  }
}
