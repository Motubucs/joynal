import 'package:flutter/material.dart';
import '../../../models/showcase_thumbnail_model.dart';
import '../../../controllers/showcase_controller.dart';
import '../../../services/auth_service.dart';
import '../../../controllers/journal_controller.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../profile/public_profile_page.dart';

class JournalViewDialog extends StatefulWidget {
  final ShowcaseThumbnail thumbnail;

  const JournalViewDialog({super.key, required this.thumbnail});

  @override
  State<JournalViewDialog> createState() => _JournalViewDialogState();
}

class _JournalViewDialogState extends State<JournalViewDialog> {
  final ShowcaseController _showcaseController = ShowcaseController();
  final JournalController _journalController = JournalController();
  final TextEditingController _commentController = TextEditingController();
  
  bool _isLiked = false;
  bool _isOwner = false;
  late int _likesCount;

  @override
  void initState() {
    super.initState();
    _isOwner = widget.thumbnail.userId == AuthService().currentUser?.uid;
    _likesCount = widget.thumbnail.likesCount;
    // Check if liked (simplified for now)
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      backgroundColor: theme.cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      clipBehavior: Clip.antiAlias,
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxWidth: 500),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Thumbnail / Header
            _buildHeader(),
            
            // Interaction Row
            _buildInteractionBar(),
            
