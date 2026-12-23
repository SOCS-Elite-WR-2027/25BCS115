import 'package:flutter/material.dart';

import 'core/config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'screens/dashboard_screen.dart';
import 'screens/history_screen.dart';
import 'screens/reports_screen.dart';
import 'screens/results_screen.dart';
import 'screens/scanner_screen.dart';
import 'screens/settings_screen.dart';
import 'state/app_controller.dart';
import 'widgets/common_widgets.dart';

class AccessAuditApp extends StatefulWidget {
  final AppController? controller;

  const AccessAuditApp({super.key, this.controller});

  @override
  State<AccessAuditApp> createState() => _AccessAuditAppState();
}

class _AccessAuditAppState extends State<AccessAuditApp> {
  late final AppController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? AppController();
    _controller.init();
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        return MaterialApp(
          title: AppConfig.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: _controller.themeMode,
          home: _AppShell(controller: _controller),
        );
      },
    );
  }
}

class _NavItem {
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  const _NavItem(this.label, this.icon, this.selectedIcon);
}

const _navItems = [
  _NavItem('Dashboard', Icons.dashboard_outlined, Icons.dashboard_rounded),
  _NavItem('Scan', Icons.radar_outlined, Icons.radar_rounded),
  _NavItem('Results', Icons.assessment_outlined, Icons.assessment_rounded),
  _NavItem('History', Icons.history_outlined, Icons.history_rounded),
  _NavItem('Reports', Icons.description_outlined, Icons.description_rounded),
  _NavItem('Settings', Icons.settings_outlined, Icons.settings_rounded),
];

class _AppShell extends StatelessWidget {
  final AppController controller;

  const _AppShell({required this.controller});

  Widget _buildPage(int index) {
    switch (index) {
      case 0:
        return DashboardScreen(controller: controller);
      case 1:
        return ScannerScreen(controller: controller);
      case 2:
        return ResultsScreen(controller: controller);
      case 3:
        return HistoryScreen(controller: controller);
      case 4:
        return ReportsScreen(controller: controller);
      default:
        return SettingsScreen(controller: controller);
    }
  }

  @override
  Widget build(BuildContext context) {
    final index = controller.selectedNavIndex;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isTablet = constraints.maxWidth >= 600 && constraints.maxWidth < 1024;
        final isDesktop = constraints.maxWidth >= 1024;

        final appBar = AppBar(
          title: const AccessAuditLogo(size: 30, showText: true),
          actions: [
            IconButton(
              tooltip: dark ? 'Switch to light theme' : 'Switch to dark theme',
              onPressed: () => controller.setThemeMode(
                dark ? ThemeMode.light : ThemeMode.dark,
              ),
              icon: Icon(
                dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              ),
            ),
            const SizedBox(width: 6),
          ],
        );

        final content = Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: _buildPage(index),
          ),
        );

        if (isDesktop || isTablet) {
          return Scaffold(
            appBar: appBar,
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: index,
                  extended: isDesktop,
                  onDestinationSelected: controller.selectNav,
                  destinations: _navItems
                      .map(
                        (item) => NavigationRailDestination(
                          icon: Icon(item.icon),
                          selectedIcon: Icon(item.selectedIcon),
                          label: Text(item.label),
                        ),
                      )
                      .toList(),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: content),
              ],
            ),
          );
        }

        // Mobile phone bottom navigation (compact labels, accessible touch targets)
        return Scaffold(
          appBar: appBar,
          body: content,
          bottomNavigationBar: NavigationBar(
            selectedIndex: index,
            labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
            onDestinationSelected: controller.selectNav,
            destinations: _navItems
                .map(
                  (item) => NavigationDestination(
                    icon: Icon(item.icon),
                    selectedIcon: Icon(item.selectedIcon),
                    label: item.label,
                  ),
                )
                .toList(),
          ),
        );
      },
    );
  }
}
