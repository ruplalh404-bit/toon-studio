import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

void main() => runApp(const MyToonStudioApp());

enum StudioTab { characters, library, scenes, properties, audio, timeline, exportTab }
enum CharacterView { front, side, back }

class StudioActor {
  final String id;
  String name;
  String category;
  CharacterView view = CharacterView.front;
  bool lipSync = true;
  bool carMode = false;
  bool flipLR = false;
  bool pathMotion = false;
  bool chromaKey = false;
  bool maskEnabled = false;

  double posX = 0;
  double posY = 0;
  double scaleX = 1;
  double scaleY = 1;
  double rotationDeg = 0;
  double opacity = 1;
  double blur = 0;
  double brightness = 1;
  double speed = 1;

  double shadowX = 0;
  double shadowY = 18;
  double shadowOpacity = 0.35;
  double shadowSize = 1;

  double rimIntensity = 0;
  double rimDir = 45;
  double rimWidth = 3;
  double rimSoftness = 8;

  StudioActor(this.id, this.name, {this.category = 'Humans'});

  StudioActor copy(String newId) {
    final c = StudioActor(newId, '$name+', category: category);
    c
      ..view = view
      ..lipSync = lipSync
      ..carMode = carMode
      ..flipLR = flipLR
      ..pathMotion = pathMotion
      ..chromaKey = chromaKey
      ..maskEnabled = maskEnabled
      ..posX = posX + 16
      ..posY = posY
      ..scaleX = scaleX
      ..scaleY = scaleY
      ..rotationDeg = rotationDeg
      ..opacity = opacity
      ..blur = blur
      ..brightness = brightness
      ..speed = speed
      ..shadowX = shadowX
      ..shadowY = shadowY
      ..shadowOpacity = shadowOpacity
      ..shadowSize = shadowSize
      ..rimIntensity = rimIntensity
      ..rimDir = rimDir
      ..rimWidth = rimWidth
      ..rimSoftness = rimSoftness;
    return c;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'view': view.name,
        'posX': posX,
        'posY': posY,
        'scaleX': scaleX,
        'scaleY': scaleY,
        'rotationDeg': rotationDeg,
      };
}

class MyToonStudioApp extends StatelessWidget {
  const MyToonStudioApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'My Toon Studio',
        theme: ThemeData(colorSchemeSeed: Colors.deepPurple, useMaterial3: true),
        home: const StudioHome(),
      );
}

class StudioHome extends StatefulWidget {
  const StudioHome({super.key});
  @override
  State<StudioHome> createState() => _StudioHomeState();
}

class _StudioHomeState extends State<StudioHome> {
  final GlobalKey _stageKey = GlobalKey();
  StudioTab _tab = StudioTab.characters;
  final List<StudioActor> _library = [
    StudioActor('l1', 'Hero', category: 'Humans'),
    StudioActor('l2', 'Car Prop', category: 'Props')..carMode = true,
    StudioActor('l3', 'Loop Walk', category: 'Loopers')..pathMotion = true,
  ];
  final List<StudioActor> _stage = [StudioActor('a1', 'Actor 1')];
  int _selected = 0;

  int _bgIndex = 0;
  int _fps = 30;
  int _frame = 0;
  int _shots = 0;
  String _vfx = 'None';
  String _overlay = 'None';
  String _transition = 'Cut';
  String _audio = 'voice_bn.mp3';
  double _volume = 0.8;
  String _preset = '4K (3840x2160)';
  String _jsonCache = '';
  bool _playing = false;
  Timer? _timer;

  static const _bgs = [
    Color(0xFFF3EFEA),
    Color(0xFF0F172A),
    Color(0xFF0F766E),
    Color(0xFF7C2D12),
  ];

  StudioActor get _actor => _stage[_selected.clamp(0, _stage.length - 1)];

  void _togglePlay() {
    if (_playing) {
      _timer?.cancel();
      setState(() => _playing = false);
      return;
    }
    setState(() => _playing = true);
    _timer = Timer.periodic(Duration(milliseconds: (1000 / _fps).round().clamp(16, 100)), (_) {
      setState(() {
        _frame = (_frame + 1) % 300;
        for (final a in _stage) {
          if (a.pathMotion || a.carMode) {
            a.posX += (a.flipLR ? -1.4 : 1.4) * a.speed;
            if (a.posX > 110) a.posX = -110;
            if (a.posX < -110) a.posX = 110;
          }
        }
      });
    });
  }