            // Info Section
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.thumbnail.title,
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface),
                    ),
                    const SizedBox(height: 4),
                    GestureDetector(
                      onTap: () {
                        Navigator.pop(context); // Close dialog
                        Navigator.push(context, MaterialPageRoute(builder: (_) => PublicProfilePage(userId: widget.thumbnail.userId)));
                      },
                      child: Text(
                        'by ${widget.thumbnail.authorName}',
                        style: TextStyle(color: theme.colorScheme.primary, fontSize: 14, decoration: TextDecoration.underline),
                      ),
                    ),
                    const Divider(height: 32),
                    
                    // Comments List
                    Text(
                      'Comments',
                      style: TextStyle(fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface),
                    ),
                    const SizedBox(height: 12),
                    _buildCommentsList(),
                  ],
                ),
              ),
            ),
            
            // Comment Input
            _buildCommentInput(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Stack(
      children: [
        GestureDetector(
          onTap: () {
            final displayUrl = widget.thumbnail.thumbnailUrl.isNotEmpty 
                ? widget.thumbnail.thumbnailUrl 
                : widget.thumbnail.lowResThumbnailUrl;
            if (displayUrl.isNotEmpty) {
              showDialog(
                context: context,
                builder: (context) => Dialog(
                  backgroundColor: Colors.transparent,
                  insetPadding: EdgeInsets.zero,
                  child: Stack(
                    children: [
                      InteractiveViewer(
                        child: CachedNetworkImage(
                          imageUrl: displayUrl,
                          fit: BoxFit.contain,
                          width: double.infinity,
                          height: double.infinity,
                        ),
                      ),
                      Positioned(
                        top: 16,
                        right: 16,
                        child: IconButton(
                          icon: const Icon(Icons.close, color: Colors.white, size: 30),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }
          },
          child: Container(
            height: 200,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              image: (widget.thumbnail.lowResThumbnailUrl.isNotEmpty || widget.thumbnail.thumbnailUrl.isNotEmpty)
                  ? DecorationImage(
                      image: CachedNetworkImageProvider(
                        widget.thumbnail.lowResThumbnailUrl.isNotEmpty 
                            ? widget.thumbnail.lowResThumbnailUrl 
                            : widget.thumbnail.thumbnailUrl
                      ), 
                      fit: BoxFit.cover
                    )
                  : null,
            ),
            child: (widget.thumbnail.lowResThumbnailUrl.isEmpty && widget.thumbnail.thumbnailUrl.isEmpty)
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.menu_book, size: 64, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3)),
                        const SizedBox(height: 8),
                        Text('No Thumbnail', style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4))),
                      ],
                    ),
                  )
                : null,
          ),
        ),
        Positioned(
          top: 8,
          right: 8,
          child: CircleAvatar(
            backgroundColor: Colors.black.withOpacity(0.4),
            child: IconButton(
              icon: const Icon(Icons.close, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ),
        Positioned(
          bottom: 12,
          right: 12,
          child: _buildSettingsMenu(),
        ),
      ],
    );
  }

  Widget _buildInteractionBar() {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: theme.colorScheme.onSurface.withOpacity(0.1))),
      ),
      child: Row(
        children: [
          _interactionItem(
            _isLiked ? Icons.favorite : Icons.favorite_border,
            _likesCount.toString(),
            _isLiked ? Colors.red : theme.colorScheme.onSurface.withOpacity(0.6),
            () {
              setState(() {
                _isLiked = !_isLiked;
                if (_isLiked) {
                  _likesCount++;
                  _showcaseController.likeJournal(widget.thumbnail.id);
                } else {
                  _likesCount--;
                  _showcaseController.unlikeJournal(widget.thumbnail.id);
                }
              });
            },
          ),
          const SizedBox(width: 20),
          _interactionItem(
            Icons.chat_bubble_outline,
            widget.thumbnail.commentsCount.toString(),
            theme.colorScheme.onSurface.withOpacity(0.6),
            () {},
          ),
          const Spacer(),
          if (widget.thumbnail.allowRemix && !_isOwner)
            ElevatedButton.icon(
              onPressed: _handleRemix,
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: const Text('Remix'),
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _interactionItem(IconData icon, String count, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 4),
            Text(count, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildCommentsList() {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _showcaseController.getComments(widget.thumbnail.id),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final comments = snapshot.data!;
        if (comments.isEmpty) return Text('No comments yet.', style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)));
        
        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: comments.length,
          itemBuilder: (context, index) {
            final comment = comments[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(comment['userName'], style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Theme.of(context).colorScheme.onSurface)),
                  Text(comment['text'], style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurface)),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildCommentInput() {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      decoration: BoxDecoration(
        color: theme.cardColor,
        border: Border(top: BorderSide(color: theme.colorScheme.onSurface.withOpacity(0.1))),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _commentController,
              minLines: 1,
              maxLines: 5,
              keyboardType: TextInputType.multiline,
              style: TextStyle(color: theme.colorScheme.onSurface),
              decoration: InputDecoration(
                hintText: 'Add a comment...',
                hintStyle: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.5)),
                border: InputBorder.none,
              ),
            ),
          ),
          IconButton(
            icon: Icon(Icons.send, color: theme.colorScheme.primary),
            onPressed: () {
              _showcaseController.addComment(widget.thumbnail.id, _commentController.text);
              _commentController.clear();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsMenu() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.4),
        shape: BoxShape.circle,
      ),
      child: PopupMenuButton<String>(
        color: Theme.of(context).cardColor,
        icon: const Icon(Icons.more_vert, color: Colors.white),
        onSelected: (value) {
          if (value == 'delete') {
            _journalController.deleteJournal(widget.thumbnail.id);
            Navigator.pop(context);
          } else if (value == 'hide') {
            _journalController.unpublishJournal(widget.thumbnail.id);
            Navigator.pop(context);
          } else if (value == 'report') {
            _showReportDialog();
          }
        },
        itemBuilder: (context) => [
          if (_isOwner) ...[
            PopupMenuItem(value: 'hide', child: Text('Hide from Showcase', style: TextStyle(color: Theme.of(context).colorScheme.onSurface))),
            const PopupMenuItem(value: 'delete', child: Text('Delete Journal', style: TextStyle(color: Colors.red))),
          ] else ...[
            PopupMenuItem(value: 'report', child: Text('Report', style: TextStyle(color: Theme.of(context).colorScheme.onSurface))),
          ],
        ],
      ),
    );
  }

  void _handleRemix() async {
    try {
      await _showcaseController.remixJournal(widget.thumbnail);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Journal remixed to your collection!'), behavior: SnackBarBehavior.floating),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Remix failed: $e')),
        );
      }
    }
  }

  void _showReportDialog() {
    final reportController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Report Journal'),
        content: TextField(
          controller: reportController,
          decoration: const InputDecoration(hintText: 'Reason for reporting...'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              _showcaseController.reportJournal(widget.thumbnail.id, reportController.text);
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Report submitted.')));
            },
            child: const Text('Submit'),
          ),
        ],
      ),
    );
  }
}
