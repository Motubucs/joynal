import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../controllers/profile_controller.dart';
import '../../controllers/journal_controller.dart';
import '../../controllers/showcase_controller.dart';
import '../../models/user_model.dart';
import '../../models/showcase_thumbnail_model.dart';
import '../../services/auth_service.dart';
import '../showcase/widgets/journal_view_dialog.dart';
import 'settings_page.dart';

class ProfilePage extends StatefulWidget {
  final bool showWelcome;
  final String? targetUid; // If null, show current user's profile
  final String? placeholderName;
  final String? placeholderAvatarUrl;

  const ProfilePage({
    super.key, 
    this.showWelcome = false,
    this.targetUid,
    this.placeholderName,
    this.placeholderAvatarUrl,
  });

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  static bool _hasShownWelcomeThisSession = false;
  final ProfileController _controller = ProfileController();
  final JournalController _journalController = JournalController();
  final ShowcaseController _showcaseController = ShowcaseController();
  
  bool _isOwner = true;
  String? _profileUid;
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _bioController = TextEditingController();

  String _selectedAccentHex = 'FFFF6D2E';
  String _profileImageUrl = '';
  bool _isSaving = false;
  bool _loaded = false;

  // Predefined accent color palette
  final List<Map<String, dynamic>> _colorOptions = [
    {'label': 'Orange', 'hex': 'FFFF6D2E'},
    {'label': 'Cyan', 'hex': 'FF5CE1E6'},
    {'label': 'Rose', 'hex': 'FFFF5C8A'},
    {'label': 'Amber', 'hex': 'FFFFB347'},
    {'label': 'Mint', 'hex': 'FF4ECDC4'},
    {'label': 'Sky', 'hex': 'FF4DB8FF'},
    {'label': 'Coral', 'hex': 'FFFF6B6B'},
    {'label': 'Lime', 'hex': 'FFA8E063'},
  ];

  Color _hexToColor(String hex) {
    return Color(int.parse(hex, radix: 16));
  }

  void _loadProfile(UserModel profile) {
    if (!_loaded) {
      _nameController.text = profile.name;
      _bioController.text = profile.bio;
      _selectedAccentHex = profile.accentColorHex.isNotEmpty 
          ? profile.accentColorHex 
          : 'FFFF6D2E';
      _profileImageUrl = profile.profileImageUrl;
      _loaded = true;
    }
  }

