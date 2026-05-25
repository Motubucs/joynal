enum JournalElementType { text, image, drawing }

class JournalElement {
  String id;
  JournalElementType type;
  String content; // text string, image URL, or JSON-encoded stroke list
  double x;
  double y;
  double width;
  double height;
  double rotation; // radians

  // Text-specific styling
  String? textColor;
  String? fontFamily;
  bool bold;
  bool italic;
  bool underline;
  double fontSize;

  // Drawing-specific
  String? strokeColor;
  double strokeWidth;

  JournalElement({
    required this.id,
    required this.type,
    required this.content,
    this.x = 50.0,
    this.y = 50.0,
    this.width = 200.0,
    this.height = 100.0,
    this.rotation = 0.0,
    this.textColor,
    this.fontFamily,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.fontSize = 16.0,
    this.strokeColor,
    this.strokeWidth = 3.0,
  });

  factory JournalElement.fromMap(Map<String, dynamic> map) {
    return JournalElement(
      id: map['id'] ?? '',
      type: JournalElementType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => JournalElementType.text,
      ),
      content: map['content'] ?? '',
      x: (map['x'] as num?)?.toDouble() ?? 50.0,
      y: (map['y'] as num?)?.toDouble() ?? 50.0,
      width: (map['width'] as num?)?.toDouble() ?? 200.0,
      height: (map['height'] as num?)?.toDouble() ?? 100.0,
      rotation: (map['rotation'] as num?)?.toDouble() ?? 0.0,
      textColor: map['textColor'],
      fontFamily: map['fontFamily'],
      bold: map['bold'] ?? false,
      italic: map['italic'] ?? false,
      underline: map['underline'] ?? false,
      fontSize: (map['fontSize'] as num?)?.toDouble() ?? 16.0,
      strokeColor: map['strokeColor'],
      strokeWidth: (map['strokeWidth'] as num?)?.toDouble() ?? 3.0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type.name,
      'content': content,
      'x': x,
      'y': y,
      'width': width,
      'height': height,
      'rotation': rotation,
      'textColor': textColor,
      'fontFamily': fontFamily,
      'bold': bold,
      'italic': italic,
      'underline': underline,
      'fontSize': fontSize,
      'strokeColor': strokeColor,
      'strokeWidth': strokeWidth,
    };
  }

  JournalElement copyWith({
    String? id,
    JournalElementType? type,
    String? content,
    double? x,
    double? y,
    double? width,
    double? height,
    double? rotation,
    String? textColor,
    String? fontFamily,
    bool? bold,
    bool? italic,
    bool? underline,
    double? fontSize,
    String? strokeColor,
    double? strokeWidth,
  }) {
    return JournalElement(
      id: id ?? this.id,
      type: type ?? this.type,
      content: content ?? this.content,
      x: x ?? this.x,
      y: y ?? this.y,
      width: width ?? this.width,
      height: height ?? this.height,
      rotation: rotation ?? this.rotation,
      textColor: textColor ?? this.textColor,
      fontFamily: fontFamily ?? this.fontFamily,
      bold: bold ?? this.bold,
      italic: italic ?? this.italic,
      underline: underline ?? this.underline,
      fontSize: fontSize ?? this.fontSize,
      strokeColor: strokeColor ?? this.strokeColor,
      strokeWidth: strokeWidth ?? this.strokeWidth,
    );
  }
}
