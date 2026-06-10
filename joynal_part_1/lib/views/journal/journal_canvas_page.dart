import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../controllers/journal_controller.dart';
import '../../models/journal_model.dart';
import '../../models/journal_element.dart';
import '../../models/user_uploaded_image.dart';
import '../../widgets/joy_assistant_widget.dart';

// ─────────────────────────────────────────────
// Stroke data for pen tool
// ─────────────────────────────────────────────
enum StrokeStyle { solid, dashed, dotted }

class DrawnStroke {
  final List<Offset> points;
  final Color color;
  final double width;
  final bool isEraser;
  final StrokeStyle style;

  DrawnStroke({
    required this.points,
    required this.color,
    required this.width,
    this.isEraser = false,
    this.style = StrokeStyle.solid,
  });

  Map<String, dynamic> toMap() => {
        'points': points.map((p) => {'x': p.dx, 'y': p.dy}).toList(),
        'color': color.value,
        'width': width,
        'isEraser': isEraser,
        'style': style.name,
      };

  factory DrawnStroke.fromMap(Map<String, dynamic> m) => DrawnStroke(
        points: (m['points'] as List)
            .map((p) => Offset((p['x'] as num).toDouble(), (p['y'] as num).toDouble()))
            .toList(),
        color: Color(m['color'] as int),
        width: (m['width'] as num).toDouble(),
        isEraser: m['isEraser'] as bool? ?? false,
        style: StrokeStyle.values.firstWhere(
          (e) => e.name == m['style'],
          orElse: () => StrokeStyle.solid,
        ),
      );
}

// ─────────────────────────────────────────────
// Canvas painter for drawing layer
// ─────────────────────────────────────────────
class _StrokePainter extends CustomPainter {
  final List<DrawnStroke> strokes;
  final DrawnStroke? currentStroke;

  _StrokePainter(this.strokes, this.currentStroke);

  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in [...strokes, if (currentStroke != null) currentStroke!]) {
      if (stroke.points.isEmpty) continue;
      final paint = Paint()
        ..color = stroke.isEraser ? const Color(0xFFFAF9F6) : stroke.color
        ..strokeWidth = stroke.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke
        ..blendMode = stroke.isEraser ? BlendMode.clear : BlendMode.srcOver;

      final smoothPath = _buildSmoothPath(stroke.points);
      if (smoothPath == null) continue;

      // Apply stroke style (texture)
      if (stroke.style == StrokeStyle.dashed) {
        _drawDashedPath(canvas, smoothPath, paint);
      } else if (stroke.style == StrokeStyle.dotted) {
        _drawDottedPath(canvas, smoothPath, paint);
      } else {
        canvas.drawPath(smoothPath, paint);
      }
    }
  }

  void _drawDashedPath(Canvas canvas, Path path, Paint paint) {
    final metrics = path.computeMetrics();
    const dashLength = 10.0;
    const gapLength = 5.0;
    for (final pathMetric in metrics) {
      var distance = 0.0;
      while (distance < pathMetric.length) {
        final start = pathMetric.getTangentForOffset(distance);
        final end = pathMetric.getTangentForOffset(distance + dashLength);
        if (start != null && end != null) {
          canvas.drawLine(start.position, end.position, paint);
        }
        distance += dashLength + gapLength;
      }
    }
  }

  void _drawDottedPath(Canvas canvas, Path path, Paint paint) {
    final metrics = path.computeMetrics();
    const dotSpacing = 8.0;
    for (final pathMetric in metrics) {
      var distance = 0.0;
      while (distance < pathMetric.length) {
        final tangent = pathMetric.getTangentForOffset(distance);
        if (tangent != null) {
          canvas.drawCircle(tangent.position, paint.strokeWidth / 2, paint);
        }
        distance += dotSpacing;
      }
    }
  }

  Path? _buildSmoothPath(List<Offset> points) {
    if (points.isEmpty) return null;
    if (points.length == 1) {
      return Path()..addOval(Rect.fromCircle(center: points.first, radius: 0.5));
    }

    final path = Path();
    path.moveTo(points.first.dx, points.first.dy);

    for (var i = 1; i < points.length; i++) {
      final previous = points[i - 1];
      final current = points[i];
      final midPoint = Offset((previous.dx + current.dx) / 2, (previous.dy + current.dy) / 2);
      path.quadraticBezierTo(previous.dx, previous.dy, midPoint.dx, midPoint.dy);
    }

    // Ensure the path reaches the final point cleanly.
    path.lineTo(points.last.dx, points.last.dy);
    return path;
  }

  @override
  bool shouldRepaint(_StrokePainter oldDelegate) => true;
}

// ─────────────────────────────────────────────
// Tool mode enum
// ─────────────────────────────────────────────
enum ToolMode { none, pen, text, image }

// ─────────────────────────────────────────────
// Main canvas page
// ─────────────────────────────────────────────
class JournalCanvasPage extends StatefulWidget {
  final JournalEntry journal;

  const JournalCanvasPage({super.key, required this.journal});

  @override
  State<JournalCanvasPage> createState() => _JournalCanvasPageState();
}

class _JournalCanvasPageState extends State<JournalCanvasPage> with TickerProviderStateMixin {
  final JournalController _controller = JournalController();
  final GlobalKey _canvasBoundaryKey = GlobalKey();
  late JournalEntry _journal;

  // Animation
  late AnimationController _fadeController;
  late AnimationController _scaleController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  // Elements
  List<JournalElement> _elements = [];
  String? _selectedElementId;
  JournalElement? _clipboardElement;

