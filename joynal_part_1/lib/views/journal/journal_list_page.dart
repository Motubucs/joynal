import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../controllers/journal_controller.dart';
import '../../models/journal_model.dart';
import '../../models/journal_element.dart';
import 'journal_detail_page.dart';

class JournalListPage extends StatefulWidget {
  // When provided, the page opens in "date mode": shows only journals for that date
  // and lets the user create a new one for that specific date.
  final DateTime? initialDate;

  const JournalListPage({super.key, this.initialDate});

  @override
  State<JournalListPage> createState() => _JournalListPageState();
}

class _JournalListPageState extends State<JournalListPage> {
  final JournalController _controller = JournalController();
  bool _isCreating = false;

  bool get _isDateMode => widget.initialDate != null;

  // Always creates a NEW blank journal entry—no more opening existing ones silently.
  Future<void> _createNewJournal(DateTime date) async {
    setState(() => _isCreating = true);
    try {
      // Prompt for optional title
      final title = await _showRenameDialog(
        initial: '',
        hint: 'e.g. Morning thoughts...',
        label: 'Journal title (optional)',
      );
      if (title == null) return; // user cancelled
      final journal = await _controller.createJournal(date, title: title);
      if (mounted) {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => JournalDetailPage(journal: journal),
          ),
        );
        setState(() {});
      }
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }

  Future<void> _openJournal(JournalEntry journal) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => JournalDetailPage(journal: journal),
      ),
    );
    setState(() {});
  }

  Future<void> _renameJournal(JournalEntry journal) async {
    final newTitle = await _showRenameDialog(
      initial: journal.title,
      hint: 'Enter a new title...',
      label: 'Rename journal',
    );
    if (newTitle == null || newTitle.trim().isEmpty) return;
    await _controller.renameJournal(journal.id, newTitle.trim());
  }

  Future<void> _deleteJournal(JournalEntry journal) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Journal?'),
        content: Text('Delete "${journal.title}"? This cannot be undone.'),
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
    if (confirm == true) await _controller.deleteJournal(journal.id);
  }

  /// A reusable dialog that shows a text input and returns the entered string.
  /// Returns null if user cancels. Returns empty string if user confirms with blank field.
  Future<String?> _showRenameDialog({
    required String initial,
    required String hint,
    required String label,
  }) async {
    final controller = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(label),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: hint),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6D2E)),
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Confirm', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        iconTheme: IconThemeData(color: theme.colorScheme.onSurface),
        // Show back button only when opened from Calendar (date mode)
        automaticallyImplyLeading: _isDateMode,
        title: Text(
          _isDateMode
              ? DateFormat('MMM d, y').format(widget.initialDate!)
              : 'My Journal',
          style: TextStyle(
            color: theme.colorScheme.onSurface,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
        centerTitle: true,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isCreating
            ? null
            : () => _createNewJournal(widget.initialDate ?? DateTime.now()),
        backgroundColor: theme.colorScheme.primary,
        icon: _isCreating
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              )
            : const Icon(Icons.add, color: Colors.white),
        label: const Text('New Journal', style: TextStyle(color: Colors.white)),
      ),
      body: StreamBuilder<List<JournalEntry>>(
        stream: _controller.getUserJournals(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final all = snapshot.data ?? [];

          // In date mode: filter client-side to the selected date (no Firestore index required)
          final journals = _isDateMode
              ? (all
                  .where((j) =>
                      j.date.year == widget.initialDate!.year &&
                      j.date.month == widget.initialDate!.month &&
                      j.date.day == widget.initialDate!.day)
                  .toList()
                ..sort((a, b) => b.date.compareTo(a.date)))
              : (all..sort((a, b) => b.date.compareTo(a.date)));

          if (journals.isEmpty) {
            return RefreshIndicator(
              onRefresh: () async { setState(() {}); await Future.delayed(const Duration(milliseconds: 500)); },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
                children: [
                  const SizedBox(height: 60),
                  Icon(Icons.library_books_outlined, size: 80, color: theme.colorScheme.onSurface.withOpacity(0.2)),
                  const SizedBox(height: 24),
                  Text(
                    'Your library is empty.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface.withOpacity(0.5)),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Go to the Dashboard to create a new journal entry.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, color: theme.colorScheme.onSurface.withOpacity(0.4)),
                  ),
                ],
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async { setState(() {}); await Future.delayed(const Duration(milliseconds: 500)); },
            child: GridView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.8,
              ),
              itemCount: journals.length,
              itemBuilder: (ctx, i) {
                final j = journals[i];
                return _JournalGridItem(
                  journal: j,
                  onTap: () => _openJournal(j),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

// ─────────────────────────────
// Grid Item widget
// ─────────────────────────────
class _JournalGridItem extends StatelessWidget {
  final JournalEntry journal;
  final VoidCallback onTap;

  const _JournalGridItem({
    required this.journal,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.colorScheme.onSurface.withOpacity(0.1)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Thumbnail
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Builder(
                  builder: (context) {
                    final displayUrl = journal.lowResThumbnailUrl.isNotEmpty ? journal.lowResThumbnailUrl : journal.thumbnailUrl;
                    return displayUrl.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: displayUrl,
                            fit: BoxFit.cover,
                            errorWidget: (context, url, error) => _fallbackIcon(theme),
                          )
                        : _fallbackIcon(theme);
                  },
                ),
              ),
            ),
            // Title Strip
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.cardColor,
                border: Border(top: BorderSide(color: theme.colorScheme.onSurface.withOpacity(0.1))),
              ),
              child: Text(
                journal.title.isEmpty ? 'Untitled' : journal.title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.onSurface,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fallbackIcon(ThemeData theme) {
    return Container(
      color: theme.scaffoldBackgroundColor,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.menu_book, color: theme.colorScheme.onSurface.withOpacity(0.3), size: 40),
            const SizedBox(height: 8),
            Text(
              'No Thumbnail',
              style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.4), fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
