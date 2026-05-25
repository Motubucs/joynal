import 'package:flutter/material.dart';
import '../../controllers/showcase_controller.dart';
import '../../models/showcase_thumbnail_model.dart';
import 'widgets/journal_view_dialog.dart';
import '../../services/auth_service.dart';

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

          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 16),
            itemCount: thumbnails.length,
            itemBuilder: (context, index) {
              final thumb = thumbnails[index];
              return _buildShowcaseItem(thumb, theme);
            },
          );
        },
      ),
    );
  }

  Widget _buildShowcaseItem(ShowcaseThumbnail thumb, ThemeData theme) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.colorScheme.onSurface.withOpacity(0.1)),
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
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: theme.colorScheme.primary.withOpacity(0.1),
                  child: Text(
                    thumb.authorName[0].toUpperCase(),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: theme.colorScheme.primary),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  thumb.authorName,
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: theme.colorScheme.onSurface),
                ),
                const Spacer(),
                Icon(Icons.more_horiz, color: theme.colorScheme.onSurface.withOpacity(0.5)),
              ],
            ),
          ),
          
          // Thumbnail
          GestureDetector(
            onTap: () => _showDetail(thumb),
            child: Container(
              height: 250,
              width: double.infinity,
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                image: thumb.thumbnailUrl.isNotEmpty
                    ? DecorationImage(image: NetworkImage(thumb.thumbnailUrl), fit: BoxFit.cover)
                    : null,
              ),
              child: thumb.thumbnailUrl.isEmpty
                  ? Center(child: Icon(Icons.menu_book, size: 60, color: theme.colorScheme.onSurface.withOpacity(0.2)))
                  : null,
            ),
          ),
          
          // Info & Interactions
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  thumb.title,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _interactionButton(Icons.favorite_border, thumb.likesCount.toString(), theme),
                    const SizedBox(width: 16),
                    _interactionButton(Icons.chat_bubble_outline, thumb.commentsCount.toString(), theme),
                    const Spacer(),
                    if (thumb.allowRemix && thumb.userId != AuthService().currentUser?.uid)
                      TextButton.icon(
                        onPressed: () => _showDetail(thumb),
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const Text('Remix'),
                        style: TextButton.styleFrom(foregroundColor: theme.colorScheme.primary),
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

  Widget _interactionButton(IconData icon, String label, ThemeData theme) {
    return Row(
      children: [
        Icon(icon, size: 22, color: theme.colorScheme.onSurface.withOpacity(0.6)),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.6), fontWeight: FontWeight.bold)),
      ],
    );
  }

  void _showDetail(ShowcaseThumbnail thumb) {
    showDialog(
      context: context,
      builder: (context) => JournalViewDialog(thumbnail: thumb),
    );
  }
}
