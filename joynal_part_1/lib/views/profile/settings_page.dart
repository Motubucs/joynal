import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/theme_provider.dart';
import '../../services/auth_service.dart';
import '../admin/admin_dashboard.dart';
import '../../models/user_model.dart';

class SettingsPage extends StatelessWidget {
  final UserModel? userProfile;

  const SettingsPage({super.key, this.userProfile});

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final theme = Theme.of(context);
    final isDark = themeProvider.isDarkMode;

    return Scaffold(
      appBar: AppBar(
        title: const Text('SETTINGS'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text(
            'App Settings',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 16),
          ListTile(
            leading: Icon(
              isDark ? Icons.dark_mode : Icons.light_mode,
              color: theme.colorScheme.primary,
            ),
            title: const Text('Dark Mode'),
            trailing: Switch(
              value: isDark,
              activeColor: theme.colorScheme.primary,
              onChanged: (val) {
                themeProvider.toggleTheme();
              },
            ),
          ),
          const Divider(height: 32),
          const Text(
            'Account',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 16),
          if (userProfile?.isAdmin == true)
            ListTile(
              leading: Icon(Icons.admin_panel_settings, color: theme.colorScheme.primary),
              title: const Text('Admin Dashboard'),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AdminDashboard()),
                );
              },
            ),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.redAccent),
            title: const Text('Sign Out', style: TextStyle(color: Colors.redAccent)),
            onTap: () async {
              await AuthService().signOut();
              // After signout, auth_wrapper handles navigation back to login
              if (context.mounted) {
                Navigator.of(context).popUntil((route) => route.isFirst);
              }
            },
          ),
        ],
      ),
    );
  }
}
