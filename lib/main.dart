import 'dart:async';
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
      home: const StudioHomePage(),
    );
  }
}

class StudioHomePage extends StatefulWidget {
  const StudioHomePage({super.key});

  @override
  State<StudioHomePage> createState() => _StudioHomePageState();
}

class _StudioHomePageState extends State<StudioHomePage> {
  CharacterView _view = CharacterView.front;
  bool _flipHorizontal = false;
  bool _isPlaying = false;
  double _xOffset = 0.0;
  double _bobOffset = 0.0;
  int _frame = 0;
  Timer? _timer;

  void _togglePlay() {
    if (_isPlaying) {
      _timer?.cancel();
      setState(() => _isPlaying = false);
      return;
    }

    setState(() => _isPlaying = true);
    _timer = Timer.periodic(const Duration(milliseconds: 120), (_) {
      setState(() {
        _frame++;
        _bobOffset = (_frame % 2 == 0) ? -8.0 : 4.0;
        final step = (_view == CharacterView.side)
            ? (_flipHorizontal ? -6.0 : 6.0)
            : 0.0;
        _xOffset += step;
        if (_xOffset > 110) _xOffset = -110;
        if (_xOffset < -110) _xOffset = 110;
      });
    });
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _isPlaying = false;
      _view = CharacterView.front;
      _flipHorizontal = false;
      _xOffset = 0.0;
      _bobOffset = 0.0;
      _frame = 0;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _viewLabel {
    switch (_view) {
      case CharacterView.front:
        return 'Front View';
      case CharacterView.side:
        return 'Side View';
      case CharacterView.back:
        return 'Back View';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Toon Studio'),
        actions: [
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
              width: double.infinity,
              margin: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF3EFEA),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.black12),
              ),
              child: Center(
                child: Transform.translate(
                  offset: Offset(_xOffset, _bobOffset),
                  child: Transform.flip(
                    flipX: _flipHorizontal,
                    child: _CharacterRig(view: _view, frame: _frame),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SegmentedButton<CharacterView>(
              segments: const [
                ButtonSegment(value: CharacterView.front, label: Text('Front')),
                ButtonSegment(value: CharacterView.side, label: Text('Side')),
                ButtonSegment(value: CharacterView.back, label: Text('Back')),
              ],
              selected: {_view},
              onSelectionChanged: (set) {
                setState(() => _view = set.first);
              },
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        setState(() => _flipHorizontal = !_flipHorizontal),
                    icon: const Icon(Icons.flip),
                    label: const Text('Flip'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: _togglePlay,
                    icon: Icon(_isPlaying ? Icons.pause : Icons.play_arrow),
                    label: Text(_isPlaying ? 'Pause' : 'Play ($_viewLabel)'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CharacterRig extends StatelessWidget {
  final CharacterView view;
  final int frame;

  const _CharacterRig({required this.view, required this.frame});

  @override
  Widget build(BuildContext context) {
    final legSwing = (frame % 2 == 0) ? 10.0 : -10.0;
    final headShiftX = view == CharacterView.side ? 14.0 : 0.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Transform.translate(
          offset: Offset(headShiftX, 0),
          child: Container(
            width: 74,
            height: 74,
            decoration: BoxDecoration(
              color: Colors.amber.shade300,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.black, width: 3),
            ),
            child: view == CharacterView.back
                ? const Center(
                    child: Text(
                      'BACK',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Container(
                        width: 10,
                        height: 14,
                        decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      if (view == CharacterView.front)
                        Container(
                          width: 10,
                          height: 14,
                          decoration: BoxDecoration(
                            color: Colors.black,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: view == CharacterView.side ? 56 : 86,
          height: 92,
          decoration: BoxDecoration(
            color: Colors.deepPurple,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.black, width: 3),
          ),
          alignment: Alignment.center,
          child: Text(
            view.name.toUpperCase(),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Transform.translate(
              offset: Offset(0, legSwing),
              child: Container(
                width: 24,
                height: 54,
                decoration: BoxDecoration(
                  color: Colors.blueGrey.shade800,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.black, width: 2.5),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Transform.translate(
              offset: Offset(0, -legSwing),
              child: Container(
                width: 24,
                height: 54,
                decoration: BoxDecoration(
                  color: Colors.blueGrey.shade800,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.black, width: 2.5),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
