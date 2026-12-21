import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

void main() => runApp(const MyToonStudioApp());

class MyToonStudioApp extends StatelessWidget {
  const MyToonStudioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'My Toon Studio',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0C1214),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00A896),
          brightness: Brightness.dark,
        ),
      ),
      home: const StudioHome(),
    );
  }
}

class StudioHome extends StatefulWidget {
  const StudioHome({super.key});

  @override
  State<StudioHome> createState() => _StudioHomeState();
}

class _StudioHomeState extends State<StudioHome> {
  final ImagePicker _picker = ImagePicker();
  String? _bgPath;
  String? _charPath;

  double _x = 70;
  double _y = 50;
  bool _flipX = false;
  bool _playing = false;
  double _time = 0;
  Timer? _timer;

  Future<void> _pickBg() async {
    final f = await _picker.pickImage(source: ImageSource.gallery);
    if (f != null) setState(() => _bgPath = f.path);
  }

  Future<void> _pickChar() async {
    final f = await _picker.pickImage(source: ImageSource.gallery);
    if (f != null) {
      setState(() {
        _charPath = f.path;
        _x = 70;
        _y = 50;
      });
    }
  }

  void _togglePlay() {
    if (_playing) {
      _timer?.cancel();
      setState(() => _playing = false);
      return;
    }
    setState(() => _playing = true);
    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      setState(() {
        _time += 0.05;
        _x += _flipX ? -1.5 : 1.5;
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Toon Studio'),
        backgroundColor: const Color(0xFF131B1E),
        actions: [
          IconButton(
            icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
            onPressed: _togglePlay,
          ),
        ],
      ),
      body: Column(
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Container(
              color: Colors.black,
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_bgPath != null)
                    Image.file(File(_bgPath!), fit: BoxFit.cover),
                  if (_charPath != null)
                    Positioned(
                      left: _x,
                      top: _y,
                      child: GestureDetector(
                        onPanUpdate: (d) => setState(() {
                          _x += d.delta.dx;
                          _y += d.delta.dy;
                        }),
                        child: Transform.flip(
                          flipX: _flipX,
                          child: Image.file(
                            File(_charPath!),
                            width: 110,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Text('Time: ${_time.toStringAsFixed(1)}s'),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: _pickBg,
                      icon: const Icon(Icons.landscape),
                      label: const Text('Background'),
                    ),
                    FilledButton.icon(
                      onPressed: _pickChar,
                      icon: const Icon(Icons.person_add),
                      label: const Text('Character PNG'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => setState(() => _flipX = !_flipX),
                      icon: const Icon(Icons.flip),
                      label: const Text('Flip'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => setState(() {
                        _x = 70;
                        _y = 50;
                        _time = 0;
                      }),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Reset'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
