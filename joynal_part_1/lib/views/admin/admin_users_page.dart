import 'package:flutter/material.dart';
import '../../services/admin_service.dart';

class AdminUsersPage extends StatefulWidget {
  const AdminUsersPage({super.key});

  @override
  State<AdminUsersPage> createState() => _AdminUsersPageState();
}

class _AdminUsersPageState extends State<AdminUsersPage> {
  final AdminService _adminService = AdminService();
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'MANAGE USERS',
          style: TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              onChanged: (v) => setState(() => _searchQuery = v.toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Search users by email or name...',
                prefixIcon: const Icon(Icons.search, color: Colors.black54),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),

          // Users list
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: _adminService.getAllUsers(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Text('Error loading users: ${snapshot.error}'),
                  );
                }

                final allUsers = snapshot.data ?? [];
                final filteredUsers = allUsers
                    .where((u) =>
                        ((u['email'] as String?) ?? '').toLowerCase().contains(_searchQuery) ||
                        ((u['name'] as String?) ?? '').toLowerCase().contains(_searchQuery))
                    .toList();

                if (filteredUsers.isEmpty) {
                  return Center(
                    child: Text(
                      _searchQuery.isEmpty ? 'No users found.' : 'No users match your search.',
                      style: const TextStyle(color: Colors.black54),
                    ),
                  );
                }

                return ListView.builder(
                  itemCount: filteredUsers.length,
                  itemBuilder: (context, index) {
                    final user = filteredUsers[index];
                    return _UserTile(
                      uid: user['uid'] as String,
                      email: user['email'] as String? ?? 'Unknown',
                      name: user['name'] as String? ?? 'Unknown',
                      isAdmin: user['isAdmin'] as bool? ?? false,
                      isBanned: user['isBanned'] as bool? ?? false,
                      onAdminToggle: (isAdmin) async {
                        try {
                          await _adminService.setAdminRole(user['uid'] as String, isAdmin);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  isAdmin ? 'Admin role granted' : 'Admin role removed',
                                ),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Error: $e'),
                                backgroundColor: Colors.red,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        }
                      },
                      onBanToggle: (isBanned) async {
                        try {
                          await _adminService.setBanStatus(user['uid'] as String, isBanned);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  isBanned ? 'User banned' : 'User unbanned',
                                ),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Error: $e'),
                                backgroundColor: Colors.red,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        }
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _UserTile extends StatefulWidget {
  final String uid;
  final String email;
  final String name;
  final bool isAdmin;
  final bool isBanned;
  final Function(bool) onAdminToggle;
  final Function(bool) onBanToggle;

  const _UserTile({
    required this.uid,
    required this.email,
    required this.name,
    required this.isAdmin,
    required this.isBanned,
    required this.onAdminToggle,
    required this.onBanToggle,
  });

  @override
  State<_UserTile> createState() => _UserTileState();
}

class _UserTileState extends State<_UserTile> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: widget.isBanned ? Colors.red.shade200 : Colors.grey.shade200,
          width: 1,
        ),
        color: widget.isBanned ? Colors.red.shade50 : Colors.white,
      ),
      child: Column(
        children: [
          // User header
          ListTile(
            onTap: () => setState(() => _isExpanded = !_isExpanded),
            title: Text(
              widget.name,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: widget.isBanned ? Colors.red : Colors.black87,
                decoration: widget.isBanned ? TextDecoration.lineThrough : null,
              ),
            ),
            subtitle: Text(
              widget.email,
              style: TextStyle(
                color: widget.isBanned ? Colors.red : Colors.black54,
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.isAdmin)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      color: const Color(0xFFFF6D2E),
                    ),
                    child: const Text(
                      'Admin',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                Icon(
                  _isExpanded ? Icons.expand_less : Icons.expand_more,
                  color: Colors.black54,
                ),
              ],
            ),
          ),

          // Expanded details
          if (_isExpanded) ...[
            const Divider(height: 1, thickness: 1, color: Color(0xFFEEEEEE)),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Admin toggle
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Admin Role',
                        style: TextStyle(fontWeight: FontWeight.w600, color: Colors.black87),
                      ),
                      Switch(
                        value: widget.isAdmin,
                        onChanged: widget.onAdminToggle,
                        activeColor: const Color(0xFFFF6D2E),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Ban toggle
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Ban Account',
                        style: TextStyle(fontWeight: FontWeight.w600, color: Colors.black87),
                      ),
                      Switch(
                        value: widget.isBanned,
                        onChanged: widget.onBanToggle,
                        activeColor: Colors.red,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // User ID
                  Text(
                    'UID: ${widget.uid}',
                    style: const TextStyle(
                      fontSize: 10,
                      color: Colors.black38,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
