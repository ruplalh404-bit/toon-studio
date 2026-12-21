import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

void main() {
  runApp(const MyToonStudioApp());
}

enum CharacterView { front, side, back }

class MyToonStudioApp extends StatelessWidget {
  const MyToonStudioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'My Toon Studio',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const StudioRigPage(),
    );
  }
}

class StudioRigPage extends StatefulWidget {
  const StudioRigPage({super.key});

  @override
  State<StudioRigPage> createState() => _StudioRigPageState();
}

class _StudioRigPageState extends State<StudioRigPage> {
  CharacterView _view = CharacterView.front;
  bool _flipX = false;
  bool _isPlaying = false;
  bool _isTalking = true;
  bool _showCar = false;
  double _scale = 1.0;
  double _carX = 0.0;
  int _tick = 0;
  int _bgIndex = 0;
  Timer? _timer;

  static const List<Color> _bgColors = [
    Color(0xFFF3EFEA),
    Color(0xFF1E293B),
    Color(0xFF0F766E),
    Color(0xFF7C2D12),
  ];

  static const List<String> _bgNames = [
    'Studio Cream',
    'Night Slate',
    'Teal Stage',
    'Sunset',
  ];

  void _togglePlay() {
    if (_isPlaying) {
      _timer?.cancel();
      setState(() => _isPlaying = false);
      return;
    }

    setState(() => _isPlaying = true);
    _timer = Timer.periodic(const Duration(milliseconds: 90), (_) {
      setState(() {
        _tick++;
        if (_showCar) {
          _carX += _flipX ? -4.0 : 4.0;
          if (_carX > 110) _carX = -110;
          if (_carX < -110) _carX = 110;
        }
      });
    });
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _isPlaying = false;
      _view = CharacterView.front;
      _flipX = false;
      _showCar = false;
      _scale = 1.0;
      _carX = 0.0;
      _tick = 0;
      _bgIndex = 0;
    });
  }

  void _showExportInfo() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          '4K Video Export-এর জন্য পরের ধাপে FFmpeg পাইপলাইন যুক্ত করতে হবে।',
        ),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final walkPhase = _isPlaying ? _tick * 0.35 : 0.0;
    final legAngle = math.sin(walkPhase) * 0.45;
    final armAngle = -math.sin(walkPhase) * 0.35;
    final bodyBob = _isPlaying ? math.sin(walkPhase * 2).abs() * -8.0 : 0.0;

    final isBlinking = _isPlaying && (_tick % 28 == 0 || _tick % 28 == 1);
    final isMouthOpen = _isPlaying &&
        _isTalking &&
        (_view != CharacterView.back) &&
        (_tick % 4 < 2);

    final bgColor = _bgColors[_bgIndex];
    final isDarkBg = bgColor.computeLuminance() < 0.35;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Toon Studio'),
        actions: [
          IconButton(
            onPressed: () =>
                setState(() => _bgIndex = (_bgIndex + 1) % _bgColors.length),
            icon: const Icon(Icons.wallpaper),
            tooltip: 'Background',
          ),
          IconButton(
            onPressed: _showExportInfo,
            icon: const Icon(Icons.hd),
            tooltip: '4K Export Info',
          ),
          IconButton(
            onPressed: _reset,
            icon: const Icon(Icons.refresh),
            tooltip: 'Reset',
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.black12),
              ),
              child: Stack(
                children: [
                  Positioned(
                    top: 10,
                    left: 12,
                    child: Text(
                      'BG: ${_bgNames[_bgIndex]}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isDarkBg ? Colors.white70 : Colors.black54,
                      ),
                    ),
                  ),
                  Center(
                    child: Transform.translate(
                      offset: Offset(_showCar ? _carX : 0, 20),
                      child: Transform.scale(
                        scale: _scale,
                        child: Transform.flip(
                          flipX: _flipX,
                          child: Stack(
                            alignment: Alignment.center,
                            clipBehavior: Clip.none,
                            children: [
                              Transform.translate(
                                offset:
                                    Offset(0, bodyBob - (_showCar ? 26 : 0)),
                                child: SizedBox(
                                  width: 220,
                                  height: 290,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Positioned(
                                        top: 105,
                                        left: _view == CharacterView.side
                                            ? 95
                                            : 42,
                                        child: _PivotPart(
                                          angle: -armAngle,
                                          alignment: Alignment.topCenter,
                                          child: const _PartImage(
                                            assetPath: 'assets/parts/arm_l.png',
                                            width: 28,
                                            height: 82,
                                            fallbackColor: Colors.deepPurple,
                                            label: 'L-ARM',
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        bottom: 18,
                                        left: 72,
                                        child: _PivotPart(
                                          angle: legAngle,
                                          alignment: Alignment.topCenter,
                                          child: _PartImage(
                                            assetPath: 'assets/parts/leg_l.png',
                                            width: 30,
                                            height: 88,
                                            fallbackColor: Colors.blueGrey.shade700,
                                            label: 'L-LEG',
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        bottom: 18,
                                        right: 72,
                                        child: _PivotPart(
                                          angle: -legAngle,
                                          alignment: Alignment.topCenter,
                                          child: _PartImage(
                                            assetPath: 'assets/parts/leg_r.png',
                                            width: 30,
                                            height: 88,
                                            fallbackColor: Colors.blueGrey.shade900,
                                            label: 'R-LEG',
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        top: 96,
                                        child: _PartImage(
                                          assetPath: 'assets/parts/body.png',
                                          width: _view == CharacterView.side
                                              ? 66
                                              : 104,
                                          height: 106,
                                          fallbackColor: Colors.deepPurple,
                                          label: _view.name.toUpperCase(),
                                        ),
                                      ),
                                      Positioned(
                                        top: 105,
                                        right: _view == CharacterView.side
                                            ? 95
                                            : 42,
                                        child: _PivotPart(
                                          angle: armAngle,
                                          alignment: Alignment.topCenter,
                                          child: const _PartImage(
                                            assetPath: 'assets/parts/arm_r.png',
                                            width: 28,
                                            height: 82,
                                            fallbackColor: Colors.indigo,
                                            label: 'R-ARM',
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        top: 12,
                                        child: SizedBox(
                                          width: 96,
                                          height: 96,
                                          child: Stack(
                                            alignment: Alignment.center,
                                            children: [
                                              _PartImage(
                                                assetPath:
                                                    'assets/parts/head.png',
                                                width: 92,
                                                height: 92,
                                                fallbackColor:
                                                    Colors.amber.shade300,
                                                label:
                                                    _view == CharacterView.back
                                                        ? 'BACK'
                                                        : 'HEAD',
                                              ),
                                              if (_view != CharacterView.back) ...[
                                                Positioned(
                                                  top: 32,
                                                  child: _PartImage(
                                                    assetPath: isBlinking
                                                        ? 'assets/parts/eyes_blink.png'
                                                        : 'assets/parts/eyes_open.png',
                                                    width: 54,
                                                    height: 18,
                                                    fallbackColor:
                                                        Colors.transparent,
                                                    label:
                                                        isBlinking ? '--' : 'o o',
                                                    transparentFallback: true,
                                                  ),
                                                ),
                                                Positioned(
                                                  bottom: 20,
                                                  child: _PartImage(
                                                    assetPath: isMouthOpen
                                                        ? 'assets/parts/mouth_open.png'
                                                        : 'assets/parts/mouth_closed.png',
                                                    width: 34,
                                                    height: isMouthOpen ? 20 : 10,
                                                    fallbackColor:
                                                        Colors.transparent,
                                                    label:
                                                        isMouthOpen ? 'O' : '-',
                                                    transparentFallback: true,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (_showCar)
                                Positioned(
                                  bottom: -10,
                                  child: IgnorePointer(
                                    child: _PartImage(
                                      assetPath: 'assets/parts/car.png',
                                      width: 260,
                                      height: 110,
                                      fallbackColor:
                                          Colors.redAccent.withOpacity(0.85),
                                      label: 'CAR LAYER',
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SegmentedButton<CharacterView>(
            segments: const [
              ButtonSegment(value: CharacterView.front, label: Text('Front')),
              ButtonSegment(value: CharacterView.side, label: Text('Side')),
              ButtonSegment(value: CharacterView.back, label: Text('Back')),
            ],
            selected: {_view},
            onSelectionChanged: (set) => setState(() => _view = set.first),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                const Text('Size'),
                Expanded(
                  child: Slider(
                    value: _scale,
                    min: 0.6,
                    max: 1.4,
                    onChanged: (v) => setState(() => _scale = v),
                  ),
                ),
                Text('${(_scale * 100).round()}%'),
              ],
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              FilterChip(
                selected: _isTalking,
                label: const Text('Lip-Sync'),
                onSelected: (v) => setState(() => _isTalking = v),
              ),
              FilterChip(
                selected: _showCar,
                label: const Text('Car Mode'),
                onSelected: (v) => setState(() => _showCar = v),
              ),
              OutlinedButton.icon(
                onPressed: () => setState(() => _flipX = !_flipX),
                icon: const Icon(Icons.flip),
                label: const Text('Flip'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _togglePlay,
                icon: Icon(_isPlaying ? Icons.pause : Icons.play_arrow),
                label: Text(_isPlaying ? 'Pause Animation' : 'Play Animation'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PivotPart extends StatelessWidget {
  final double angle;
  final Alignment alignment;
  final Widget child;

  const _PivotPart({
    required this.angle,
    required this.alignment,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: angle,
      alignment: alignment,
      child: child,
    );
  }
}

class _PartImage extends StatelessWidget {
  final String assetPath;
  final double width;
  final double height;
  final Color fallbackColor;
  final String label;
  final bool transparentFallback;

  const _PartImage({
    required this.assetPath,
    required this.width,
    required this.height,
    required this.fallbackColor,
    required this.label,
    this.transparentFallback = false,
  });

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      assetPath,
      width: width,
      height: height,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) {
        if (transparentFallback) {
          return SizedBox(
            width: width,
            height: height,
            child: Center(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
            ),
          );
        }
        return Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: fallbackColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.black, width: 2),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
      },
    );
  }
}
