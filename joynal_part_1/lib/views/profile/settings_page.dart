import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/theme_provider.dart';
import '../../services/ai_provider.dart';
import '../../services/auth_service.dart';
import '../admin/admin_dashboard.dart';
import '../../models/user_model.dart';

class SettingsPage extends StatelessWidget {
  final UserModel? userProfile;

  const SettingsPage({super.key, this.userProfile});

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final aiProvider = Provider.of<AIProvider>(context);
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
          ListTile(
            leading: Icon(Icons.smart_toy, color: theme.colorScheme.primary),
            title: const Text('JOY AI Assistant'),
            subtitle: const Text('Enable or disable the AI helper button'),
            trailing: Switch(
              value: aiProvider.aiEnabled,
              activeColor: theme.colorScheme.primary,
              onChanged: (val) => aiProvider.setAIEnabled(val),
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
          ListTile(
            leading: Icon(Icons.person, color: theme.colorScheme.primary),
            title: const Text('Account Info'),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => AccountInfoPage(userProfile: userProfile)),
              );
            },
          ),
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

class AccountInfoPage extends StatelessWidget {
  final UserModel? userProfile;

  const AccountInfoPage({super.key, this.userProfile});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      appBar: AppBar(title: const Text('ACCOUNT INFO')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            if (userProfile?.profileImageUrl != null && userProfile!.profileImageUrl.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.network(
                  userProfile!.profileImageUrl,
                  width: 150,
                  height: 150,
                  fit: BoxFit.cover,
                ),
              )
            else
              Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: Text(
                    userProfile?.name.isNotEmpty == true ? userProfile!.name[0].toUpperCase() : 'J',
                    style: TextStyle(fontSize: 60, fontWeight: FontWeight.bold, color: theme.colorScheme.primary),
                  ),
                ),
              ),
            const SizedBox(height: 24),
            Text(
              userProfile?.name ?? 'Unknown User',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              userProfile?.email ?? 'No email available',
              style: TextStyle(fontSize: 16, color: theme.colorScheme.onSurface.withOpacity(0.6)),
            ),
            const SizedBox(height: 32),
            _buildInfoRow('Account Created', userProfile?.createdAt?.toLocal().toString().split(' ')[0] ?? 'Unknown', theme),
            const Divider(height: 32),
            _buildInfoRow('Followers', '${userProfile?.followersCount ?? 0}', theme),
            const Divider(height: 32),
            _buildInfoRow('Following', '${userProfile?.followingCount ?? 0}', theme),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, ThemeData theme) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
        Text(value, style: TextStyle(fontSize: 16, color: theme.colorScheme.onSurface.withOpacity(0.7))),
      ],
    );
  }
}
