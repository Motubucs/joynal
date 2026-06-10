import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../models/user_model.dart';
import '../../models/showcase_thumbnail_model.dart';
import '../../controllers/showcase_controller.dart';
import '../showcase/widgets/journal_view_dialog.dart';

class PublicProfilePage extends StatefulWidget {
  final String userId;
  const PublicProfilePage({super.key, required this.userId});

  @override
  State<PublicProfilePage> createState() => _PublicProfilePageState();
}

class _PublicProfilePageState extends State<PublicProfilePage> {
  final ShowcaseController _showcaseController = ShowcaseController();
  UserModel? _user;
  bool _isLoading = true;
  bool _isFollowing = false;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(widget.userId).get();
      if (doc.exists && mounted) {
        setState(() {
          _user = UserModel.fromFirestore(doc);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profile')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profile')),
        body: const Center(child: Text('User not found')),
      );
    }

    final accentColor = Color(int.parse(_user!.accentColorHex, radix: 16));

    return Scaffold(
      appBar: AppBar(
        title: Text(_user!.name, style: TextStyle(color: accentColor)),
        iconTheme: IconThemeData(color: accentColor),
        actions: [
          IconButton(
            icon: const Icon(Icons.report_gmailerrorred),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('User reported.')));
            },
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 50,
                    backgroundColor: accentColor.withOpacity(0.2),
                    backgroundImage: _user!.profileImageUrl.isNotEmpty
                        ? CachedNetworkImageProvider(_user!.profileImageUrl)
                        : null,
                    child: _user!.profileImageUrl.isEmpty
                        ? Icon(Icons.person, size: 50, color: accentColor)
                        : null,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _user!.name,
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface),
                  ),
                  if (_user!.bio.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      _user!.bio,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 16, color: theme.colorScheme.onSurface.withOpacity(0.8)),
                    ),
                  ],
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () {
                      setState(() => _isFollowing = !_isFollowing);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isFollowing ? theme.cardColor : accentColor,
                      foregroundColor: _isFollowing ? accentColor : Colors.white,
                      side: _isFollowing ? BorderSide(color: accentColor) : null,
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                    ),
                    child: Text(_isFollowing ? 'Following' : 'Follow'),
                  ),
                  const SizedBox(height: 32),
                  const Divider(),
                  const SizedBox(height: 16),
                  Text(
                    'Showcase',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
          StreamBuilder<List<ShowcaseThumbnail>>(
            // Filter showcase journals by userId
            stream: _showcaseController.getPublicJournals().map((list) => list.where((t) => t.userId == widget.userId).toList()),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const SliverToBoxAdapter(child: Center(child: CircularProgressIndicator()));
              }
              final journals = snapshot.data!;
              if (journals.isEmpty) {
                return SliverToBoxAdapter(
                  child: Center(
                    child: Text('No public journals yet.', style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.5))),
                  ),
                );
              }
              return SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: 0.75,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final thumb = journals[index];
                      return GestureDetector(
                        onTap: () {
                          showDialog(
                            context: context,
                            builder: (context) => JournalViewDialog(thumbnail: thumb),
                          );
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: theme.scaffoldBackgroundColor,
                            borderRadius: BorderRadius.circular(12),
                            image: thumb.thumbnailUrl.isNotEmpty
                                ? DecorationImage(image: CachedNetworkImageProvider(thumb.thumbnailUrl), fit: BoxFit.cover)
                                : null,
                            boxShadow: [
                              BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 4, offset: const Offset(0, 2)),
                            ],
                          ),
                          child: thumb.thumbnailUrl.isEmpty
                              ? Center(child: Icon(Icons.menu_book, color: theme.colorScheme.onSurface.withOpacity(0.2)))
                              : null,
                        ),
                      );
                    },
                    childCount: journals.length,
                  ),
                ),
              );
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      ),
    );
  }
}
