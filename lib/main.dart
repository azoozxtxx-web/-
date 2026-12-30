import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  runApp(const PhotoStudioApp());
}

class PhotoStudioApp extends StatelessWidget {
  const PhotoStudioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'استوديو التصميم',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF121212),
        colorScheme: const ColorScheme.dark(primary: Colors.cyanAccent),
      ),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: EditorScreen(),
      ),
    );
  }
}

class DrawingStroke {
  final List<Offset> points;
  final Color color;
  final double width;

  DrawingStroke({
    required this.points,
    required this.color,
    required this.width,
  });
}

class TextItem {
  String text;
  Offset position;
  Color color;
  double fontSize;

  TextItem({
    required this.text,
    required this.position,
    required this.color,
    required this.fontSize,
  });
}

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  final GlobalKey _canvasKey = GlobalKey();
  final ImagePicker _picker = ImagePicker();

  File? _imageFile;
  int _selectedTool = 0; // 0: فلاتر, 1: تعديل, 2: فرشاة, 3: نص

  // إعدادات الفلاتر والإضاءة
  String _selectedFilter = 'أصلي';
  double _brightness = 0.0; // -100 إلى 100
  double _contrast = 1.0;   // 0.5 إلى 2.0

  // إعدادات الفرشاة
  final List<DrawingStroke> _strokes = [];
  Color _brushColor = Colors.redAccent;
  double _brushWidth = 5.0;

  // إعدادات النصوص
  final List<TextItem> _texts = [];
  Color _textColor = Colors.white;
  double _textSize = 28.0;

  final List<Color> _palette = [
    Colors.white,
    Colors.black,
    Colors.redAccent,
    Colors.cyanAccent,
    Colors.amber,
    Colors.greenAccent,
    Colors.purpleAccent,
    Colors.orangeAccent,
  ];

  final Map<String, List<double>> _filters = {
    'أصلي': [
      1, 0, 0, 0, 0,
      0, 1, 0, 0, 0,
      0, 0, 1, 0, 0,
      0, 0, 0, 1, 0,
    ],
    'أبيض وأسود': [
      0.2126, 0.7152, 0.0722, 0, 0,
      0.2126, 0.7152, 0.0722, 0, 0,
      0.2126, 0.7152, 0.0722, 0, 0,
      0, 0, 0, 1, 0,
    ],
    'سيبيا': [
      0.393, 0.769, 0.189, 0, 0,
      0.349, 0.686, 0.168, 0, 0,
      0.272, 0.534, 0.131, 0, 0,
      0, 0, 0, 1, 0,
    ],
    'دافئ': [
      1.2, 0, 0, 0, 10,
      0, 1.05, 0, 0, 0,
      0, 0, 0.85, 0, 0,
      0, 0, 0, 1, 0,
    ],
    'عكس': [
      -1, 0, 0, 0, 255,
      0, -1, 0, 0, 255,
      0, 0, -1, 0, 255,
      0, 0, 0, 1, 0,
    ],
  };

  List<double> _brightnessContrastMatrix() {
    final double t = (1.0 - _contrast) * 128.0 + _brightness;
    return [
      _contrast, 0, 0, 0, t,
      0, _contrast, 0, 0, t,
      0, 0, _contrast, 0, t,
      0, 0, 0, 1, 0,
    ];
  }

  Future<void> _pickImage() async {
    final XFile? picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked != null) {
      setState(() {
        _imageFile = File(picked.path);
      });
    }
  }

  Future<void> _saveImage() async {
    try {
      final boundary =
          _canvasKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;

      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;

      final Uint8List pngBytes = byteData.buffer.asUint8List();
      final dir = await getApplicationDocumentsDirectory();
      final filePath =
          '${dir.path}/design_${DateTime.now().millisecondsSinceEpoch}.png';
      await File(filePath).writeAsBytes(pngBytes);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم حفظ التصميم بنجاح في:\n$filePath')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء الحفظ: $e')),
      );
    }
  }

  void _showAddTextDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إضافة نص للتصميم'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'اكتب النص هنا...'),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                setState(() {
                  _texts.add(TextItem(
                    text: controller.text.trim(),
                    position: const Offset(100, 150),
                    color: _textColor,
                    fontSize: _textSize,
                  ));
                });
              }
              Navigator.pop(context);
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('استوديو التصميم'),
        backgroundColor: const Color(0xFF1E1E1E),
        actions: [
          IconButton(
            icon: const Icon(Icons.undo),
            tooltip: 'تراجع عن الرسم',
            onPressed: _strokes.isEmpty
                ? null
                : () => setState(() => _strokes.removeLast()),
          ),
          IconButton(
            icon: const Icon(Icons.add_photo_alternate),
            tooltip: 'اختر صورة',
            onPressed: _pickImage,
          ),
          IconButton(
            icon: const Icon(Icons.save_alt, color: Colors.cyanAccent),
            tooltip: 'حفظ التصميم',
            onPressed: _saveImage,
          ),
        ],
      ),
      body: Column(
        children: [
          // مساحة العمل والتصميم
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: RepaintBoundary(
                  key: _canvasKey,
                  child: ClipRect(
                    child: Container(
                      width: double.infinity,
                      height: double.infinity,
                      color: Colors.white,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          // طبقة الصورة والفلاتر
                          ColorFiltered(
                            colorFilter: ColorFilter.matrix(
                                _brightnessContrastMatrix()),
                            child: ColorFiltered(
                              colorFilter: ColorFilter.matrix(
                                  _filters[_selectedFilter]!),
                              child: _imageFile != null
                                  ? Image.file(_imageFile!, fit: BoxFit.contain)
                                  : const Center(
                                      child: Text(
                                        'اضغط على أيقونة الصورة بالأعلى للاستيراد\nأو ابدأ الرسم مباشرة',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                            color: Colors.black54, fontSize: 16),
                                      ),
                                    ),
                            ),
                          ),

                          // طبقة الرسم بالفرشاة
                          GestureDetector(
                            onPanStart: _selectedTool == 2
                                ? (details) {
                                    setState(() {
                                      _strokes.add(DrawingStroke(
                                        points: [details.localPosition],
                                        color: _brushColor,
                                        width: _brushWidth,
                                      ));
                                    });
                                  }
                                : null,
                            onPanUpdate: _selectedTool == 2
                                ? (details) {
                                    setState(() {
                                      _strokes.last.points
                                          .add(details.localPosition);
                                    });
                                  }
                                : null,
                            child: CustomPaint(
                              painter: _DrawingPainter(_strokes),
                              size: Size.infinite,
                            ),
                          ),

                          // طبقة النصوص القابلة للسحب
                          ..._texts.map((item) => Positioned(
                                left: item.position.dx,
                                top: item.position.dy,
                                child: GestureDetector(
                                  onPanUpdate: (details) {
                                    setState(() {
                                      item.position += details.delta;
                                    });
                                  },
                                  child: Text(
                                    item.text,
                                    style: TextStyle(
                                      color: item.color,
                                      fontSize: item.fontSize,
                                      fontWeight: FontWeight.bold,
                                      shadows: const [
                                        Shadow(
                                            blurRadius: 4,
                                            color: Colors.black87,
                                            offset: Offset(1, 1)),
                                      ],
                                    ),
                                  ),
                                ),
                              )),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // لوحة التحكم بالأداة المختارة
          Container(
            color: const Color(0xFF1E1E1E),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
            child: _buildToolPanel(),
          ),

          // شريط الأدوات السفلي
          BottomNavigationBar(
            backgroundColor: const Color(0xFF181818),
            selectedItemColor: Colors.cyanAccent,
            unselectedItemColor: Colors.grey,
            type: BottomNavigationBarType.fixed,
            currentIndex: _selectedTool,
            onTap: (index) => setState(() => _selectedTool = index),
            items: const [
              BottomNavigationBarItem(
                  icon: Icon(Icons.auto_fix_high), label: 'فلاتر'),
              BottomNavigationBarItem(icon: Icon(Icons.tune), label: 'تعديل'),
              BottomNavigationBarItem(icon: Icon(Icons.brush), label: 'فرشاة'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.text_fields), label: 'نص'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildToolPanel() {
    switch (_selectedTool) {
      case 0: // الفلاتر
        return SizedBox(
          height: 50,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: _filters.keys.map((name) {
              final isSelected = _selectedFilter == name;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: ChoiceChip(
                  label: Text(name),
                  selected: isSelected,
                  onSelected: (_) => setState(() => _selectedFilter = name),
                ),
              );
            }).toList(),
          ),
        );

      case 1: // السطوع والتباين
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Text('السطوع'),
                Expanded(
                  child: Slider(
                    value: _brightness,
                    min: -100,
                    max: 100,
                    onChanged: (v) => setState(() => _brightness = v),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                const Text('التباين'),
                Expanded(
                  child: Slider(
                    value: _contrast,
                    min: 0.5,
                    max: 2.0,
                    onChanged: (v) => setState(() => _contrast = v),
                  ),
                ),
              ],
            ),
          ],
        );

      case 2: // الفرشاة
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: _palette.map((color) {
                return GestureDetector(
                  onTap: () => setState(() => _brushColor = color),
                  child: CircleAvatar(
                    radius: _brushColor == color ? 14 : 11,
                    backgroundColor: color,
                  ),
                );
              }).toList(),
            ),
            Row(
              children: [
                const Text('الحجم'),
                Expanded(
                  child: Slider(
                    value: _brushWidth,
                    min: 2,
                    max: 30,
                    onChanged: (v) => setState(() => _brushWidth = v),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _strokes.clear()),
                  child: const Text('مسح الكل'),
                ),
              ],
            ),
          ],
        );

      case 3: // النصوص
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ElevatedButton.icon(
                  onPressed: _showAddTextDialog,
                  icon: const Icon(Icons.add),
                  label: const Text('إضافة نص'),
                ),
                TextButton(
                  onPressed: () => setState(() => _texts.clear()),
                  child: const Text('حذف النصوص'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: _palette.map((color) {
                return GestureDetector(
                  onTap: () => setState(() => _textColor = color),
                  child: CircleAvatar(
                    radius: _textColor == color ? 14 : 11,
                    backgroundColor: color,
                  ),
                );
              }).toList(),
            ),
          ],
        );

      default:
        return const SizedBox.shrink();
    }
  }
}

class _DrawingPainter extends CustomPainter {
  final List<DrawingStroke> strokes;
  _DrawingPainter(this.strokes);

  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in strokes) {
      final paint = Paint()
        ..color = stroke.color
        ..strokeWidth = stroke.width
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      for (int i = 0; i < stroke.points.length - 1; i++) {
        canvas.drawLine(stroke.points[i], stroke.points[i + 1], paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DrawingPainter oldDelegate) => true;
}
