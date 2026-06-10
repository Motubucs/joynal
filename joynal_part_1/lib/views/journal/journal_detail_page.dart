import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../models/journal_model.dart';
import '../../../controllers/journal_controller.dart';
import 'journal_canvas_page.dart';

class JournalDetailPage extends StatefulWidget {
  final JournalEntry journal;

  const JournalDetailPage({super.key, required this.journal});

  @override
  State<JournalDetailPage> createState() => _JournalDetailPageState();
}

class _JournalDetailPageState extends State<JournalDetailPage> {
  final JournalController _controller = JournalController();
  late TextEditingController _titleController;
  late JournalEntry _currentJournal;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _currentJournal = widget.journal;
    _titleController = TextEditingController(text: _currentJournal.title);
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _saveTitle(String newTitle) async {
    if (newTitle.trim() == _currentJournal.title || newTitle.trim().isEmpty) return;
    
    setState(() => _isSaving = true);
    try {
      await _controller.renameJournal(_currentJournal.id, newTitle.trim());
      setState(() {
        _currentJournal = _currentJournal.copyWith(title: newTitle.trim());
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save title: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _togglePublish() async {
    setState(() => _isSaving = true);
    try {
      if (_currentJournal.isPublic) {
        await _controller.unpublishJournal(_currentJournal.id);
        setState(() {
          _currentJournal = _currentJournal.copyWith(isPublic: false);
        });
      } else {
        await _controller.publishJournal(_currentJournal);
        setState(() {
          _currentJournal = _currentJournal.copyWith(isPublic: true);
        });
      }
    } catch (e) {
       if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Action failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _deleteJournal() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Journal?'),
        content: const Text('This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _controller.deleteJournal(_currentJournal.id);
      if (mounted) {
        Navigator.pop(context); // Go back to list
      }
    }
  }

  void _openCanvas() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => JournalCanvasPage(journal: _currentJournal),
      ),
    );
    // Refresh if needed, but since JournalController is a stream in the list, it's mostly fine.
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: theme.colorScheme.onSurface),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.red),
            onPressed: _deleteJournal,
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Thumbnail
            GestureDetector(
              onTap: _showThumbnailPreview,
              child: Container(
                height: 300,
                width: double.infinity,
                color: Colors.grey[100],
                child: _currentJournal.thumbnailUrl.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: _currentJournal.thumbnailUrl,
                        fit: BoxFit.cover,
                        errorWidget: (context, url, error) => _fallbackIcon(),
                      )
                    : _fallbackIcon(),
              ),
            ),
            
            // Inline Editable Title
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              decoration: BoxDecoration(
                color: theme.cardColor,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, -5),
                  )
                ]
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _titleController,
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.onSurface,
                          ),
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            hintText: 'Untitled Journal',
                            hintStyle: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.5)),
                          ),
                          onSubmitted: _saveTitle,
                        ),
                      ),
                      if (_isSaving)
                         const Padding(
                           padding: EdgeInsets.only(left: 8.0),
                           child: SizedBox(
                             width: 16, height: 16,
                             child: CircularProgressIndicator(strokeWidth: 2),
                           ),
                         )
                      else
                         IconButton(
                           icon: const Icon(Icons.check, color: Colors.green),
                           onPressed: () {
                             FocusScope.of(context).unfocus();
                             _saveTitle(_titleController.text);
                           },
                         )
                    ],
                  ),
                  const SizedBox(height: 8),
                  
                  // Status
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: _currentJournal.isPublic ? Colors.green.withOpacity(0.1) : Colors.grey.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _currentJournal.isPublic ? Icons.public : Icons.lock_outline,
                              size: 14,
                              color: _currentJournal.isPublic ? Colors.green : Colors.grey[700],
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _currentJournal.isPublic ? 'Published' : 'Private',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: _currentJournal.isPublic ? Colors.green : Colors.grey[700],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_currentJournal.isPublic) ...[
                        const SizedBox(width: 16),
                        Row(
                          children: [
                            Switch(
                              value: _currentJournal.allowRemix,
                              activeColor: theme.colorScheme.primary,
                              onChanged: (val) async {
                                setState(() => _isSaving = true);
                                try {
                                  await _controller.updateJournalRemixStatus(_currentJournal.id, val);
                                  setState(() => _currentJournal = _currentJournal.copyWith(allowRemix: val));
                                } finally {
                                  setState(() => _isSaving = false);
                                }
                              },
                            ),
                            const Text('Allow Remix'),
                          ],
                        ),
                      ],
                    ],
                  ),
                  
                  const SizedBox(height: 40),
                  
                  // Actions
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _togglePublish,
                          icon: Icon(
                            _currentJournal.isPublic ? Icons.visibility_off : Icons.publish,
                          ),
                          label: Text(_currentJournal.isPublic ? 'Unpublish' : 'Publish'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: theme.colorScheme.onSurface,
                            side: BorderSide(color: theme.colorScheme.onSurface.withOpacity(0.2)),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _openCanvas,
                          icon: const Icon(Icons.edit),
                          label: const Text('Edit Canvas'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.colorScheme.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ],
                  )
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fallbackIcon() {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.menu_book, color: theme.colorScheme.onSurface.withOpacity(0.2), size: 80),
          const SizedBox(height: 16),
          Text(
            'No Thumbnail',
            style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.4), fontWeight: FontWeight.bold),
          )
        ],
      ),
    );
  }

  void _showThumbnailPreview() {
    if (_currentJournal.thumbnailUrl.isEmpty) return;

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            InteractiveViewer(
              child: CachedNetworkImage(
                imageUrl: _currentJournal.thumbnailUrl,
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
}
