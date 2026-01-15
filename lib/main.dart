import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Panoya kopyalamak için
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'package:image_cropper/image_cropper.dart';

void main() {
  // Durum çubuğunu (şarj, saat vs.) şeffaf yapıp ikonları beyaz yapalım
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));
  runApp(const PixMapApp());
}

class PixMapApp extends StatelessWidget {
  const PixMapApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PixMap',
      debugShowCheckedModeBanner: false,
      // --- TEMA AYARLARI (MODERN DARK MODE) ---
      theme: ThemeData(
        brightness: Brightness.dark, // Tüm metinleri otomatik beyaza çevirir
        scaffoldBackgroundColor: const Color(0xFF121212), // Çok koyu gri zemin
        primaryColor: Colors.tealAccent,
        useMaterial3: true,

        // AppBar Teması
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1E1E1E),
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2
          ),
          iconTheme: IconThemeData(color: Colors.white),
        ),

        // Input (Yazı Alanı) Teması
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF2C2C2C), // Input içi rengi
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: Colors.tealAccent, width: 2),
          ),
          labelStyle: const TextStyle(color: Colors.grey),
          prefixIconColor: Colors.grey,
        ),

        // Buton Teması
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.tealAccent[700],
            foregroundColor: Colors.white,
            elevation: 8,
            shadowColor: Colors.tealAccent.withOpacity(0.4),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  File? _selectedImage;
  img.Image? _pixelatedImage;

  final TextEditingController _widthCtrl = TextEditingController(text: "50");
  final TextEditingController _heightCtrl = TextEditingController(text: "50");
  final ImagePicker _picker = ImagePicker();

  bool _isLoading = false;
  bool _showGrid = true;
  Color? _selectedColor;
  String? _selectedCoordinate;

  // --- 1. RESİM SEÇME ---
  Future<void> _pickImage() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      setState(() {
        _selectedImage = File(image.path);
        _pixelatedImage = null;
      });
    }
  }

  // --- 2. RESİM KIRPMA (ORAN KİLİTLİ) ---
  Future<void> _cropImage() async {
    if (_selectedImage == null) return;

    double targetW = double.tryParse(_widthCtrl.text) ?? 1.0;
    double targetH = double.tryParse(_heightCtrl.text) ?? 1.0;

    CroppedFile? croppedFile = await ImageCropper().cropImage(
      sourcePath: _selectedImage!.path,
      aspectRatio: CropAspectRatio(ratioX: targetW, ratioY: targetH),
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Alanı Belirle',
          toolbarColor: const Color(0xFF1E1E1E), // Dark Toolbar
          toolbarWidgetColor: Colors.white,
          statusBarColor: const Color(0xFF121212),
          backgroundColor: const Color(0xFF121212),
          activeControlsWidgetColor: Colors.tealAccent,
          lockAspectRatio: true,
          hideBottomControls: true,
          initAspectRatio: CropAspectRatioPreset.original,
        ),
        IOSUiSettings(
          title: 'Alanı Belirle',
          aspectRatioLockEnabled: true,
          resetAspectRatioEnabled: false,
        ),
      ],
    );

    if (croppedFile != null) {
      setState(() {
        _selectedImage = File(croppedFile.path);
        _pixelatedImage = null;
      });
    }
  }

  // --- 3. DÖNÜŞTÜRME (FIXED) ---
  Future<void> _processImage() async {
    if (_selectedImage == null) return;

    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);
    await Future.delayed(const Duration(milliseconds: 100));

    try {
      int targetW = int.tryParse(_widthCtrl.text) ?? 50;
      int targetH = int.tryParse(_heightCtrl.text) ?? 50;

      Uint8List bytes = await _selectedImage!.readAsBytes();
      img.Image? original = img.decodeImage(bytes);

      if (original != null) {
        original = img.bakeOrientation(original); // Yön düzeltme

        img.Image resized = img.copyResize(
          original,
          width: targetW,
          height: targetH,
          maintainAspect: false, // Oran zorlama
          interpolation: img.Interpolation.linear,
        );

        setState(() {
          _pixelatedImage = resized;
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Hata: $e")));
    }
  }

  // --- TEMİZLEME ---
  void _reset() {
    setState(() {
      _pixelatedImage = null;
      _selectedColor = null;
      _selectedCoordinate = null;
    });
  }

  void _clearImage() {
    setState(() {
      _selectedImage = null;
      _pixelatedImage = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    bool isResultMode = _pixelatedImage != null;

    return Scaffold(
      appBar: AppBar(
        leading: isResultMode
            ? IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
            onPressed: _reset
        )
            : null,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.grid_4x4, color: Colors.tealAccent), // Logo ikonu
            const SizedBox(width: 8),
            Text(isResultMode ? "Harita" : "PixMap", style: const TextStyle(fontFamily: 'monospace')),
          ],
        ),
      ),
      body: isResultMode ? _buildResultUI() : _buildSetupUI(),
    );
  }

  // --- ARAYÜZ 1: MODERN SETUP EKRANI ---
  Widget _buildSetupUI() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            // Resim Alanı
            GestureDetector(
              onTap: _selectedImage == null ? _pickImage : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                height: 300,
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E1E),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                      color: _selectedImage == null ? Colors.grey[800]! : Colors.tealAccent.withOpacity(0.5),
                      width: 2
                  ),
                  image: _selectedImage != null
                      ? DecorationImage(image: FileImage(_selectedImage!), fit: BoxFit.contain) // Contain ile resmi sığdır
                      : null,
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.5),
                        blurRadius: 20,
                        offset: const Offset(0, 10)
                    )
                  ],
                ),
                child: _selectedImage == null
                    ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_photo_alternate_rounded, size: 64, color: Colors.grey[700]),
                    const SizedBox(height: 15),
                    Text(
                        "Görsel Yüklemek İçin Dokun",
                        style: TextStyle(color: Colors.grey[600], fontWeight: FontWeight.bold)
                    ),
                  ],
                )
                    : Stack(
                  children: [
                    Positioned(
                      top: 10, right: 10,
                      child: IconButton.filled(
                        icon: const Icon(Icons.close, color: Colors.white),
                        style: IconButton.styleFrom(backgroundColor: Colors.redAccent.withOpacity(0.8)),
                        onPressed: _clearImage,
                      ),
                    ),
                    Positioned(
                      bottom: 10, right: 10,
                      child: FloatingActionButton.small(
                        onPressed: _cropImage,
                        backgroundColor: Colors.tealAccent[700],
                        child: const Icon(Icons.crop, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 30),

            // Input Alanı
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E1E),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("HEDEF BOYUTLAR (Izgara Sayısı)",
                      style: TextStyle(color: Colors.tealAccent, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1)),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _widthCtrl,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                          decoration: const InputDecoration(
                              labelText: "Genişlik",
                              prefixIcon: Icon(Icons.width_wide_rounded),
                              suffixText: "px"
                          ),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 10),
                        child: Icon(Icons.close, color: Colors.grey),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _heightCtrl,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                          decoration: const InputDecoration(
                              labelText: "Yükseklik",
                              prefixIcon: Icon(Icons.height_rounded),
                              suffixText: "px"
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),

            // Başlat Butonu
            SizedBox(
              width: double.infinity,
              height: 60,
              child: ElevatedButton(
                onPressed: _selectedImage == null ? null : _processImage,
                style: ElevatedButton.styleFrom(
                  disabledBackgroundColor: Colors.grey[800],
                  disabledForegroundColor: Colors.grey[600],
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.rocket_launch_rounded),
                    SizedBox(width: 10),
                    Text("HARİTAYI OLUŞTUR"),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- ARAYÜZ 2: MODERN SONUÇ EKRANI ---
  Widget _buildResultUI() {
    return Column(
      children: [
        Expanded(
          child: Container(
            color: const Color(0xFF0F0F0F), // Harita arkası ultra koyu
            child: InteractiveViewer(
              constrained: false,
              minScale: 0.01,
              maxScale: 20.0,
              boundaryMargin: const EdgeInsets.all(200),
              child: Center(
                child: GestureDetector(
                  onTapUp: _handleGridTap,
                  child: Container(
                    decoration: BoxDecoration(
                        boxShadow: [
                          BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 20, spreadRadius: 5)
                        ]
                    ),
                    child: CustomPaint(
                      size: Size(_pixelatedImage!.width * 10.0, _pixelatedImage!.height * 10.0),
                      painter: PixelGridPainter(image: _pixelatedImage!, showGrid: _showGrid),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),

        // Alt Bilgi Paneli (Dark & Modern)
        Container(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
          decoration: const BoxDecoration(
              color: Color(0xFF1E1E1E),
              borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              boxShadow: [BoxShadow(color: Colors.black, blurRadius: 20, offset: Offset(0, -5))]
          ),
          child: Row(
            children: [
              // Grid Toggle
              Container(
                decoration: BoxDecoration(
                    color: _showGrid ? Colors.tealAccent.withOpacity(0.2) : Colors.grey[800],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _showGrid ? Colors.tealAccent : Colors.transparent)
                ),
                child: IconButton(
                  icon: Icon(
                      _showGrid ? Icons.grid_4x4 : Icons.grid_off_rounded,
                      color: _showGrid ? Colors.tealAccent : Colors.grey
                  ),
                  onPressed: () => setState(() => _showGrid = !_showGrid),
                ),
              ),
              const SizedBox(width: 15),

              // Bilgi Alanı
              Expanded(
                child: _selectedColor == null
                    ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text("Detay Yok", style: TextStyle(color: Colors.grey[400], fontWeight: FontWeight.bold)),
                    Text("Bir kareye dokun...", style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                  ],
                )
                    : Row(
                  children: [
                    Container(
                      width: 45, height: 45,
                      decoration: BoxDecoration(
                          color: _selectedColor,
                          border: Border.all(color: Colors.white24, width: 2),
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [const BoxShadow(color: Colors.black26, blurRadius: 5)]
                      ),
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      child: InkWell(
                        onTap: _copyColorToClipboard,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                                "KONUM: $_selectedCoordinate",
                                style: TextStyle(color: Colors.grey[400], fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1)
                            ),
                            Text(
                              "#${_selectedColor!.value.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}",
                              style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                  letterSpacing: 1.5
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy, color: Colors.grey),
                      onPressed: _copyColorToClipboard,
                    )
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _handleGridTap(TapUpDetails details) {
    if (_pixelatedImage == null) return;
    double renderScale = 10.0;
    int x = (details.localPosition.dx / renderScale).floor();
    int y = (details.localPosition.dy / renderScale).floor();

    if (x >= 0 && x < _pixelatedImage!.width && y >= 0 && y < _pixelatedImage!.height) {
      img.Pixel pixel = _pixelatedImage!.getPixel(x, y);
      setState(() {
        _selectedColor = Color.fromARGB(pixel.a.toInt(), pixel.r.toInt(), pixel.g.toInt(), pixel.b.toInt());
        _selectedCoordinate = "X:${x + 1} Y:${y + 1}";
      });
    }
  }

  void _copyColorToClipboard() {
    if (_selectedColor != null) {
      String hexCode = "#${_selectedColor!.value.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}";
      Clipboard.setData(ClipboardData(text: hexCode));
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("$hexCode kopyalandı!", style: const TextStyle(color: Colors.black)),
            backgroundColor: Colors.tealAccent,
            behavior: SnackBarBehavior.floating,
          )
      );
    }
  }
}

// --- PAINTER (AYNI, SADECE GRID RENGİ BİRAZ DAHA BELİRGİN) ---
class PixelGridPainter extends CustomPainter {
  final img.Image image;
  final bool showGrid;
  PixelGridPainter({required this.image, required this.showGrid});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    double cellW = size.width / image.width;
    double cellH = size.height / image.height;

    for (int y = 0; y < image.height; y++) {
      for (int x = 0; x < image.width; x++) {
        img.Pixel p = image.getPixel(x, y);
        paint.color = Color.fromARGB(p.a.toInt(), p.r.toInt(), p.g.toInt(), p.b.toInt());
        // Kenarları keskinleştirmek için .01 ekliyoruz (anti-aliasing gap fix)
        canvas.drawRect(Rect.fromLTWH(x * cellW, y * cellH, cellW + 0.1, cellH + 0.1), paint);
      }
    }

    if (showGrid) {
      paint.color = Colors.black.withOpacity(0.4); // Biraz daha koyu grid çizgisi
      paint.style = PaintingStyle.stroke;
      paint.strokeWidth = 0.5;
      for (int x = 0; x <= image.width; x++) {
        canvas.drawLine(Offset(x * cellW, 0), Offset(x * cellW, size.height), paint);
      }
      for (int y = 0; y <= image.height; y++) {
        canvas.drawLine(Offset(0, y * cellH), Offset(size.width, y * cellH), paint);
      }
    }
  }
  @override
  bool shouldRepaint(covariant PixelGridPainter oldDelegate) => oldDelegate.image != image || oldDelegate.showGrid != showGrid;
}