  // Drawing
  List<DrawnStroke> _strokes = [];
  DrawnStroke? _currentStroke;
  Color _penColor = Colors.black;
  double _penWidth = 4.0;
  bool _isEraser = false;
  StrokeStyle _strokeStyle = StrokeStyle.solid;
  bool _showUploadsPopup = false;
  final List<_UploadProgressItem> _uploadingItems = [];
  int _uploadsRefreshKey = 0;

  // Text tool state
  Color _textColor = Colors.black;
  String _fontFamily = 'Roboto';
  bool _bold = false;
  bool _italic = false;
  bool _underline = false;
  double _fontSize = 18.0;

  // Tool mode
  ToolMode _toolMode = ToolMode.none;

  bool _isSaving = false;
  bool _isDirty = false;

  final _fontOptions = [
    'Roboto',
    'OpenSans',
    'Lato',
    'Playfair Display',
    'Merriweather',
    'Courier New',
    'Georgia',
  ];

  @override
  void initState() {
    super.initState();
    _journal = widget.journal;
    _elements = List.from(_journal.elements);
    _loadStrokes();

    // Initialize animations
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeOut),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.02).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.easeOut),
    );

    _fadeController.forward();
    _scaleController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _scaleController.dispose();
    super.dispose();
  }

  void _loadStrokes() {
    // Load strokes from the drawing element (type == drawing)
    final drawingEls = _elements.where((e) => e.type == JournalElementType.drawing).toList();
    if (drawingEls.isNotEmpty) {
      try {
        final raw = jsonDecode(drawingEls.first.content) as List<dynamic>;
        _strokes = raw.map((m) => DrawnStroke.fromMap(Map<String, dynamic>.from(m))).toList();
      } catch (_) {}
      _elements.removeWhere((e) => e.type == JournalElementType.drawing);
    }
  }

  String _extractJournalText() {
    final textElements = _elements.where((e) => e.type == JournalElementType.text);
    final textContent = textElements.map((e) => e.content.trim()).where((t) => t.isNotEmpty).join('\n');
    return textContent.isNotEmpty ? textContent : 'No additional journal text available.';
  }

  Future<Uint8List?> _captureJournalScreenshot() async {
    try {
      await Future.delayed(const Duration(milliseconds: 50));
      final boundary = _canvasBoundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return null;
      final image = await boundary.toImage(pixelRatio: 1.5);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } catch (e) {
      debugPrint('AI screenshot capture failed: $e');
      return null;
    }
  }

  void _eraserRemoveStrokes(Offset position) {
    // Remove any stroke that the eraser touches
    const eraserRadius = 20.0;
    setState(() {
      _strokes.removeWhere((stroke) {
        return stroke.points.any((point) {
          final distance = (point - position).distance;
          return distance <= eraserRadius;
        });
      });
      _isDirty = true;
    });
  }

  Future<void> _save() async {
    setState(() {
      _isSaving = true;
      _selectedElementId = null;
    });
    try {
      // Capture thumbnail
      String? thumbnailUrl;
      String? lowResThumbnailUrl;
      try {
        await Future.delayed(const Duration(milliseconds: 150)); // Ensure render is complete
        final boundary = _canvasBoundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
        if (boundary != null) {
          final highResImage = await boundary.toImage(pixelRatio: 1.5);
          final highResByteData = await highResImage.toByteData(format: ui.ImageByteFormat.png);
          if (highResByteData != null) {
            final pngBytes = highResByteData.buffer.asUint8List();
            final url = await _controller.uploadJournalThumbnail(pngBytes, _journal.id);
            if (url.isNotEmpty) thumbnailUrl = url;
          }
          
          final lowResImage = await boundary.toImage(pixelRatio: 0.4);
          final lowResByteData = await lowResImage.toByteData(format: ui.ImageByteFormat.png);
          if (lowResByteData != null) {
            final pngBytes = lowResByteData.buffer.asUint8List();
            final url = await _controller.uploadJournalThumbnail(pngBytes, _journal.id, isLowRes: true);
            if (url.isNotEmpty) lowResThumbnailUrl = url;
          }
        }
      } catch (e) {
        debugPrint('CANVAS_SAVE ERROR: Failed to capture thumbnail: $e');
      }

      // Serialize strokes as a drawing element
      final updatedElements = List<JournalElement>.from(
          _elements.where((e) => e.type != JournalElementType.drawing));
      if (_strokes.isNotEmpty) {
        final strokeJson = jsonEncode(_strokes.map((s) => s.toMap()).toList());
        updatedElements.add(JournalElement(
          id: 'drawing_layer',
          type: JournalElementType.drawing,
          content: strokeJson,
          x: 0,
          y: 0,
          width: 1000,
          height: 2000,
        ));
      }
      
      final updated = _journal.copyWith(
        elements: updatedElements,
        thumbnailUrl: thumbnailUrl ?? _journal.thumbnailUrl,
        lowResThumbnailUrl: lowResThumbnailUrl ?? _journal.lowResThumbnailUrl,
      );
      
      await _controller.saveJournal(updated);
      _journal = updated;
      _isDirty = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('Journal saved!'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Theme.of(context).colorScheme.primary,
        ));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ── Text tool ──
  void _addTextElement() async {
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) {
        String input = '';
        return AlertDialog(
          title: const Text('Add Text'),
          content: TextField(
            autofocus: true,
            maxLines: 5,
            decoration: const InputDecoration(hintText: 'Type here...'),
            onChanged: (v) => input = v,
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, input),
              child: const Text('Add'),
            ),
          ],
        );
      },
    );
    if (text == null || text.trim().isEmpty) return;
    setState(() {
      _elements.add(JournalElement(
        id: _controller.generateElementId(),
        type: JournalElementType.text,
        content: text,
        x: 60,
        y: 150,
        width: 240,
        height: 100,
        textColor: _textColor.value.toRadixString(16).padLeft(8, '0'),
        fontFamily: _fontFamily,
        bold: _bold,
        italic: _italic,
        underline: _underline,
        fontSize: _fontSize,
      ));
      _isDirty = true;
    });
  }

  // ── Color picker ──
  void _showColorPicker({
    required Color currentColor,
    required Function(Color) onColorSelected,
  }) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: _ColorWheel(
            currentColor: currentColor,
            onColorSelected: onColorSelected,
          ),
        ),
      ),
    );
  }

  // ── Image tool ──
  ({double width, double height}) _canvasSizeForImage(double width, double height) {
    const maxW = 320.0;
    const maxH = 400.0;
    if (width <= 0 || height <= 0) return (width: 280, height: 200);
    if (width <= maxW && height <= maxH) return (width: width, height: height);
    final scale = math.min(maxW / width, maxH / height);
    return (width: width * scale, height: height * scale);
  }

  void _addImageFromLibrary(UserUploadedImage image) {
    final size = _canvasSizeForImage(image.width, image.height);
    setState(() {
      final element = JournalElement(
        id: _controller.generateElementId(),
        type: JournalElementType.image,
        content: image.imageUrl,
        x: 60,
        y: 200,
        width: size.width,
        height: size.height,
      );
      _elements.add(element);
      _selectedElementId = element.id;
      _isDirty = true;
    });
  }

  Future<void> _pickAndUploadImages() async {
    final picker = ImagePicker();
    final picked = await picker.pickMultiImage(limit: 8);
    if (picked.isEmpty || !mounted) return;

    final batch = picked
        .map(
          (file) => _UploadProgressItem(
            id: _controller.generateElementId(),
            localPath: file.path,
          ),
        )
        .toList();

    setState(() => _uploadingItems.addAll(batch));

    UserUploadedImage? singleUploaded;
    var anyFailed = false;
    for (final item in batch) {
      try {
        final uploaded = await _controller.uploadImageToUserLibrary(
          File(item.localPath),
          onProgress: (progress) {
            if (!mounted) return;
            setState(() => item.progress = progress);
          },
        );
        item.uploadedUrl = uploaded.imageUrl;
        if (batch.length == 1) singleUploaded = uploaded;
      } catch (_) {
        anyFailed = true;
        if (mounted) setState(() => item.failed = true);
      }
    }

    if (!mounted) return;

    setState(() {
      _uploadingItems.removeWhere(
        (item) => batch.any((b) => b.id == item.id && !b.failed),
      );
    });

    if (anyFailed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Upload failed. Check Firebase Storage rules for user_library_images.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }

    if (singleUploaded != null) {
      _addImageFromLibrary(singleUploaded);
    }

    setState(() => _uploadsRefreshKey++);
  }

  void _closeUploadsPanel() {
    setState(() => _showUploadsPopup = false);
  }

  void _deleteSelectedElement() {
    if (_selectedElementId == null) return;
    setState(() {
      _elements.removeWhere((e) => e.id == _selectedElementId);
      _selectedElementId = null;
      _isDirty = true;
    });
  }

  void _updateElement(JournalElement updated) {
    setState(() {
      final i = _elements.indexWhere((e) => e.id == updated.id);
      if (i >= 0) _elements[i] = updated;
      _isDirty = true;
    });
  }

  // ─────────────────────────────
  // Element widget (draggable + resizable + rotatable)
  // ─────────────────────────────
  Widget _buildElement(JournalElement el) {
    final isSelected = _selectedElementId == el.id;

    Widget inner;
    if (el.type == JournalElementType.text) {
      final color = el.textColor != null
          ? Color(int.parse(el.textColor!, radix: 16))
          : Colors.black;
      inner = Text(
        el.content,
        style: TextStyle(
          color: color,
          fontSize: el.fontSize,
          fontWeight: el.bold ? FontWeight.bold : FontWeight.normal,
          fontStyle: el.italic ? FontStyle.italic : FontStyle.normal,
          decoration: el.underline ? TextDecoration.underline : TextDecoration.none,
          fontFamily: el.fontFamily,
        ),
      );
    } else if (el.type == JournalElementType.image) {
      inner = Image.network(
        el.content,
        fit: BoxFit.fill,
        errorBuilder: (_, __, ___) => const Icon(Icons.broken_image),
      );
    } else {
      return const SizedBox.shrink();
    }

    return Positioned(
      left: el.x,
      top: el.y,
      child: GestureDetector(
        onTap: () {
          if (_toolMode == ToolMode.none || _toolMode == ToolMode.image) {
            setState(() => _selectedElementId = isSelected ? null : el.id);
          }
        },
        onPanUpdate: (details) {
          if (_toolMode == ToolMode.pen) return;
          setState(() {
            final i = _elements.indexWhere((e) => e.id == el.id);
            if (i < 0) return;
            _elements[i] = _elements[i].copyWith(
              x: _elements[i].x + details.delta.dx,
              y: _elements[i].y + details.delta.dy,
            );
            _isDirty = true;
          });
        },
        child: Transform.rotate(
          angle: el.rotation,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: el.width,
                height: el.height,
                decoration: BoxDecoration(
                  border: isSelected
                      ? Border.all(color: Theme.of(context).colorScheme.primary, width: 2)
                      : null,
                ),
                child: inner,
              ),
              // Resize handle (bottom-right)
              if (isSelected)
                Positioned(
                  bottom: -20,
                  right: -20,
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onPanUpdate: (d) {
                      final i = _elements.indexWhere((e) => e.id == el.id);
                      if (i < 0) return;
                      final updated = _elements[i].copyWith(
                        width: math.max(60, _elements[i].width + d.delta.dx),
                        height: math.max(40, _elements[i].height + d.delta.dy),
                      );
                      _updateElement(updated);
                    },
                    child: Container(
                      width: 64,
                      height: 64,
                      color: Colors.transparent,
                      alignment: Alignment.center,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.open_in_full, color: Colors.white, size: 18),
                      ),
                    ),
                  ),
                ),
              // Rotate handle (top-right)
              if (isSelected)
                Positioned(
                  top: -20,
                  right: -20,
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onPanUpdate: (d) {
                      final i = _elements.indexWhere((e) => e.id == el.id);
                      if (i < 0) return;
                      final center = Offset(el.x + el.width / 2, el.y + el.height / 2);
                      final angle = math.atan2(
                        d.globalPosition.dy - center.dy,
                        d.globalPosition.dx - center.dx,
                      );
                      _updateElement(_elements[i].copyWith(rotation: angle));
                    },
                    child: Container(
                      width: 64,
                      height: 64,
                      color: Colors.transparent,
                      alignment: Alignment.center,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: const BoxDecoration(
                          color: Color(0xFF5CE1E6),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.rotate_right, color: Colors.white, size: 18),
                      ),
                    ),
                  ),
                ),
              // Delete handle (top-left)
              if (isSelected)
                Positioned(
                  top: -18,
                  left: -18,
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: _deleteSelectedElement,
                    child: Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close, color: Colors.white, size: 16),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ─────────────────────────────
  // Bottom toolbar
  // ─────────────────────────────
  Widget _buildToolbar() {
    switch (_toolMode) {
      case ToolMode.pen:
        return _buildPenToolbar();
      case ToolMode.text:
        return _buildTextToolbar();
      case ToolMode.image:
        return _buildImageToolbar();
      case ToolMode.none:
        return _buildMainToolbar();
    }
  }

  Widget _toolbarWrapper({required List<Widget> children}) {
    final theme = Theme.of(context);
    return Container(
      color: theme.scaffoldBackgroundColor,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: SafeArea(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: children,
        ),
      ),
    );
  }

  Widget _buildMainToolbar() {
    return _toolbarWrapper(children: [
      _ToolButton(
        icon: Icons.edit,
        label: 'Pen',
        onTap: () => setState(() => _toolMode = ToolMode.pen),
      ),
      _ToolButton(
        icon: Icons.text_fields,
        label: 'Text',
        onTap: () => setState(() => _toolMode = ToolMode.text),
      ),
      _ToolButton(
        icon: Icons.image_outlined,
        label: 'Image',
        onTap: () => setState(() => _toolMode = ToolMode.image),
      ),
    ]);
  }

  Widget _buildPenToolbar() {
    final theme = Theme.of(context);
    final iconColor = theme.colorScheme.onSurface;
    final buttonColor = theme.colorScheme.onSurface.withOpacity(0.75);
    return _toolbarWrapper(children: [
      // Back
      IconButton(
        icon: Icon(Icons.chevron_left, color: iconColor),
        onPressed: () => setState(() {
          _toolMode = ToolMode.none;
          _isEraser = false;
        }),
      ),
      // Color picker
      GestureDetector(
        onTap: () {
          _showColorPicker(
            currentColor: _penColor,
            onColorSelected: (color) {
              setState(() {
                _penColor = color;
                _isEraser = false;
              });
              Navigator.pop(context);
            },
          );
        },
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: _penColor,
            shape: BoxShape.circle,
            border: Border.all(color: theme.dividerColor, width: 2),
          ),
        ),
      ),
      // Stroke weight
      PopupMenuButton<double>(
        icon: const Icon(Icons.line_weight, size: 20),
        onSelected: (v) => setState(() => _penWidth = v),
        itemBuilder: (_) => [2.0, 4.0, 8.0, 14.0, 24.0]
            .map((w) => PopupMenuItem(
                  value: w,
                  child: Row(children: [
                    SizedBox(height: 4, width: 60, child: Container(color: theme.colorScheme.onSurface, height: w.clamp(1, 6))),
                    const SizedBox(width: 8),
                    Text('${w.toInt()}px', style: TextStyle(color: theme.colorScheme.onSurface)),
                  ]),
                ))
            .toList(),
      ),
      // Texture/Style
      PopupMenuButton<StrokeStyle>(
        icon: const Icon(Icons.texture, size: 20),
        onSelected: (v) => setState(() => _strokeStyle = v),
        itemBuilder: (_) => [
          PopupMenuItem(
            value: StrokeStyle.solid,
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 3,
                  color: theme.colorScheme.onSurface,
                ),
                const SizedBox(width: 12),
                Text('Solid', style: TextStyle(color: theme.colorScheme.onSurface)),
              ],
            ),
          ),
          PopupMenuItem(
            value: StrokeStyle.dashed,
            child: Row(
              children: [
                SizedBox(
                  width: 40,
                  height: 3,
                  child: CustomPaint(
                    painter: _DashedLinePainter(color: theme.colorScheme.onSurface),
                  ),
                ),
                const SizedBox(width: 12),
                Text('Dashed', style: TextStyle(color: theme.colorScheme.onSurface)),
              ],
            ),
          ),
          PopupMenuItem(
            value: StrokeStyle.dotted,
            child: Row(
              children: [
                SizedBox(
                  width: 40,
                  height: 3,
                  child: CustomPaint(
                    painter: _DottedLinePainter(color: theme.colorScheme.onSurface),
                  ),
                ),
                const SizedBox(width: 12),
                Text('Dotted', style: TextStyle(color: theme.colorScheme.onSurface)),
              ],
            ),
          ),
        ],
      ),
      // Eraser
      GestureDetector(
        onTap: () => setState(() => _isEraser = !_isEraser),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: _isEraser ? const Color(0xFFFF6D2E) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: SvgPicture.asset(
            'assets/eraser-1-svgrepo-com.svg',
            width: 24,
            height: 24,
            colorFilter: ColorFilter.mode(
              _isEraser ? Colors.white : buttonColor,
              BlendMode.srcIn,
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _buildTextToolbar() {
    final theme = Theme.of(context);
    final iconColor = theme.colorScheme.onSurface;
    return _toolbarWrapper(children: [
      // Back
      IconButton(
        icon: Icon(Icons.chevron_left, color: iconColor),
        onPressed: () => setState(() => _toolMode = ToolMode.none),
      ),
      // Add text
      ElevatedButton(
        onPressed: _addTextElement,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFFF6D2E),
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 32),
          padding: const EdgeInsets.symmetric(horizontal: 10),
        ),
        child: const Text('Add Text', style: TextStyle(fontSize: 12)),
      ),
      // Color picker
      GestureDetector(
        onTap: () {
          _showColorPicker(
            currentColor: _textColor,
            onColorSelected: (color) {
              setState(() => _textColor = color);
              Navigator.pop(context);
            },
          );
        },
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: _textColor,
            shape: BoxShape.circle,
            border: Border.all(color: theme.dividerColor, width: 2),
          ),
        ),
      ),
      // Style Options
      PopupMenuButton<int>(
        icon: const Icon(Icons.text_format, size: 24),
        tooltip: 'Text Options',
        itemBuilder: (_) => [
          PopupMenuItem(
            enabled: false,
            child: StatefulBuilder(
              builder: (context, setStateItem) => Row(
                children: [
                  Text('Style:', style: TextStyle(color: theme.colorScheme.onSurface, fontWeight: FontWeight.w600)),
                  const SizedBox(width: 8),
                  _TextStyleButton(Icons.format_bold, _bold, () {
                    setState(() => _bold = !_bold);
                    setStateItem(() {});
                  }),
                  _TextStyleButton(Icons.format_italic, _italic, () {
                    setState(() => _italic = !_italic);
                    setStateItem(() {});
                  }),
                  _TextStyleButton(Icons.format_underline, _underline, () {
                    setState(() => _underline = !_underline);
                    setStateItem(() {});
                  }),
                ],
              ),
            ),
          ),
          PopupMenuItem(
            child: const Text('Change Font'),
            onTap: () async {
              // Workaround for popumenu
              await Future.delayed(const Duration(milliseconds: 10));
              if (mounted) {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Select Font'),
                    content: SizedBox(
                      width: double.maxFinite,
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: _fontOptions.length,
                        itemBuilder: (context, index) {
                          final f = _fontOptions[index];
                          return ListTile(
                            title: Text(f, style: TextStyle(fontFamily: f)),
                            onTap: () {
                              setState(() => _fontFamily = f);
                              Navigator.pop(context);
                            },
                          );
                        },
                      ),
                    ),
                  ),
                );
              }
            },
          ),
          PopupMenuItem(
            child: const Text('Change Size'),
            onTap: () async {
              await Future.delayed(const Duration(milliseconds: 10));
              if (mounted) {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Select Size'),
                    content: SizedBox(
                      width: double.maxFinite,
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: 8,
                        itemBuilder: (context, index) {
                          final sizes = [12.0, 14.0, 16.0, 18.0, 20.0, 24.0, 28.0, 32.0];
                          final s = sizes[index];
                          return ListTile(
                            title: Text('${s.toInt()}pt', style: TextStyle(fontSize: s)),
                            onTap: () {
                              setState(() => _fontSize = s);
                              Navigator.pop(context);
                            },
                          );
                        },
                      ),
                    ),
                  ),
                );
              }
            },
          ),
        ],
      ),
    ]);
  }

  Widget _buildImageToolbar() {
    return _toolbarWrapper(children: [
      // Back
      IconButton(
        icon: const Icon(Icons.chevron_left),
        onPressed: () => setState(() => _toolMode = ToolMode.none),
      ),
      // Upload
      _ToolButton(
        icon: Icons.upload,
        label: 'Upload',
        onTap: () => setState(() => _showUploadsPopup = true),
      ),
      // Copy selected
      _ToolButton(
        icon: Icons.content_copy,
        label: 'Copy',
        color: _selectedElementId != null ? Theme.of(context).colorScheme.onSurface : Colors.grey,
        onTap: _selectedElementId != null ? _copySelectedElement : null,
      ),
      // Paste copied
      _ToolButton(
        icon: Icons.content_paste,
        label: 'Paste',
        color: _clipboardElement != null ? Theme.of(context).colorScheme.onSurface : Colors.grey,
        onTap: _clipboardElement != null ? _pasteCopiedElement : null,
      ),
      // Delete selected
      _ToolButton(
        icon: Icons.delete_outline,
        label: 'Delete',
        color: Colors.red,
        onTap: _selectedElementId != null ? _deleteSelectedElement : null,
      ),
    ]);
  }

  void _copySelectedElement() {
    if (_selectedElementId == null) return;
    final element = _elements.firstWhere((e) => e.id == _selectedElementId);
    // Create a copy with new ID
    final copy = element.copyWith(
      id: _controller.generateElementId(),
      x: element.x + 20,
      y: element.y + 20,
    );
    setState(() {
      _elements.add(copy);
      _clipboardElement = copy;
      _selectedElementId = copy.id;
      _isDirty = true;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Element copied!'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(milliseconds: 1500),
      ),
    );
  }

  void _pasteCopiedElement() {
    if (_clipboardElement == null) return;
    final pasted = _clipboardElement!.copyWith(
      id: _controller.generateElementId(),
      x: _clipboardElement!.x + 24,
      y: _clipboardElement!.y + 24,
    );
    setState(() {
      _elements.add(pasted);
      _selectedElementId = pasted.id;
      _isDirty = true;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Pasted copied element'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(milliseconds: 1500),
      ),
    );
  }

  // ─────────────────────────────
  // Build
  // ─────────────────────────────
  void _editJournalTitle() async {
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) {
        String input = _journal.title;
        return AlertDialog(
          title: const Text('Edit Journal Title'),
          content: TextField(
            autofocus: true,
            controller: TextEditingController(text: _journal.title),
            decoration: const InputDecoration(hintText: 'Enter journal title...'),
            onChanged: (v) => input = v,
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, input),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (result != null && result.isNotEmpty) {
      setState(() {
        _journal = _journal.copyWith(title: result);
        _isDirty = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return WillPopScope(
      onWillPop: () async {
        if (!_isDirty) return true;
        final navigator = Navigator.of(context);
        final bool? shouldPop = await showDialog<bool>(
          context: context,
          builder: (context) {
            return AlertDialog(
              title: const Text('Save changes?'),
              content: const Text('You have unsaved changes. Do you want to save them before leaving?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, true), // pop and discard
                  child: const Text('No', style: TextStyle(color: Colors.red)),
                ),
                ElevatedButton(
                  onPressed: () async {
                    Navigator.pop(context, false);
                    await _save();
                    if (!mounted) return;
                    navigator.pop();
                  },
                  child: const Text('Yes'),
                ),
              ],
            );
          },
        );
        return shouldPop ?? false;
      },
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: theme.scaffoldBackgroundColor,
          elevation: 1,
          leading: IconButton(
            icon: Icon(Icons.arrow_back, color: theme.colorScheme.onSurface),
            onPressed: () => Navigator.maybePop(context),
          ),
          title: GestureDetector(
            onTap: _editJournalTitle,
            child: Text(
              _journal.title.isEmpty ? 'Untitled' : _journal.title,
              style: TextStyle(
                color: theme.colorScheme.onSurface,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
          centerTitle: true,
          actions: [
            if (_isSaving)
              const Padding(
                padding: EdgeInsets.all(16),
                child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else
              TextButton(
                onPressed: _save,
                child: Text('Save', style: TextStyle(color: theme.colorScheme.primary, fontWeight: FontWeight.bold)),
              ),
          ],
        ),
        body: Stack(
          children: [
            Column(
              children: [
                // Canvas area
                Expanded(
                  child: RepaintBoundary(
                    key: _canvasBoundaryKey,
                    child: Container(
                      color: Colors.white, // Strictly white canvas
                      child: Listener(
                        onPointerDown: (e) {
                          if (_toolMode != ToolMode.pen) return;
                          final local = e.localPosition;
                          if (_isEraser) {
                            _eraserRemoveStrokes(local);
                            return;
                          }
                          setState(() {
                            _currentStroke = DrawnStroke(
                              points: [local],
                              color: _penColor,
                              width: _penWidth,
                              isEraser: false,
                              style: _strokeStyle,
                            );
                          });
                        },
                        onPointerMove: (e) {
                          if (_toolMode != ToolMode.pen) return;
                          final local = e.localPosition;
                          if (_isEraser) {
                            // Erase continuously while dragging
                            _eraserRemoveStrokes(local);
                            return;
                          }
                          setState(() {
                            _currentStroke?.points.add(local);
                          });
                        },
                        onPointerUp: (e) {
                          if (_toolMode != ToolMode.pen) return;
                          if (_isEraser) return;
                          setState(() {
                            if (_currentStroke != null) {
                              // finalize stroke; even single-point taps are added
                              _strokes.add(_currentStroke!);
                              _currentStroke = null;
                              _isDirty = true;
                            }
                          });
                        },
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedElementId = null),
                          behavior: HitTestBehavior.opaque,
                          child: Stack(
                            children: [
                              // Drawing layer (behind elements)
                              CustomPaint(
                                painter: _StrokePainter(_strokes, _currentStroke),
                                child: Container(
                                  width: double.infinity,
                                  height: double.infinity,
                                  color: Colors.transparent,
                                ),
                              ),
                              // Positioned elements
                              ..._elements
                                  .where((e) => e.type != JournalElementType.drawing)
                                  .map(_buildElement),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // Divider
                const Divider(height: 1, thickness: 1, color: Color(0xFFEEEEEE)),
                // Dynamic toolbar
                _buildToolbar(),
              ],
            ),
            // Entrance animation overlay
            FadeTransition(
              opacity: _fadeAnimation,
              child: ScaleTransition(
                scale: _scaleAnimation,
                child: IgnorePointer(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withOpacity(0.3),
                          Colors.black.withOpacity(0.1),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // JOY AI Assistant
            JOYAssistantWidget(
              onCaptureScreenshot: _captureJournalScreenshot,
              journalTitle: _journal.title,
              journalText: _extractJournalText(),
              journalDate: _journal.date,
            ),
            if (_showUploadsPopup)
              _UploadsPanel(
                controller: _controller,
                uploadingItems: _uploadingItems,
                refreshKey: _uploadsRefreshKey,
                onClose: _closeUploadsPanel,
                onImageSelected: _addImageFromLibrary,
                onUploadPressed: _pickAndUploadImages,
              ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────
// Upload progress tracking
// ─────────────────────────────
class _UploadProgressItem {
  final String id;
  final String localPath;
  double progress;
  String? uploadedUrl;
  bool failed;

  _UploadProgressItem({
    required this.id,
    required this.localPath,
    this.progress = 0,
    this.uploadedUrl,
    this.failed = false,
  });
}

// ─────────────────────────────
// Uploads side panel
// ─────────────────────────────
class _UploadsPanel extends StatefulWidget {
  final JournalController controller;
  final List<_UploadProgressItem> uploadingItems;
  final int refreshKey;
  final VoidCallback onClose;
  final void Function(UserUploadedImage image) onImageSelected;
  final Future<void> Function() onUploadPressed;

  const _UploadsPanel({
    required this.controller,
    required this.uploadingItems,
    required this.refreshKey,
    required this.onClose,
    required this.onImageSelected,
    required this.onUploadPressed,
  });

  @override
  State<_UploadsPanel> createState() => _UploadsPanelState();
}

class _UploadsPanelState extends State<_UploadsPanel> {
  bool _slideIn = false;
  late Future<List<UserUploadedImage>> _imagesFuture;

  @override
  void initState() {
    super.initState();
    _imagesFuture = widget.controller.getUserUploadedImages();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _slideIn = true);
    });
  }

  @override
  void didUpdateWidget(_UploadsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshKey != widget.refreshKey) {
      _imagesFuture = widget.controller.getUserUploadedImages();
    }
  }

  void _refreshImages() {
    setState(() {
      _imagesFuture = widget.controller.getUserUploadedImages();
    });
  }

  Future<void> _confirmDeleteImage(UserUploadedImage image) async {
    final delete = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete image?'),
        content: const Text(
          'This will permanently remove the image from your library.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Yes'),
          ),
        ],
      ),
    );

    if (delete != true || !mounted) return;

    try {
      await widget.controller.deleteUploadedImage(image.id, image.storagePath);
      if (!mounted) return;
      _refreshImages();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Image deleted'),
          behavior: SnackBarBehavior.floating,
          duration: Duration(milliseconds: 1500),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not delete image'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _close() {
    setState(() => _slideIn = false);
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) widget.onClose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final panelWidth = screenWidth * 0.55;
    final theme = Theme.of(context);

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: _close,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 300),
              opacity: _slideIn ? 1 : 0,
              child: Container(color: Colors.black54),
            ),
          ),
        ),
        AnimatedPositioned(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
          top: 0,
          bottom: 0,
          right: _slideIn ? 0 : -panelWidth,
          width: panelWidth,
          child: Material(
            elevation: 8,
            color: theme.scaffoldBackgroundColor,
            child: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Your Uploads',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: _close,
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: FutureBuilder<List<UserUploadedImage>>(
                      future: _imagesFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting &&
                            !snapshot.hasData) {
                          return const Center(child: CircularProgressIndicator());
                        }

                        if (snapshot.hasError) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Could not load uploads.\nDeploy Firestore rules for user_uploaded_images.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: theme.colorScheme.onSurface.withOpacity(0.6),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  TextButton(
                                    onPressed: () {
                                      setState(() {
                                        _imagesFuture =
                                            widget.controller.getUserUploadedImages();
                                      });
                                    },
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        final uploaded = snapshot.data ?? [];
                        final uploading = widget.uploadingItems;

                        if (uploading.isEmpty && uploaded.isEmpty) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                'No uploads yet.\nTap Upload to add images to your library.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: theme.colorScheme.onSurface.withOpacity(0.6),
                                ),
                              ),
                            ),
                          );
                        }

                        final itemCount = uploading.length + uploaded.length;
                        return GridView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                          ),
                          itemCount: itemCount,
                          itemBuilder: (context, index) {
                            if (index < uploading.length) {
                              return _buildUploadingCard(uploading[index]);
                            }
                            final image = uploaded[index - uploading.length];
                            return _buildUploadedCard(image);
                          },
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: FloatingActionButton.extended(
                      onPressed: widget.onUploadPressed,
                      icon: const Icon(Icons.upload),
                      label: const Text('Upload'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUploadingCard(_UploadProgressItem item) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: AspectRatio(
        aspectRatio: 1,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.file(File(item.localPath), fit: BoxFit.cover),
            Container(color: Colors.black38),
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: item.failed
                    ? const Icon(Icons.error_outline, color: Colors.redAccent, size: 32)
                    : LinearProgressIndicator(
                        value: item.progress > 0 ? item.progress : null,
                        backgroundColor: Colors.white24,
                        color: Colors.white,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUploadedCard(UserUploadedImage image) {
    final dateLabel = DateFormat('MMM d, yyyy').format(image.uploadedAt);
    final thumbRatio = image.width > 0 && image.height > 0
        ? image.width / image.height
        : 1.0;

    return GestureDetector(
      onTap: () => widget.onImageSelected(image),
      onLongPress: () => _confirmDeleteImage(image),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: AspectRatio(
          aspectRatio: thumbRatio.clamp(0.5, 2.0),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.network(
                image.imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: Colors.grey.shade200,
                  child: const Icon(Icons.broken_image),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                  color: Colors.black54,
                  child: Text(
                    dateLabel,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 10),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────
// Helper widgets
// ─────────────────────────────
class _ColorWheel extends StatefulWidget {
  final Color currentColor;
  final Function(Color) onColorSelected;

  const _ColorWheel({
    required this.currentColor,
    required this.onColorSelected,
  });

  @override
  State<_ColorWheel> createState() => _ColorWheelState();
}

class _ColorWheelState extends State<_ColorWheel> {
  late HSVColor _hsvColor;
  late Offset _selectorPosition;

  @override
  void initState() {
    super.initState();
    _hsvColor = HSVColor.fromColor(widget.currentColor);
    _selectorPosition = _hsvToPosition(_hsvColor);
  }

  Offset _hsvToPosition(HSVColor hsv) {
    const radius = 80.0;
    final angle = hsv.hue * math.pi / 180;
    return Offset(
      100 + math.cos(angle) * hsv.saturation * radius,
      100 + math.sin(angle) * hsv.saturation * radius,
    );
  }

  void _updateFromPosition(Offset localPosition) {
    const center = Offset(100, 100);
    const maxRadius = 80.0;
    var dx = localPosition.dx - center.dx;
    var dy = localPosition.dy - center.dy;
    var distance = math.sqrt(dx * dx + dy * dy);
    final clamped = math.min(distance, maxRadius);
    var angle = math.atan2(dy, dx);
    if (angle < 0) angle += 2 * math.pi;

    setState(() {
      _selectorPosition = center + Offset(math.cos(angle) * clamped, math.sin(angle) * clamped);
      _hsvColor = HSVColor.fromAHSV(
        1.0,
        angle * 180 / math.pi,
        (clamped / maxRadius).clamp(0.0, 1.0),
        _hsvColor.value,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hexValue = '#${_hsvColor.toColor().value.toRadixString(16).padLeft(8, '0').toUpperCase()}';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Select Color',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 20),

        // Color wheel
        SizedBox(
          width: 220,
          height: 220,
          child: Stack(
            children: [
              GestureDetector(
                onPanDown: (details) => _updateFromPosition(details.localPosition),
                onPanUpdate: (details) => _updateFromPosition(details.localPosition),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: SweepGradient(
                      colors: List.generate(
                        360,
                        (index) => HSVColor.fromAHSV(1.0, index.toDouble(), 1.0, 1.0).toColor(),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: _selectorPosition.dx - 14,
                top: _selectorPosition.dy - 14,
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _hsvColor.toColor(),
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.25),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),
        Text(hexValue, style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.8), fontWeight: FontWeight.w500)),
        const SizedBox(height: 16),

        // Brightness slider
        Column(
          children: [
            Text('Brightness', style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface.withOpacity(0.7))),
            const SizedBox(height: 8),
            SliderTheme(
              data: SliderThemeData(
                trackHeight: 4,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
              ),
              child: Slider(
                value: _hsvColor.value,
                onChanged: (value) {
                  setState(() {
                    _hsvColor = _hsvColor.withValue(value);
                    _selectorPosition = _hsvToPosition(_hsvColor);
                  });
                },
                activeColor: theme.colorScheme.primary,
                inactiveColor: theme.colorScheme.onSurface.withOpacity(0.2),
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        // Preview and actions
        Container(
          width: double.infinity,
          height: 60,
          decoration: BoxDecoration(
            color: _hsvColor.toColor(),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.dividerColor, width: 1),
          ),
        ),

        const SizedBox(height: 20),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.colorScheme.surface,
                foregroundColor: theme.colorScheme.onSurface,
              ),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                widget.onColorSelected(_hsvColor.toColor());
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: theme.colorScheme.onPrimary,
              ),
              child: const Text('Select'),
            ),
          ],
        ),
      ],
    );
  }
}

class _ToolButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;

  const _ToolButton({required this.icon, required this.label, this.onTap, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.onSurface;
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.3 : 1,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: c, size: 24),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 10, color: c)),
          ],
        ),
      ),
    );
  }
}

class _TextStyleButton extends StatelessWidget {
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  const _TextStyleButton(this.icon, this.active, this.onTap);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFFF6D2E) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(icon, size: 18, color: active ? Colors.white : Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
      ),
    );
  }
}

// ─────────────────────────────
// Helper painters for dashed/dotted lines
// ─────────────────────────────
class _DashedLinePainter extends CustomPainter {
  final Color color;

  _DashedLinePainter({this.color = Colors.black});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2;
    const dashLength = 5.0;
    const gapLength = 3.0;
    var distance = 0.0;
    while (distance < size.width) {
      canvas.drawLine(
        Offset(distance, size.height / 2),
        Offset(distance + dashLength, size.height / 2),
        paint,
      );
      distance += dashLength + gapLength;
    }
  }

  @override
  bool shouldRepaint(_DashedLinePainter oldDelegate) => false;
}

class _DottedLinePainter extends CustomPainter {
  final Color color;

  _DottedLinePainter({this.color = Colors.black});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2;
    const dotSpacing = 4.0;
    var distance = 0.0;
    while (distance < size.width) {
      canvas.drawCircle(Offset(distance, size.height / 2), 1.5, paint);
      distance += dotSpacing;
    }
  }

  @override
  bool shouldRepaint(_DottedLinePainter oldDelegate) => false;
}