  Future<void> _pickProfileImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, maxWidth: 512, maxHeight: 512);
    if (picked == null) return;
    setState(() => _isSaving = true);
    try {
      final url = await _controller.uploadProfilePicture(File(picked.path));
      setState(() => _profileImageUrl = url);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile picture updated!'), behavior: SnackBarBehavior.floating),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to upload picture.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Username cannot be empty.')));
      return;
    }
    
    setState(() => _isSaving = true);
    try {
      final isTaken = await _controller.isUsernameTaken(name);
      if (isTaken) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Username is already taken.')));
          setState(() => _isSaving = false);
        }
        return;
      }

      await _controller.updateProfile(
        name: name,
        bio: _bioController.text.trim(),
        accentColorHex: _selectedAccentHex,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Profile saved!'),
            backgroundColor: _hexToColor(_selectedAccentHex),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to save profile.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _profileUid = widget.targetUid ?? AuthService().currentUser?.uid;
    _isOwner = _profileUid == AuthService().currentUser?.uid;

    if (widget.showWelcome && _isOwner && !_hasShownWelcomeThisSession) {
      // Welcome message moved to StreamBuilder to capture correct color
    }
  }

  void _showWelcomeMessage(String hex) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Welcome back!', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        behavior: SnackBarBehavior.floating,
        backgroundColor: _hexToColor(hex),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UserModel>(
      stream: _controller.getUserProfile(_profileUid),
      builder: (context, snapshot) {
        if (snapshot.hasData && widget.showWelcome && _isOwner && !_hasShownWelcomeThisSession) {
          _hasShownWelcomeThisSession = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _showWelcomeMessage(snapshot.data!.accentColorHex);
          });
        }
        if (!snapshot.hasData) {
          if (widget.placeholderName != null || widget.placeholderAvatarUrl != null) {
            final dummyProfile = UserModel(
              uid: widget.targetUid ?? '',
              email: '',
              name: widget.placeholderName ?? 'Loading...',
              bio: '',
              accentColorHex: 'FFFF6D2E',
              profileImageUrl: widget.placeholderAvatarUrl ?? '',
            );
            return _buildProfileView(dummyProfile, Theme.of(context), true);
          }
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        
        final profile = snapshot.data!;
        final theme = Theme.of(context);
        return _buildProfileView(profile, theme, false);
      },
    );
  }

  Widget _buildProfileView(UserModel profile, ThemeData theme, bool isLoading) {
    if (!isLoading) _loadProfile(profile);

    final accentColor = _hexToColor(isLoading ? 'FF6D2E' : _selectedAccentHex);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
          body: RefreshIndicator(
          onRefresh: () async {
            // Re-trigger load by causing a small state change or just delay
            setState(() {});
            await Future.delayed(const Duration(milliseconds: 500));
          },
          child: CustomScrollView(
            slivers: [
              // Collapsible header with accent color gradient
              SliverAppBar(
                expandedHeight: 280,
                pinned: true,
                backgroundColor: theme.scaffoldBackgroundColor,
                elevation: 0,
                leading: widget.targetUid != null ? const BackButton(color: Colors.white) : null,
                actions: [
                  if (_isOwner)
                    IconButton(
                      icon: const Icon(Icons.settings, color: Colors.white),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => SettingsPage(userProfile: profile),
                          ),
                        );
                      },
                    ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [accentColor, accentColor.withOpacity(0.6)],
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 40),
                        _buildProfileAvatar(accentColor),
                        const SizedBox(height: 12),
                        Text(
                          profile.name.isNotEmpty ? profile.name : 'Unknown User',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (profile.bio.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 8),
                            child: Text(
                              profile.bio,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.9),
                                fontSize: 14,
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),
                        _buildStats(profile),
                        if (isLoading) const Padding(
                          padding: EdgeInsets.all(16.0),
                          child: CircularProgressIndicator(color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Action Buttons (Follow/Edit)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  child: _isOwner 
                      ? _buildEditButton(accentColor)
                      : _buildSocialButtons(accentColor, profile),
                ),
              ),

              // Showcase Grid Header
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                  child: Row(
                    children: [
                      Icon(Icons.grid_view_rounded, size: 18, color: theme.colorScheme.onSurface.withOpacity(0.6)),
                      const SizedBox(width: 8),
                      Text(
                        _isOwner ? 'MY SHOWCASE' : '${profile.name.split(' ')[0].toUpperCase()}\'S SHOWCASE',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.onSurface.withOpacity(0.6),
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Journal Grid
              StreamBuilder<List<ShowcaseThumbnail>>(
                stream: _controller.getUserPublicJournals(_profileUid!),
                builder: (context, thumbSnapshot) {
                  if (thumbSnapshot.connectionState == ConnectionState.waiting) {
                    return const SliverToBoxAdapter(child: Center(child: Padding(
                      padding: EdgeInsets.all(40.0),
                      child: CircularProgressIndicator(),
                    )));
                  }
                  
                  final thumbnails = thumbSnapshot.data ?? [];
                  
                  if (thumbnails.isEmpty) {
                    return SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(60.0),
                        child: Column(
                          children: [
                            Icon(Icons.collections_outlined, size: 48, color: theme.colorScheme.onSurface.withOpacity(0.2)),
                            const SizedBox(height: 16),
                            Text(
                              'No public journals yet',
                              style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.4)),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    sliver: SliverGrid(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 0.8,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final thumb = thumbnails[index];
                          return _buildJournalThumbnail(thumb, accentColor);
                        },
                        childCount: thumbnails.length,
                      ),
                    ),
                  );
                },
              ),
              
              const SliverToBoxAdapter(child: SizedBox(height: 100)),
            ],
          ),
        ),
      );
  }

  Widget _buildProfileAvatar(Color accentColor) {
    return Stack(
      children: [
        _profileImageUrl.isNotEmpty
            ? CircleAvatar(
                radius: 50,
                backgroundImage: CachedNetworkImageProvider(_profileImageUrl),
                backgroundColor: Colors.white.withOpacity(0.3),
              )
            : CircleAvatar(
                radius: 50,
                backgroundColor: Colors.white.withOpacity(0.3),
                child: Text(
                  _nameController.text.isNotEmpty
                      ? _nameController.text[0].toUpperCase()
                      : 'J',
                  style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
        if (_isOwner)
          Positioned(
            bottom: 0,
            right: 0,
            child: GestureDetector(
              onTap: _pickProfileImage,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: Icon(Icons.camera_alt, size: 16, color: accentColor),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildStats(UserModel profile) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _statItem('Followers', profile.followersCount),
        _verticalDivider(),
        _statItem('Following', profile.followingCount),
      ],
    );
  }

  Widget _statItem(String label, int count) {
    return Column(
      children: [
        Text(
          count.toString(),
          style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
        ),
        Text(
          label,
          style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 12),
        ),
      ],
    );
  }

  Widget _verticalDivider() {
    return Container(
      height: 24,
      width: 1,
      color: Colors.white.withOpacity(0.3),
      margin: const EdgeInsets.symmetric(horizontal: 24),
    );
  }

  Widget _buildEditButton(Color accentColor) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: () {
          _showEditProfileDialog();
        },
        style: OutlinedButton.styleFrom(
          foregroundColor: accentColor,
          side: BorderSide(color: accentColor),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
        child: const Text('Edit Profile'),
      ),
    );
  }

  Widget _buildSocialButtons(Color accentColor, UserModel profile) {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton(
            onPressed: () => _controller.followUser(profile.uid),
            style: ElevatedButton.styleFrom(
              backgroundColor: accentColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Follow'),
          ),
        ),
        const SizedBox(width: 12),
        IconButton(
          onPressed: () => _showBlockOptions(profile),
          icon: const Icon(Icons.more_horiz),
          style: IconButton.styleFrom(
            backgroundColor: Colors.grey[100],
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ],
    );
  }

  Widget _buildJournalThumbnail(ShowcaseThumbnail thumb, Color accentColor) {
    final displayUrl = thumb.lowResThumbnailUrl.isNotEmpty ? thumb.lowResThumbnailUrl : thumb.thumbnailUrl;

    return GestureDetector(
      onTap: () {
        showDialog(
          context: context,
          builder: (_) => JournalViewDialog(thumbnail: thumb),
        );
      },
      onLongPress: () {
        if (_isOwner) _showManagementOptions(thumb);
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.grey[200],
          borderRadius: BorderRadius.circular(12),
          image: displayUrl.isNotEmpty
              ? DecorationImage(image: CachedNetworkImageProvider(displayUrl), fit: BoxFit.cover)
              : null,
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4, offset: const Offset(0, 2)),
          ],
        ),
        child: Stack(
          children: [
            if (displayUrl.isEmpty)
              Center(child: Icon(Icons.menu_book, color: Colors.grey[400])),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [Colors.black.withOpacity(0.6), Colors.transparent],
                  ),
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(12),
                    bottomRight: Radius.circular(12),
                  ),
                ),
                child: Text(
                  thumb.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w500),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditProfileDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Edit Profile', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 24),
              _buildEditForm(),
            ],
          ),
        ),
      ),
    );
  }

  void _showManagementOptions(ShowcaseThumbnail thumb) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.visibility_off, color: Colors.orange),
              title: const Text('Hide from Showcase (Unpublish)'),
              onTap: () {
                _journalController.unpublishJournal(thumb.id);
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_forever, color: Colors.red),
              title: const Text('Delete Journal'),
              onTap: () {
                _journalController.deleteJournal(thumb.id);
                Navigator.pop(context);
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  void _showBlockOptions(UserModel profile) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.volume_off),
              title: Text('Mute ${profile.name}'),
              onTap: () {
                _controller.muteUser(profile.uid);
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.block, color: Colors.red),
              title: Text('Block ${profile.name}'),
              onTap: () {
                _controller.blockUser(profile.uid);
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEditForm() {
    return Form(
      key: _formKey,
      child: Column(
        children: [
          _inputDecorationField(_nameController, 'Username', Icons.person_outline),
          const SizedBox(height: 16),
          _inputDecorationField(_bioController, 'Bio', Icons.edit_note, maxLines: 3),
          const SizedBox(height: 24),
          _buildColorPicker(),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton(
              onPressed: _saveProfile,
              style: ElevatedButton.styleFrom(
                backgroundColor: _hexToColor(_selectedAccentHex),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: const Text('Save Changes'),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _inputDecorationField(TextEditingController ctrl, String label, IconData icon, {int maxLines = 1}) {
    return TextFormField(
      controller: ctrl,
      maxLines: maxLines,
      decoration: _inputDecoration(label, icon),
    );
  }

  Widget _buildColorPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Profile Theme Color', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: _colorOptions.map((opt) {
            final isSelected = _selectedAccentHex == opt['hex'];
            final color = _hexToColor(opt['hex'] as String);
            return GestureDetector(
              onTap: () => setState(() => _selectedAccentHex = opt['hex'] as String),
              child: CircleAvatar(
                radius: 20,
                backgroundColor: color,
                child: isSelected ? const Icon(Icons.check, color: Colors.white) : null,
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
  

  Widget _sectionLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.bold,
        color: Colors.black87,
        letterSpacing: 0.5,
      ),
    );
  }

  InputDecoration _inputDecoration(String hint, IconData icon) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.5)),
      prefixIcon: Icon(icon, color: theme.colorScheme.onSurface.withOpacity(0.5)),
      filled: true,
      fillColor: isDark ? theme.colorScheme.surfaceContainerHighest : Colors.grey[50],
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: isDark ? Colors.transparent : Colors.grey[200]!),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: isDark ? Colors.transparent : Colors.grey[200]!),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: _hexToColor(_selectedAccentHex), width: 2),
      ),
    );
  }
}
