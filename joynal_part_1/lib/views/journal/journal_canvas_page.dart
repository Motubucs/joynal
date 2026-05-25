import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import '../../controllers/journal_controller.dart';
import '../../models/journal_model.dart';
import '../../models/journal_element.dart';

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
      if (stroke.points.length < 2) continue;
      final paint = Paint()
        ..color = stroke.isEraser ? const Color(0xFFFAF9F6) : stroke.color
        ..strokeWidth = stroke.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke
        ..blendMode = stroke.isEraser ? BlendMode.clear : BlendMode.srcOver;

      final path = Path()..moveTo(stroke.points.first.dx, stroke.points.first.dy);
      for (int i = 1; i < stroke.points.length; i++) {
        path.lineTo(stroke.points[i].dx, stroke.points[i].dy);
      }

      // Apply stroke style (texture)
      if (stroke.style == StrokeStyle.dashed) {
        _drawDashedPath(canvas, path, paint);
      } else if (stroke.style == StrokeStyle.dotted) {
        _drawDottedPath(canvas, path, paint);
      } else {
        canvas.drawPath(path, paint);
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

  // Drawing
  List<DrawnStroke> _strokes = [];
  DrawnStroke? _currentStroke;
  Color _penColor = Colors.black;
  double _penWidth = 4.0;
  bool _isEraser = false;
  StrokeStyle _strokeStyle = StrokeStyle.solid;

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
    setState(() => _isSaving = true);
    try {
      // Capture thumbnail
      String? thumbnailUrl;
      try {
        final boundary = _canvasBoundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
        if (boundary != null) {
          final image = await boundary.toImage(pixelRatio: 1.0);
          final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
          if (byteData != null) {
            final pngBytes = byteData.buffer.asUint8List();
            thumbnailUrl = await _controller.uploadJournalThumbnail(pngBytes, _journal.id);
          }
        }
      } catch (e) {
        debugPrint('Failed to capture thumbnail: $e');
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
  Future<void> _addImageElement() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    // Show uploading indicator
    setState(() => _isSaving = true);
    try {
      final url = await _controller.uploadJournalImage(File(picked.path), _journal.id);
      setState(() {
        _elements.add(JournalElement(
          id: _controller.generateElementId(),
          type: JournalElementType.image,
          content: url,
          x: 60,
          y: 200,
          width: 280,
          height: 200,
        ));
        _isDirty = true;
      });
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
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
                  bottom: -10,
                  right: -10,
                  child: GestureDetector(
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
                      width: 20,
                      height: 20,
                      decoration: const BoxDecoration(
                        color: Color(0xFF8C52FF),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.open_in_full, color: Colors.white, size: 12),
                    ),
                  ),
                ),
              // Rotate handle (top-right)
              if (isSelected)
                Positioned(
                  top: -10,
                  right: -10,
                  child: GestureDetector(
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
                      width: 20,
                      height: 20,
                      decoration: const BoxDecoration(
                        color: Color(0xFF5CE1E6),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.rotate_right, color: Colors.white, size: 12),
                    ),
                  ),
                ),
              // Delete handle (top-left)
              if (isSelected)
                Positioned(
                  top: -10,
                  left: -10,
                  child: GestureDetector(
                    onTap: _deleteSelectedElement,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close, color: Colors.white, size: 12),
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
    return _toolbarWrapper(children: [
      // Back
      IconButton(
        icon: const Icon(Icons.chevron_left),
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
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: _penColor,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.grey.shade400, width: 2),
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
                    SizedBox(height: 4, width: 60, child: Container(color: Colors.black, height: w.clamp(1, 6))),
                    const SizedBox(width: 8),
                    Text('${w.toInt()}px'),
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
                  color: Colors.black,
                ),
                const SizedBox(width: 12),
                const Text('Solid'),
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
                    painter: _DashedLinePainter(),
                  ),
                ),
                const SizedBox(width: 12),
                const Text('Dashed'),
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
                    painter: _DottedLinePainter(),
                  ),
                ),
                const SizedBox(width: 12),
                const Text('Dotted'),
              ],
            ),
          ),
        ],
      ),
      // Eraser
      GestureDetector(
        onTap: () => setState(() => _isEraser = !_isEraser),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: _isEraser ? const Color(0xFF8C52FF) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(Icons.cleaning_services, color: _isEraser ? Colors.white : Colors.black54),
        ),
      ),
    ]);
  }

  Widget _buildTextToolbar() {
    return _toolbarWrapper(children: [
      // Back
      IconButton(
        icon: const Icon(Icons.chevron_left),
        onPressed: () => setState(() => _toolMode = ToolMode.none),
      ),
      // Add text
      ElevatedButton(
        onPressed: _addTextElement,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF8C52FF),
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
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: _textColor,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.grey.shade400, width: 2),
          ),
        ),
      ),
      // Font Family
      PopupMenuButton<String>(
        icon: const Icon(Icons.font_download, size: 20),
        onSelected: (v) => setState(() => _fontFamily = v),
        itemBuilder: (_) => _fontOptions
            .map((f) => PopupMenuItem(
                  value: f,
                  child: Text(f, style: TextStyle(fontFamily: f, fontSize: 12)),
                ))
            .toList(),
      ),
      // Font Size
      PopupMenuButton<double>(
        icon: const Icon(Icons.text_increase, size: 20),
        onSelected: (v) => setState(() => _fontSize = v),
        itemBuilder: (_) => [12.0, 14.0, 16.0, 18.0, 20.0, 24.0, 28.0, 32.0]
            .map((s) => PopupMenuItem(
                  value: s,
                  child: Text('${s.toInt()}pt', style: TextStyle(fontSize: s)),
                ))
            .toList(),
      ),
      // Bold
      _TextStyleButton(Icons.format_bold, _bold, () => setState(() => _bold = !_bold)),
      // Italic
      _TextStyleButton(Icons.format_italic, _italic, () => setState(() => _italic = !_italic)),
      // Underline
      _TextStyleButton(Icons.format_underline, _underline, () => setState(() => _underline = !_underline)),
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
      _ToolButton(icon: Icons.upload, label: 'Upload', onTap: _addImageElement),
      // Copy selected
      _ToolButton(
        icon: Icons.content_copy,
        label: 'Copy',
        color: _selectedElementId != null ? Colors.black87 : Colors.grey,
        onTap: _selectedElementId != null ? _copySelectedElement : null,
      ),
      // Paste (placeholder - would need clipboard integration)
      _ToolButton(
        icon: Icons.content_paste,
        label: 'Paste',
        onTap: null, // Can be implemented with proper clipboard handling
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
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 1,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: theme.colorScheme.onSurface),
          onPressed: () async {
            if (_isDirty) await _save();
            if (mounted) Navigator.of(context).pop();
          },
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
                    color: theme.scaffoldBackgroundColor, // Ensure background is captured
                    child: GestureDetector(
                  onTap: () => setState(() => _selectedElementId = null),
                  onPanStart: _toolMode == ToolMode.pen
                  ? (d) {
                      if (_isEraser) {
                        _eraserRemoveStrokes(d.localPosition);
                      } else {
                        setState(() {
                          _currentStroke = DrawnStroke(
                            points: [d.localPosition],
                            color: _penColor,
                            width: _penWidth,
                            isEraser: false,
                            style: _strokeStyle,
                          );
                        });
                      }
                    }
                  : null,
              onPanUpdate: _toolMode == ToolMode.pen
                  ? (d) {
                      if (_isEraser) {
                        _eraserRemoveStrokes(d.localPosition);
                      } else {
                        setState(() {
                          _currentStroke?.points.add(d.localPosition);
                        });
                      }
                    }
                  : null,
              onPanEnd: _toolMode == ToolMode.pen
                  ? (_) {
                      if (!_isEraser) {
                        setState(() {
                          if (_currentStroke != null) {
                            _strokes.add(_currentStroke!);
                            _currentStroke = null;
                            _isDirty = true;
                          }
                        });
                      }
                    }
                  : null,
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
        ],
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

  @override
  void initState() {
    super.initState();
    _hsvColor = HSVColor.fromColor(widget.currentColor);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Select Color',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 20),
        
        // Color wheel
        Container(
          width: 200,
          height: 200,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: SweepGradient(
              colors: [
                Colors.red,
                Colors.orange,
                Colors.yellow,
                Colors.green,
                Colors.cyan,
                Colors.blue,
                Colors.purple,
                Colors.pink,
                Colors.red,
              ],
            ),
          ),
          child: GestureDetector(
            onPanUpdate: (details) {
              final center = Offset(100, 100);
              final pos = details.localPosition;
              final angle = (math.atan2(pos.dy - center.dy, pos.dx - center.dx) + math.pi) / (2 * math.pi);
              final dx = pos.dx - center.dx;
              final dy = pos.dy - center.dy;
              final distance = math.sqrt(dx * dx + dy * dy) / 100;
              
              setState(() {
                _hsvColor = HSVColor.fromAHSV(
                  1.0,
                  (angle * 360) % 360,
                  math.min(1.0, distance),
                  _hsvColor.value,
                );
              });
            },
            child: Center(
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _hsvColor.toColor(),
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.3),
                      blurRadius: 4,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        
        const SizedBox(height: 20),
        
        // Brightness slider
        Column(
          children: [
            const Text(
              'Brightness',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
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
                  });
                },
                activeColor: const Color(0xFF8C52FF),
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
            border: Border.all(color: Colors.grey.shade300, width: 1),
          ),
        ),
        
        const SizedBox(height: 20),
        
        // Action buttons
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.grey.shade300,
                foregroundColor: Colors.black87,
              ),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                widget.onColorSelected(_hsvColor.toColor());
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF8C52FF),
                foregroundColor: Colors.white,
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
    final c = color ?? Colors.black87;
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
          color: active ? const Color(0xFF8C52FF) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(icon, size: 18, color: active ? Colors.white : Colors.black54),
      ),
    );
  }
}

// ─────────────────────────────
// Helper painters for dashed/dotted lines
// ─────────────────────────────
class _DashedLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black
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
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black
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
