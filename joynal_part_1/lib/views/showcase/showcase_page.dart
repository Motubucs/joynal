import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../controllers/showcase_controller.dart';
import '../../models/showcase_thumbnail_model.dart';
import 'widgets/journal_view_dialog.dart';
import '../../services/auth_service.dart';
import '../profile/profile_page.dart';

class ShowcasePage extends StatefulWidget {
  const ShowcasePage({super.key});

  @override
  State<ShowcasePage> createState() => _ShowcasePageState();
}

class _ShowcasePageState extends State<ShowcasePage> {
  final ShowcaseController _controller = ShowcaseController();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        title: Text(
          'SHOWCASE',
          style: TextStyle(
            color: theme.colorScheme.onSurface,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
          ),
        ),
        centerTitle: true,
      ),
      body: StreamBuilder<List<ShowcaseThumbnail>>(
        stream: _controller.getPublicJournals(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          
          final thumbnails = snapshot.data ?? [];
          
          if (thumbnails.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.collections_outlined, size: 80, color: theme.colorScheme.onSurface.withOpacity(0.2)),
                  const SizedBox(height: 24),
                  Text(
                    'No journals yet',
                    style: TextStyle(fontSize: 20, color: theme.colorScheme.onSurface.withOpacity(0.5)),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              setState(() {});
              await Future.delayed(const Duration(milliseconds: 500));
            },
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 16),
              itemCount: thumbnails.length,
              itemBuilder: (context, index) {
                return _buildShowcaseItem(thumbnails[index], theme);
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildShowcaseItem(ShowcaseThumbnail thumb, ThemeData theme) {
    return _ShowcaseItemCard(
      thumb: thumb,
      theme: theme,
      onDetail: () => _showDetail(thumb),
      onAuthorTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ProfilePage(
          targetUid: thumb.userId, 
          showWelcome: false,
          placeholderName: thumb.authorName,
          placeholderAvatarUrl: thumb.authorProfileImageUrl,
        )),
      ),
    );
  }

  void _showDetail(ShowcaseThumbnail thumb) {
    showDialog(
      context: context,
      builder: (context) => JournalViewDialog(thumbnail: thumb),
    );
  }
}

class _ShowcaseItemCard extends StatefulWidget {
  final ShowcaseThumbnail thumb;
  final ThemeData theme;
  final VoidCallback onDetail;
  final VoidCallback onAuthorTap;

  const _ShowcaseItemCard({
    required this.thumb,
    required this.theme,
    required this.onDetail,
    required this.onAuthorTap,
  });

  @override
  State<_ShowcaseItemCard> createState() => _ShowcaseItemCardState();
}

class _ShowcaseItemCardState extends State<_ShowcaseItemCard> {
  final ShowcaseController _showcaseController = ShowcaseController();
  bool _isLikedLocally = false; // Add real logic here to check if liked by user
  late int _localLikesCount;

  @override
  void initState() {
    super.initState();
    _localLikesCount = widget.thumb.likesCount;
  }

  @override
  void didUpdateWidget(_ShowcaseItemCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.thumb.id != widget.thumb.id) {
      _localLikesCount = widget.thumb.likesCount;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: widget.theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: widget.theme.colorScheme.onSurface.withOpacity(0.1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Author Header
          GestureDetector(
            onTap: widget.onAuthorTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: widget.theme.colorScheme.primary.withOpacity(0.1),
                    backgroundImage: widget.thumb.authorProfileImageUrl.isNotEmpty
                        ? CachedNetworkImageProvider(widget.thumb.authorProfileImageUrl)
                        : null,
                    child: widget.thumb.authorProfileImageUrl.isEmpty
                        ? Text(
                            widget.thumb.authorName[0].toUpperCase(),
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: widget.theme.colorScheme.primary),
                          )
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    widget.thumb.authorName,
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: widget.theme.colorScheme.onSurface),
                  ),
                  const Spacer(),
                  Icon(Icons.more_horiz, color: widget.theme.colorScheme.onSurface.withOpacity(0.5)),
                ],
              ),
            ),
          ),
          
          // Thumbnail
          GestureDetector(
            onTap: widget.onDetail,
            child: Container(
                  height: 250,
                  width: double.infinity,
                  color: widget.theme.scaffoldBackgroundColor,
                  child: (widget.thumb.lowResThumbnailUrl.isNotEmpty || widget.thumb.thumbnailUrl.isNotEmpty)
                      ? CachedNetworkImage(
                          imageUrl: widget.thumb.lowResThumbnailUrl.isNotEmpty ? widget.thumb.lowResThumbnailUrl : widget.thumb.thumbnailUrl,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => const Center(child: CircularProgressIndicator()),
                          errorWidget: (context, url, error) => _buildFallback(widget.theme),
                        )
                      : _buildFallback(widget.theme),
                ),
          ),
          
          // Info & Interactions
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.thumb.title,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: widget.theme.colorScheme.onSurface),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _interactionButton(
                      _isLikedLocally ? Icons.favorite : Icons.favorite_border, 
                      _localLikesCount.toString(), 
                      _isLikedLocally ? Colors.red : widget.theme.colorScheme.onSurface.withOpacity(0.6),
                      onTap: () {
                        setState(() {
                          _isLikedLocally = !_isLikedLocally;
                          if (_isLikedLocally) {
                            _localLikesCount++;
                            _showcaseController.likeJournal(widget.thumb.id);
                          } else {
                            _localLikesCount--;
                            _showcaseController.unlikeJournal(widget.thumb.id);
                          }
                        });
                      }
                    ),
                    const SizedBox(width: 16),
                    _interactionButton(
                      Icons.chat_bubble_outline, 
                      widget.thumb.commentsCount.toString(), 
                      widget.theme.colorScheme.onSurface.withOpacity(0.6),
                      onTap: widget.onDetail,
                    ),
                    const Spacer(),
                    if (widget.thumb.allowRemix && widget.thumb.userId != AuthService().currentUser?.uid)
                      TextButton.icon(
                        onPressed: widget.onDetail,
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const Text('Remix'),
                        style: TextButton.styleFrom(foregroundColor: widget.theme.colorScheme.primary),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFallback(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.menu_book, size: 60, color: theme.colorScheme.onSurface.withOpacity(0.3)),
          const SizedBox(height: 12),
          Text(
            'No Thumbnail',
            style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.4), fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _interactionButton(IconData icon, String label, Color color, {VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 4.0),
        child: Row(
          children: [
            Icon(icon, size: 22, color: color),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}
