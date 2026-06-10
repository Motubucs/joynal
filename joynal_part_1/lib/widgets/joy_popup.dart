import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../services/ai_service.dart';

class JOYPopup extends StatefulWidget {
  final bool isLoading;
  final String? currentResponse;
  final String? currentAction;
  final VoidCallback onClose;
  final Function(bool, String?, String?)? onSetLoading;
  final Function(String, String)? onSetResponse;
  final Future<Uint8List?> Function()? onCaptureScreenshot;
  final String journalTitle;
  final String journalText;
  final DateTime journalDate;

  JOYPopup({
    super.key,
    this.isLoading = false,
    this.currentResponse,
    this.currentAction,
    required this.onClose,
    this.onSetLoading,
    this.onSetResponse,
    this.onCaptureScreenshot,
    this.journalTitle = 'Journal Entry',
    this.journalText = 'No journal text available.',
    DateTime? journalDate,
  }) : journalDate = journalDate ?? DateTime.now();

  @override
  State<JOYPopup> createState() => _JOYPopupState();
}

class _JOYPopupState extends State<JOYPopup> with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOut),
    );

    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _captureAndProcess(
    String action,
    Future<String> Function(String screenshotData, String title, String text, DateTime date) processor,
  ) async {
    try {
      widget.onSetLoading?.call(true, 'Capturing journal...', action);

      if (widget.onCaptureScreenshot == null) {
        throw Exception('Screenshot capture is not available.');
      }

      final imageBytes = await widget.onCaptureScreenshot?.call();
      if (imageBytes == null || imageBytes.isEmpty) {
        throw Exception('Unable to capture the canvas screenshot.');
      }

      final screenshotBase64 = base64Encode(imageBytes);

      widget.onSetLoading?.call(true, 'Analyzing content...', action);

      final response = await processor(
        screenshotBase64,
        widget.journalTitle,
        widget.journalText,
        widget.journalDate,
      );

      widget.onSetResponse?.call(response, action);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
      widget.onClose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Backdrop tap to close
        if (!widget.isLoading)
          GestureDetector(
            onTap: widget.onClose,
            child: Container(
              color: Colors.transparent,
            ),
          ),
        
        // Popup panel
        Positioned(
          bottom: MediaQuery.of(context).viewPadding.bottom + 200,
          left: 24,
          child: SlideTransition(
            position: _slideAnimation,
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.9,
                  maxHeight: MediaQuery.of(context).size.height * 0.55,
                ),
                child: Container(
                  width: MediaQuery.of(context).size.width > 360
                      ? 360
                      : MediaQuery.of(context).size.width * 0.9,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF6D2E),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.2),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: widget.currentResponse == null
                        ? _buildOptionsView()
                        : _buildResponseView(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOptionsView() {
    final aiService = AIService();

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'JOY is here to help!',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.summarize, color: Colors.white),
            title: const Text(
              'Summarize Journal',
              style: TextStyle(color: Colors.white, fontSize: 14),
            ),
            onTap: () => _captureAndProcess(
              'Summarize Journal',
              (data, title, text, date) =>
                  aiService.summarizeJournal(
                screenshotBase64: data,
                journalTitle: title,
                journalText: text,
                journalDate: date,
              ),
            ),
          ),
          const Divider(color: Colors.white24),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.lightbulb_outline, color: Colors.white),
            title: const Text(
              'Suggest Changes',
              style: TextStyle(color: Colors.white, fontSize: 14),
            ),
            onTap: () => _captureAndProcess(
              'Suggest Changes',
              (data, title, text, date) =>
                  aiService.suggestJournalChanges(
                screenshotBase64: data,
                journalTitle: title,
                journalText: text,
                journalDate: date,
              ),
            ),
          ),
          const Divider(color: Colors.white24),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.auto_awesome, color: Colors.white),
            title: const Text(
              'Give me Ideas',
              style: TextStyle(color: Colors.white, fontSize: 14),
            ),
            onTap: () => _captureAndProcess(
              'Give me Ideas',
              (data, title, text, date) =>
                  aiService.generateJournalIdeas(
                screenshotBase64: data,
                journalTitle: title,
                journalText: text,
                journalDate: date,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResponseView() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Header with close and action buttons
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.1),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                widget.currentAction ?? 'JOY',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.content_copy, color: Colors.white, size: 18),
                    onPressed: () {
                      // TODO: Implement copy to clipboard
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Copied to clipboard!')),
                      );
                    },
                    tooltip: 'Copy',
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white, size: 18),
                    onPressed: widget.onClose,
                    tooltip: 'Close',
                  ),
                ],
              ),
            ],
          ),
        ),
        
        // Response text
        Container(
          constraints: const BoxConstraints(maxHeight: 300),
          child: SingleChildScrollView(
            controller: _scrollController,
            padding: const EdgeInsets.all(16),
            child: Text(
              widget.currentResponse ?? '',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                height: 1.6,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
