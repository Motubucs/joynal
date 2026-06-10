import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/ai_provider.dart';
import 'joy_popup.dart';
import 'joy_overlay.dart';

class JOYAssistantWidget extends StatefulWidget {
  final VoidCallback? onJoyToggle;
  final bool isJoyOpen;
  final Future<Uint8List?> Function()? onCaptureScreenshot;
  final String journalTitle;
  final String journalText;
  final DateTime journalDate;

  JOYAssistantWidget({
    super.key,
    this.onJoyToggle,
    this.isJoyOpen = false,
    this.onCaptureScreenshot,
    this.journalTitle = 'Journal Entry',
    this.journalText = 'No journal text available.',
    DateTime? journalDate,
  }) : journalDate = journalDate ?? DateTime.now();

  @override
  State<JOYAssistantWidget> createState() => _JOYAssistantWidgetState();
}

class _JOYAssistantWidgetState extends State<JOYAssistantWidget> {
  bool _isOpen = false;
  bool _isLoading = false;
  String? _currentAIResponse;
  String? _currentAIAction;
  String? _loadingStage;

  @override
  void initState() {
    super.initState();
    _isOpen = widget.isJoyOpen;
  }

  @override
  void dispose() {
    super.dispose();
  }

  void _toggleJOY() {
    setState(() {
      _isOpen = !_isOpen;
      _currentAIResponse = null;
      _currentAIAction = null;
      _loadingStage = null;
    });
    widget.onJoyToggle?.call();
  }

  void _setLoading(bool loading, String? stage, String? action) {
    setState(() {
      _isLoading = loading;
      _loadingStage = stage;
      _currentAIAction = action;
    });
  }

  void _setResponse(String response, String action) {
    setState(() {
      _currentAIResponse = response;
      _currentAIAction = action;
      _isLoading = false;
      _loadingStage = null;
    });
  }

  void _closeJOY() {
    setState(() {
      _isOpen = false;
      _currentAIResponse = null;
      _currentAIAction = null;
      _loadingStage = null;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final aiProvider = Provider.of<AIProvider>(context);
    if (!aiProvider.aiEnabled) {
      return const SizedBox.shrink();
    }

    final bottomOffset = MediaQuery.of(context).viewPadding.bottom + 140;

    return Stack(
      children: [
        // Loading overlay
        if (_isLoading)
          JOYLoadingOverlay(
            action: _currentAIAction,
            stage: _loadingStage,
          ),
        
        // Floating AI button (bottom-left)
        Positioned(
          bottom: bottomOffset,
          left: 24,
          child: GestureDetector(
            onTap: _toggleJOY,
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.15),
                    blurRadius: 14,
                    spreadRadius: 1,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Material(
                shape: const CircleBorder(),
                elevation: 8,
                color: Colors.white,
                child: InkWell(
                  onTap: _toggleJOY,
                  customBorder: const CircleBorder(),
                  child: Center(
                    child: Image.asset(
                      'assets/JOYNAL_icon_NEW.png',
                      width: 40,
                      height: 40,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        
        // Popup panel
        if (_isOpen)
          JOYPopup(
            isLoading: _isLoading,
            currentResponse: _currentAIResponse,
            currentAction: _currentAIAction,
            onClose: _closeJOY,
            onSetLoading: _setLoading,
            onSetResponse: _setResponse,
            onCaptureScreenshot: widget.onCaptureScreenshot,
            journalTitle: widget.journalTitle,
            journalText: widget.journalText,
            journalDate: widget.journalDate,
          ),
      ],
    );
  }
}
