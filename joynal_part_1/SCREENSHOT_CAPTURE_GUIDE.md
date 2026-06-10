# Screenshot Capture Implementation for JOY

## Overview

The JOY AI Assistant needs to capture the current journal entry as a screenshot to send to the Gemini API for analysis. This document explains how to implement the screenshot capture functionality.

## Current State

The journal canvas is already wrapped in a `RepaintBoundary`:

```dart
RepaintBoundary(
  key: _canvasBoundaryKey,
  child: Container(
    color: Colors.white,
    child: GestureDetector(
      // Canvas drawing code
    ),
  ),
)
```

The `_canvasBoundaryKey` is defined in the state:
```dart
final GlobalKey _canvasBoundaryKey = GlobalKey();
```

## Implementation Steps

### Step 1: Add Screenshot Capture Method to JournalCanvasPageState

Add this method to `_JournalCanvasPageState`:

```dart
Future<Uint8List?> _captureCanvasScreenshot() async {
  try {
    final RenderRepaintBoundary boundary = _canvasBoundaryKey.currentContext!
        .findRenderObject() as RenderRepaintBoundary;
    
    final ui.Image image = await boundary.toImage(pixelRatio: 2.0);
    final ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    
    if (byteData != null) {
      return byteData.buffer.asUint8List();
    }
    return null;
  } catch (e) {
    debugPrint('Screenshot capture error: $e');
    return null;
  }
}
```

### Step 2: Modify JOYAssistantWidget to Accept Callback

Update the `JOYAssistantWidget` constructor to accept a screenshot callback:

```dart
class JOYAssistantWidget extends StatefulWidget {
  final VoidCallback? onJoyToggle;
  final bool isJoyOpen;
  final Future<Uint8List?> Function()? onCaptureScreenshot;  // NEW
  final String? Function()? getJournalTitle;                  // NEW
  final String? Function()? getJournalText;                   // NEW

  const JOYAssistantWidget({
    super.key,
    this.onJoyToggle,
    this.isJoyOpen = false,
    this.onCaptureScreenshot,                                // NEW
    this.getJournalTitle,                                    // NEW
    this.getJournalText,                                     // NEW
  });
  // ...
}
```

### Step 3: Pass Callbacks from JournalCanvasPage

Update the JOYAssistantWidget instantiation in `journal_canvas_page.dart`:

```dart
// In the Stack children:
JOYAssistantWidget(
  onCaptureScreenshot: _captureCanvasScreenshot,
  getJournalTitle: () => _journalTitle,  // Add field if needed
  getJournalText: () => _journalText,    // Add field if needed
),
```

### Step 4: Update JOYPopup to Use Screenshot

Modify `JOYPopup._captureAndProcess()` to use the screenshot:

```dart
Future<void> _captureAndProcess(
  String action,
  Future<String> Function(String screenshotUrl, String title, String text, DateTime date) processor,
) async {
  try {
    widget.onSetLoading?.call(true, 'Capturing journal...', action);

    // Capture screenshot from parent widget
    final screenshotBytes = await widget.onCaptureScreenshot?.call();
    
    if (screenshotBytes == null) {
      throw Exception('Failed to capture screenshot');
    }

    widget.onSetLoading?.call(true, 'Uploading...', action);

    // Upload to Firebase Storage
    final screenshotUrl = await AIService().uploadScreenshot(
      screenshotBytes,
      'journal_${DateTime.now().millisecondsSinceEpoch}.png',
    );

    widget.onSetLoading?.call(true, 'Analyzing content...', action);

    final response = await processor(
      screenshotUrl,
      widget.getJournalTitle?.call() ?? 'Journal Entry',
      widget.getJournalText?.call() ?? '',
      DateTime.now(),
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
```

### Step 5: Update JOYPopup Constructor

Add parameters to accept the callbacks:

```dart
class JOYPopup extends StatefulWidget {
  final bool isLoading;
  final String? currentResponse;
  final String? currentAction;
  final VoidCallback onClose;
  final Function(bool, String?, String?)? onSetLoading;
  final Function(String, String)? onSetResponse;
  final Future<Uint8List?> Function()? onCaptureScreenshot;  // NEW
  final String? Function()? getJournalTitle;                  // NEW
  final String? Function()? getJournalText;                   // NEW

  const JOYPopup({
    super.key,
    this.isLoading = false,
    this.currentResponse,
    this.currentAction,
    required this.onClose,
    this.onSetLoading,
    this.onSetResponse,
    this.onCaptureScreenshot,                                // NEW
    this.getJournalTitle,                                    // NEW
    this.getJournalText,                                     // NEW
  });
  // ...
}
```

### Step 6: Update JOYAssistantWidget to Pass Callbacks

In `joy_assistant_widget.dart`, pass callbacks to JOYPopup:

```dart
// In JOYAssistantWidget._JOYAssistantWidgetState.build():
if (_isOpen)
  JOYPopup(
    isLoading: _isLoading,
    currentResponse: _currentAIResponse,
    currentAction: _currentAIAction,
    onClose: _closeJOY,
    onSetLoading: _setLoading,
    onSetResponse: _setResponse,
    onCaptureScreenshot: widget.onCaptureScreenshot,        // NEW
    getJournalTitle: widget.getJournalTitle,                // NEW
    getJournalText: widget.getJournalText,                  // NEW
  ),
```

## Complete Integration Example

Here's how the full integration flows:

```dart
// In journal_canvas_page.dart build():
Stack(
  children: [
    // ... existing canvas and toolbar widgets
    
    // JOY AI Assistant with callbacks
    JOYAssistantWidget(
      onCaptureScreenshot: _captureCanvasScreenshot,
      getJournalTitle: () => _journalTitle ?? 'Journal Entry',
      getJournalText: () => _journalText ?? '',
    ),
  ],
)
```

## Screenshot Quality Settings

Adjust pixelRatio in `_captureCanvasScreenshot()`:

- **pixelRatio: 1.0** - Standard quality (faster)
- **pixelRatio: 2.0** - High quality (recommended)
- **pixelRatio: 3.0** - Ultra quality (slower)

```dart
final ui.Image image = await boundary.toImage(pixelRatio: 2.0);
```

## Memory Considerations

Screenshots can be memory-intensive. To minimize memory usage:

1. Compress images before uploading:
```dart
// Optional: Compress PNG
final compressed = await _compressPng(byteData);
```

2. Delete temporary files after upload:
```dart
// Storage cleanup is handled by Cloud Function
// (cleanupTempScreenshots runs every 24 hours)
```

## Testing the Screenshot

To verify screenshot capture works:

```dart
// Add this to test screenshot capture
ElevatedButton(
  onPressed: () async {
    final screenshot = await _captureCanvasScreenshot();
    debugPrint('Screenshot captured: ${screenshot?.length} bytes');
  },
  child: const Text('Test Screenshot'),
)
```

## Troubleshooting

### "RenderRepaintBoundary not found"
- Ensure `_canvasBoundaryKey` is properly attached to the canvas
- Verify the widget is mounted before capturing

### Screenshot is blank
- Check that the canvas is actually being drawn
- Verify pixelRatio is not too high (may cause out-of-memory)
- Ensure RepaintBoundary is not being skipped by IgnorePointer

### Upload fails
- Verify Firebase Storage rules allow the upload
- Check that the user is authenticated
- Verify the file size is under 5MB

### Large file size
- Increase pixelRatio for compression
- Consider reducing canvas area
- Verify image format (PNG is already compressed)

## Next Steps

After implementing screenshot capture:

1. Test with a small journal entry
2. Verify screenshot uploads to Firebase Storage
3. Check that Gemini API receives the screenshot
4. Monitor token usage in Firestore
5. Handle edge cases (empty canvas, very large entries)

## References

- Flutter `RepaintBoundary`: https://api.flutter.dev/flutter/widgets/RepaintBoundary-class.html
- `toImage()`: https://api.flutter.dev/flutter/rendering/RenderRepaintBoundary/toImage.html
- Firebase Storage upload: https://firebase.flutter.dev/docs/storage/usage#uploading-files