  Future<void> _snapshot() async {
    final b = _stageKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (b == null) return;
    final img = await b.toImage(pixelRatio: 2);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    if (data != null && mounted) {
      setState(() => _shots++);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Snapshot #$_shots (${data.lengthInBytes} B)')),
      );
    }
  }

  void _saveJson() {
    setState(() => _jsonCache = jsonEncode({
          'fps': _fps,
          'frame': _frame,
          'vfx': _vfx,
          'overlay': _overlay,
          'transition': _transition,
          'audio': _audio,
          'preset': _preset,
          'actors': _stage.map((e) => e.toJson()).toList(),
        }));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Scene JSON saved')));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = _actor;
    final phase = _playing ? _frame * 0.18 * a.speed : 0.0;
    final leg = math.sin(phase) * 0.45;
    final arm = -math.sin(phase) * 0.35;
    final bob = _playing ? math.sin(phase * 2).abs() * -8.0 : 0.0;
    final blink = _playing && (_frame % 90 < 4);
    final mouth = _playing && a.lipSync && a.view != CharacterView.back && (_frame % 12 < 6);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Toon Studio'),
        actions: [
          IconButton(onPressed: () => setState(() => _bgIndex = (_bgIndex + 1) % _bgs.length), icon: const Icon(Icons.wallpaper)),
          IconButton(onPressed: _snapshot, icon: const Icon(Icons.hd)),
          IconButton(onPressed: _saveJson, icon: const Icon(Icons.save)),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                for (final t in StudioTab.values)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: ChoiceChip(
                      label: Text(t.name),
                      selected: _tab == t,
                      onSelected: (_) => setState(() => _tab = t),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            flex: 5,
            child: RepaintBoundary(
              key: _stageKey,
              child: Container(
                margin: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: a.chromaKey ? Colors.green.withOpacity(0.35) : _bgs[_bgIndex],
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.black26),
                ),
                child: Stack(
                  children: [
                    Positioned(top: 6, left: 10, child: Text('$_fps FPS | F:$_frame/300 | $_vfx')),
                    for (int i = 0; i < _stage.length; i++) _actorWidget(_stage[i], i, leg, arm, bob, blink, mouth),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            flex: 4,
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: _panel(a),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _togglePlay,
                icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                label: Text(_playing ? 'Pause' : 'Play ($_fps FPS)'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _panel(StudioActor a) {
    switch (_tab) {
      case StudioTab.characters:
        return Column(
          children: [
            SegmentedButton<CharacterView>(
              segments: const [
                ButtonSegment(value: CharacterView.front, label: Text('Front')),
                ButtonSegment(value: CharacterView.side, label: Text('Side')),
                ButtonSegment(value: CharacterView.back, label: Text('Back')),
              ],
              selected: {a.view},
              onSelectionChanged: (s) => setState(() => a.view = s.first),
            ),
            Wrap(
              spacing: 6,
              children: [
                FilterChip(label: const Text('Lip-Sync'), selected: a.lipSync, onSelected: (v) => setState(() => a.lipSync = v)),
                FilterChip(label: const Text('Car'), selected: a.carMode, onSelected: (v) => setState(() => a.carMode = v)),
                FilterChip(label: const Text('Flip L/R'), selected: a.flipLR, onSelected: (v) => setState(() => a.flipLR = v)),
                FilterChip(label: const Text('Path'), selected: a.pathMotion, onSelected: (v) => setState(() => a.pathMotion = v)),
              ],
            ),
          ],
        );
      case StudioTab.library:
        return Wrap(
          spacing: 6,
          children: [
            for (final item in _library)
              ActionChip(
                label: Text('+ ${item.name}'),
                onPressed: () {
                  if (_stage.length >= 5) return;
                  setState(() {
                    _stage.add(item.copy('a${DateTime.now().millisecondsSinceEpoch}'));
                    _selected = _stage.length - 1;
                  });
                },
              ),
          ],
        );
      case StudioTab.scenes:
        return Wrap(
          spacing: 6,
          children: [
            for (final x in ['Cut', 'Fade', 'Slide'])
              ChoiceChip(label: Text('Tr:$x'), selected: _transition == x, onSelected: (_) => setState(() => _transition = x)),
            for (final x in ['None', 'Glow', 'Shake'])
              ChoiceChip(label: Text('VFX:$x'), selected: _vfx == x, onSelected: (_) => setState(() => _vfx = x)),
            for (final x in ['None', 'Grain', 'Vignette'])
              ChoiceChip(label: Text('Ov:$x'), selected: _overlay == x, onSelected: (_) => setState(() => _overlay = x)),
          ],
        );
      case StudioTab.properties:
        return Column(
          children: [
            _slider('Pos X', a.posX, -110, 110, (v) => a.posX = v),
            _slider('Pos Y', a.posY, -80, 80, (v) => a.posY = v),
            _slider('Scale X', a.scaleX, 0.4, 1.8, (v) => a.scaleX = v),
            _slider('Scale Y', a.scaleY, 0.4, 1.8, (v) => a.scaleY = v),
            _slider('Rotation', a.rotationDeg, -180, 180, (v) => a.rotationDeg = v),
            _slider('Opacity', a.opacity, 0.1, 1, (v) => a.opacity = v),
            _slider('Blur', a.blur, 0, 10, (v) => a.blur = v),
            _slider('Brightness', a.brightness, 0.5, 1.6, (v) => a.brightness = v),
            _slider('Speed', a.speed, 0.2, 3, (v) => a.speed = v),
            _slider('Shadow X', a.shadowX, -40, 40, (v) => a.shadowX = v),
            _slider('Shadow Y', a.shadowY, -30, 60, (v) => a.shadowY = v),
            _slider('Shadow Op', a.shadowOpacity, 0, 1, (v) => a.shadowOpacity = v),
            _slider('Shadow Sz', a.shadowSize, 0.4, 2, (v) => a.shadowSize = v),
            _slider('Rim Int', a.rimIntensity, 0, 1, (v) => a.rimIntensity = v),
            _slider('Rim Dir', a.rimDir, 0, 360, (v) => a.rimDir = v),
            _slider('Rim W', a.rimWidth, 1, 12, (v) => a.rimWidth = v),
            _slider('Rim Soft', a.rimSoftness, 1, 24, (v) => a.rimSoftness = v),
            Wrap(
              spacing: 6,
              children: [
                FilterChip(label: const Text('Chroma'), selected: a.chromaKey, onSelected: (v) => setState(() => a.chromaKey = v)),
                FilterChip(label: const Text('Mask'), selected: a.maskEnabled, onSelected: (v) => setState(() => a.maskEnabled = v)),
              ],
            ),
          ],
        );
      case StudioTab.audio:
        return Column(
          children: [
            Wrap(
              spacing: 6,
              children: [
                for (final t in ['voice_bn.mp3', 'bgm_horror.wav', 'sfx_car.mp3'])
                  ChoiceChip(label: Text(t), selected: _audio == t, onSelected: (_) => setState(() => _audio = t)),
              ],
            ),
            _slider('Volume', _volume, 0, 1, (v) => _volume = v),
          ],
        );
      case StudioTab.timeline:
        return Column(
          children: [
            _slider('Frame', _frame.toDouble(), 0, 300, (v) => _frame = v.round()),
            Wrap(
              spacing: 6,
              children: [
                for (final f in [24, 30, 60])
                  ChoiceChip(label: Text('$f FPS'), selected: _fps == f, onSelected: (_) => setState(() => _fps = f)),
              ],
            ),
          ],
        );
      case StudioTab.exportTab:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              children: [
                for (final p in ['1080p', '2K (2560x1440)', '4K (3840x2160)'])
                  ChoiceChip(label: Text(p), selected: _preset == p, onSelected: (_) => setState(() => _preset = p)),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.icon(onPressed: _saveJson, icon: const Icon(Icons.save), label: const Text('Save JSON')),
                OutlinedButton.icon(onPressed: _snapshot, icon: const Icon(Icons.download), label: Text('Snapshot ($_shots)')),
              ],
            ),
            if (_jsonCache.isNotEmpty) Text('JSON: ${_jsonCache.length} chars', style: const TextStyle(fontSize: 11)),
          ],
        );
    }
  }

  Widget _slider(String label, double val, double min, double max, void Function(double) cb) => Row(
        children: [
          SizedBox(width: 82, child: Text(label, style: const TextStyle(fontSize: 12))),
          Expanded(child: Slider(value: val.clamp(min, max), min: min, max: max, onChanged: (v) => setState(() => cb(v)))),
          SizedBox(width: 40, child: Text(val.toStringAsFixed(1), style: const TextStyle(fontSize: 11))),
        ],
      );

  Widget _actorWidget(StudioActor a, int i, double leg, double arm, double bob, bool blink, bool mouth) => Positioned(
        left: 110 + a.posX,
        top: 72 + a.posY,
        child: GestureDetector(
          onTap: () => setState(() => _selected = i),
          onPanUpdate: (d) => setState(() {
            _selected = i;
            a.posX += d.delta.dx;
            a.posY += d.delta.dy;
          }),
          child: Opacity(
            opacity: a.opacity.clamp(0, 1),
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: a.blur, sigmaY: a.blur),
              child: Transform.rotate(
                angle: a.rotationDeg * math.pi / 180,
                child: Transform.scale(
                  scaleX: a.flipLR ? -a.scaleX : a.scaleX,
                  scaleY: a.scaleY,
                  child: Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        bottom: -a.shadowY,
                        left: a.shadowX,
                        child: Container(
                          width: 86 * a.shadowSize,
                          height: 16 * a.shadowSize,
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(a.shadowOpacity.clamp(0, 1)),
                            borderRadius: BorderRadius.circular(30),
                          ),
                        ),
                      ),
                      Transform.translate(
                        offset: Offset(0, bob - (a.carMode ? 18 : 0)),
                        child: Container(
                          width: 140,
                          height: 190,
                          decoration: a.rimIntensity > 0
                              ? BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.lightBlueAccent.withOpacity(a.rimIntensity.clamp(0, 1)),
                                      blurRadius: a.rimSoftness,
                                      spreadRadius: a.rimWidth * 0.4,
                                    ),
                                  ],
                                )
                              : null,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              if (a.view != CharacterView.side) ...[
                                Positioned(top: 72, left: 16, child: Transform.rotate(angle: -arm, alignment: Alignment.topCenter, child: _box(22, 58, Colors.indigo, 'L'))),
                                Positioned(top: 72, right: 16, child: Transform.rotate(angle: arm, alignment: Alignment.topCenter, child: _box(22, 58, Colors.indigo, 'R'))),
                              ],
                              Positioned(bottom: 8, left: 40, child: Transform.rotate(angle: leg, alignment: Alignment.topCenter, child: _box(24, 62, Colors.blueGrey, 'L'))),
                              Positioned(bottom: 8, right: 40, child: Transform.rotate(angle: -leg, alignment: Alignment.topCenter, child: _box(24, 62, Colors.blueGrey.shade800, 'R'))),
                              Positioned(top: 64, child: _box(a.view == CharacterView.side ? 46 : 74, 72, Colors.deepPurple, a.view.name.toUpperCase())),
                              Positioned(
                                top: 4,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    _box(66, 60, Colors.amber.shade300, 'HEAD', dark: true),
                                    if (a.view != CharacterView.back) ...[
                                      Positioned(top: 14, child: Text(blink ? '--' : 'o o', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold))),
                                      Positioned(bottom: 8, child: Text(mouth ? 'O' : '-', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (a.carMode) Positioned(bottom: -6, child: _box(180, 50, Colors.redAccent, 'CAR')),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _box(double w, double h, Color c, String t, {bool dark = false}) => Container(
        width: w,
        height: h,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.black, width: 2)),
        child: Text(t, style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: dark ? Colors.black : Colors.white)),
      );
}
