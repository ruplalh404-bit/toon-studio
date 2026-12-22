import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

void main() {
  runApp(const MyToonStudioApp());
}

enum StudioTab {
  characters,
  library,
  assets,
  scenes,
  properties,
  audioHumans,
  timeline,
  exportTab,
}

enum CharacterView { front, side, back }

class StudioActor {
  final String id;
  String name;
  String category; // Humans / Props / Loopers / Objects
  CharacterView view;
  bool lipSync;
  bool carMode;

  // Transform & Properties
  double posX;
  double posY;
  double scaleX;
  double scaleY;
  double rotationDeg;
  bool flipLeftRight;
  double opacity;
  double blur;
  double brightness;
  double speed;

  // Shadow & Ground
  double shadowOffsetX;
  double shadowOffsetY;
  double shadowOpacity;
  double shadowSize;

  // Rim Lighting
  Color rimColor;
  double rimIntensity;
  double rimDirectionDeg;
  double rimWidth;
  double rimSoftness;

  // Chroma Key & Mask & Path
  bool chromaKey;
  Color chromaColor;
  bool maskEnabled;
  bool pathMotion;

  StudioActor({
    required this.id,
    required this.name,
    this.category = 'Humans',
    this.view = CharacterView.front,
    this.lipSync = true,
    this.carMode = false,
    this.posX = 0,
    this.posY = 0,
    this.scaleX = 1.0,
    this.scaleY = 1.0,
    this.rotationDeg = 0,
    this.flipLeftRight = false,
    this.opacity = 1.0,
    this.blur = 0.0,
    this.brightness = 1.0,
    this.speed = 1.0,
    this.shadowOffsetX = 0,
    this.shadowOffsetY = 18,
    this.shadowOpacity = 0.35,
    this.shadowSize = 1.0,
    this.rimColor = const Color(0xFF38BDF8),
    this.rimIntensity = 0.0,
    this.rimDirectionDeg = 45,
    this.rimWidth = 3.0,
    this.rimSoftness = 8.0,
    this.chromaKey = false,
    this.chromaColor = const Color(0xFF22C55E),
    this.maskEnabled = false,
    this.pathMotion = false,
  });

  StudioActor cloneWithId(String newId, String newName) => StudioActor(
        id: newId,
        name: newName,
        category: category,
        view: view,
        lipSync: lipSync,
        carMode: carMode,
        posX: posX + 18,
        posY: posY,
        scaleX: scaleX,
        scaleY: scaleY,
        rotationDeg: rotationDeg,
        flipLeftRight: flipLeftRight,
        opacity: opacity,
        blur: blur,
        brightness: brightness,
        speed: speed,
        shadowOffsetX: shadowOffsetX,
        shadowOffsetY: shadowOffsetY,
        shadowOpacity: shadowOpacity,
        shadowSize: shadowSize,
        rimColor: rimColor,
        rimIntensity: rimIntensity,
        rimDirectionDeg: rimDirectionDeg,
        rimWidth: rimWidth,
        rimSoftness: rimSoftness,
        chromaKey: chromaKey,
        chromaColor: chromaColor,
        maskEnabled: maskEnabled,
        pathMotion: pathMotion,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'view': view.name,
        'lipSync': lipSync,
        'carMode': carMode,
        'posX': posX,
        'posY': posY,
        'scaleX': scaleX,
        'scaleY': scaleY,
        'rotationDeg': rotationDeg,
        'flipLeftRight': flipLeftRight,
        'opacity': opacity,
        'blur': blur,
        'brightness': brightness,
        'speed': speed,
        'shadowOffsetX': shadowOffsetX,
        'shadowOffsetY': shadowOffsetY,
        'shadowOpacity': shadowOpacity,
        'shadowSize': shadowSize,
        'rimColor': rimColor.value,
        'rimIntensity': rimIntensity,
        'rimDirectionDeg': rimDirectionDeg,
        'rimWidth': rimWidth,
        'rimSoftness': rimSoftness,
        'chromaKey': chromaKey,
        'chromaColor': chromaColor.value,
        'maskEnabled': maskEnabled,
        'pathMotion': pathMotion,
      };
}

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
      home: const ToonStudioHome(),
    );
  }
}

class ToonStudioHome extends StatefulWidget {
  const ToonStudioHome({super.key});

  @override
  State<ToonStudioHome> createState() => _ToonStudioHomeState();
}

class _ToonStudioHomeState extends State<ToonStudioHome> {
  final GlobalKey _stageKey = GlobalKey();

  StudioTab _tab = StudioTab.characters;
  final List<StudioActor> _library = [
    StudioActor(id: 'lib_1', name: 'Hero Front', category: 'Humans'),
    StudioActor(id: 'lib_2', name: 'Car Prop', category: 'Props', carMode: true),
    StudioActor(id: 'lib_3', name: 'Loop Walker', category: 'Loopers', pathMotion: true),
  ];
  final List<StudioActor> _stage = [
    StudioActor(id: 'act_1', name: 'Actor 1', category: 'Humans'),
  ];
  int _selectedIndex = 0;

  // Scene / BG / VFX / Overlays / Transitions / Audio / Export
  final List<String> _scenes = ['Scene 1 - Studio', 'Scene 2 - Night', 'Scene 3 - Sunset'];
  int _activeScene = 0;
  int _bgIndex = 0;
  String _bgName = 'Studio Cream';
  String _vfxEffect = 'None';
  String _overlayName = 'None';
  String _transitionName = 'Cut';
  String _audioTrack = 'None (MP3/WAV Ready)';
  double _audioVolume = 0.8;
  int _fps = 30;
  int _frame = 0;
  int _totalFrames = 300; // 10s at 30 FPS
  String _exportPreset = '4K (3840x2160)';
  String _savedProjectJson = '';
  int _snapshotCount = 0;

  bool _playing = false;
  Timer? _timer;

  static const List<Color> _bgColors = [
    Color(0xFFF3EFEA),
    Color(0xFF0F172A),
    Color(0xFF0F766E),
    Color(0xFF7C2D12),
  ];
  static const List<String> _bgNames = [
    'Studio Cream',
    'Night Slate',
    'Teal Stage',
    'Sunset',
  ];

  StudioActor get _actor => _stage[_selectedIndex.clamp(0, _stage.length - 1)];

  void _togglePlay() {
    if (_playing) {
      _timer?.cancel();
      setState(() => _playing = false);
      return;
    }
    setState(() => _playing = true);
    final ms = (1000 / _fps).round().clamp(16, 100);
    _timer = Timer.periodic(Duration(milliseconds: ms), (_) {
      setState(() {
        _frame = (_frame + 1) % _totalFrames;
        for (final a in _stage) {
          if (a.pathMotion || a.carMode) {
            final dir = a.flipLeftRight ? -1.0 : 1.0;
            a.posX += dir * 1.4 * a.speed;
            if (a.posX > 120) a.posX = -120;
            if (a.posX < -120) a.posX = 120;
          }
        }
      });
    });
  }

  void _addFromLibrary(StudioActor src) {
    if (_stage.length >= 5) {
      _toast('Stage-এ সর্বোচ্চ ৫টা অ্যাক্টর রাখা যাবে');
      return;
    }
    setState(() {
      _stage.add(
        src.cloneWithId(
          'act_${DateTime.now().millisecondsSinceEpoch}',
          '${src.name} ${_stage.length + 1}',
        ),
      );
      _selectedIndex = _stage.length - 1;
    });
  }

  void _saveSceneJson() {
    final payload = {
      'scene': _scenes[_activeScene],
      'fps': _fps,
      'frame': _frame,
      'bg': _bgName,
      'vfx': _vfxEffect,
      'overlay': _overlayName,
      'transition': _transitionName,
      'audio': _audioTrack,
      'exportPreset': _exportPreset,
      'actors': _stage.map((e) => e.toJson()).toList(),
    };
    setState(() => _savedProjectJson = jsonEncode(payload));
    _toast('Scene JSON Saved (${_stage.length} actors)');
  }

  Future<void> _captureSnapshot() async {
    try {
      final boundary =
          _stageKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final ui.Image img = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      if (bytes != null) {
        setState(() => _snapshotCount++);
        _toast('Frame Snapshot #$_snapshotCount captured (${bytes.lengthInBytes} B)');
      }
    } catch (_) {
      _toast('Snapshot capture failed');
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = _actor;
    final walkPhase = _playing ? _frame * 0.18 * a.speed : 0.0;
    final legAngle = math.sin(walkPhase) * 0.45;
    final armAngle = -math.sin(walkPhase) * 0.35;
    final bob = _playing ? math.sin(walkPhase * 2).abs() * -8.0 : 0.0;
    final blink = _playing && (_frame % 90 < 4);
    final mouthOpen = _playing && a.lipSync && a.view != CharacterView.back && (_frame % 12 < 6);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Toon Studio'),
        actions: [
          IconButton(
            onPressed: () {
              setState(() {
                _bgIndex = (_bgIndex + 1) % _bgColors.length;
                _bgName = _bgNames[_bgIndex];
              });
            },
            icon: const Icon(Icons.wallpaper),
            tooltip: 'BG',
          ),
          IconButton(
            onPressed: _captureSnapshot,
            icon: const Icon(Icons.hd),
            tooltip: 'Snapshot',
          ),
          IconButton(
            onPressed: _saveSceneJson,
            icon: const Icon(Icons.save),
            tooltip: 'Save Scene',
          ),
        ],
      ),
      body: Column(
        children: [
          // Top Studio Module Strip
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
                      label: Text(_tabLabel(t)),
                      selected: _tab == t,
                      onSelected: (_) => setState(() => _tab = t),
                    ),
                  ),
              ],
            ),
          ),

          // Stage
          Expanded(
            flex: 5,
            child: RepaintBoundary(
              key: _stageKey,
              child: Container(
                margin: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                decoration: BoxDecoration(
                  color: a.chromaKey ? a.chromaColor.withOpacity(0.35) : _bgColors[_bgIndex],
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.black26),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      top: 8,
                      left: 12,
                      child: Text(
                        'BG: $_bgName | $_fps FPS | F:$_frame/$_totalFrames',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _bgIndex == 1 ? Colors.white70 : Colors.black87,
                        ),
                      ),
                    ),
                    for (int i = 0; i < _stage.length; i++)
                      _buildActor(
                        actor: _stage[i],
                        index: i,
                        legAngle: legAngle,
                        armAngle: armAngle,
                        bob: bob,
                        blink: blink,
                        mouthOpen: mouthOpen,
                      ),
                    if (_overlayName != 'None')
                      Positioned(
                        bottom: 8,
                        right: 12,
                        child: Chip(label: Text('Overlay: $_overlayName')),
                      ),
                  ],
                ),
              ),
            ),
          ),

          // Bottom Inspector / Controls
          Expanded(
            flex: 4,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: SingleChildScrollView(child: _buildTabPanel(a)),
            ),
          ),

          // Play / Pause Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _togglePlay,
                icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                label: Text(_playing ? 'Pause Animation' : 'Play Animation ($_fps FPS)'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabPanel(StudioActor a) {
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
                FilterChip(
                  label: const Text('Lip-Sync'),
                  selected: a.lipSync,
                  onSelected: (v) => setState(() => a.lipSync = v),
                ),
                FilterChip(
                  label: const Text('Car Mode'),
                  selected: a.carMode,
                  onSelected: (v) => setState(() => a.carMode = v),
                ),
                FilterChip(
                  label: const Text('Flip L/R'),
                  selected: a.flipLeftRight,
                  onSelected: (v) => setState(() => a.flipLeftRight = v),
                ),
                FilterChip(
                  label: const Text('Path'),
                  selected: a.pathMotion,
                  onSelected: (v) => setState(() => a.pathMotion = v),
                ),
              ],
            ),
          ],
        );

      case StudioTab.library:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Saved Characters Library', style: TextStyle(fontWeight: FontWeight.bold)),
            Wrap(
              spacing: 6,
              children: [
                for (final item in _library)
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 16),
                    label: Text('${item.name} (${item.category})'),
                    onPressed: () => _addFromLibrary(item),
                  ),
              ],
            ),
          ],
        );

      case StudioTab.assets:
        return Wrap(
          spacing: 6,
          children: [
            for (final cat in ['Humans', 'Props', 'Objects', 'Loopers'])
              ActionChip(
                label: Text('+ $cat'),
                onPressed: () => _addFromLibrary(
                  StudioActor(
                    id: 'asset_${DateTime.now().millisecondsSinceEpoch}',
                    name: cat,
                    category: cat,
                    carMode: cat == 'Props',
                  ),
                ),
              ),
          ],
        );

      case StudioTab.scenes:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              children: [
                for (int i = 0; i < _scenes.length; i++)
                  ChoiceChip(
                    label: Text(_scenes[i]),
                    selected: _activeScene == i,
                    onSelected: (_) => setState(() => _activeScene = i),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                for (final tr in ['Cut', 'Fade', 'Slide'])
                  ChoiceChip(
                    label: Text('Tr: $tr'),
                    selected: _transitionName == tr,
                    onSelected: (_) => setState(() => _transitionName = tr),
                  ),
                for (final ov in ['None', 'Film Grain', 'Vignette'])
                  ChoiceChip(
                    label: Text('Ov: $ov'),
                    selected: _overlayName == ov,
                    onSelected: (_) => setState(() => _overlayName = ov),
                  ),
                for (final vfx in ['None', 'Glow', 'Shake'])
                  ChoiceChip(
                    label: Text('VFX: $vfx'),
                    selected: _vfxEffect == vfx,
                    onSelected: (_) => setState(() => _vfxEffect = vfx),
                  ),
              ],
            ),
          ],
        );

      case StudioTab.properties:
        return Column(
          children: [
            _slider('Pos X', a.posX, -120, 120, (v) => a.posX = v),
            _slider('Pos Y', a.posY, -90, 90, (v) => a.posY = v),
            _slider('Scale X', a.scaleX, 0.4, 1.8, (v) => a.scaleX = v),
            _slider('Scale Y', a.scaleY, 0.4, 1.8, (v) => a.scaleY = v),
            _slider('Rotation', a.rotationDeg, -180, 180, (v) => a.rotationDeg = v),
            _slider('Opacity', a.opacity, 0.1, 1.0, (v) => a.opacity = v),
            _slider('Blur', a.blur, 0, 10, (v) => a.blur = v),
            _slider('Brightness', a.brightness, 0.5, 1.6, (v) => a.brightness = v),
            _slider('Speed', a.speed, 0.2, 3.0, (v) => a.speed = v),
            _slider('Shadow X', a.shadowOffsetX, -40, 40, (v) => a.shadowOffsetX = v),
            _slider('Shadow Y', a.shadowOffsetY, -40, 60, (v) => a.shadowOffsetY = v),
            _slider('Shadow Opacity', a.shadowOpacity, 0, 1, (v) => a.shadowOpacity = v),
            _slider('Shadow Size', a.shadowSize, 0.4, 2.0, (v) => a.shadowSize = v),
            _slider('Rim Intensity', a.rimIntensity, 0, 1, (v) => a.rimIntensity = v),
            _slider('Rim Dir', a.rimDirectionDeg, 0, 360, (v) => a.rimDirectionDeg = v),
            _slider('Rim Width', a.rimWidth, 1, 12, (v) => a.rimWidth = v),
            _slider('Rim Softness', a.rimSoftness, 1, 24, (v) => a.rimSoftness = v),
            Wrap(
              spacing: 6,
              children: [
                FilterChip(
                  label: const Text('Chroma Key'),
                  selected: a.chromaKey,
                  onSelected: (v) => setState(() => a.chromaKey = v),
                ),
                FilterChip(
                  label: const Text('Mask'),
                  selected: a.maskEnabled,
                  onSelected: (v) => setState(() => a.maskEnabled = v),
                ),
              ],
            ),
          ],
        );

      case StudioTab.audioHumans:
        return Column(
          children: [
            for (final track in ['voice_bn.mp3', 'bgm_horror.wav', 'sfx_car.mp3'])
              RadioListTile<String>(
                dense: true,
                title: Text(track),
                value: track,
                groupValue: _audioTrack,
                onChanged: (v) => setState(() => _audioTrack = v ?? _audioTrack),
              ),
            _slider('Volume', _audioVolume, 0, 1, (v) => _audioVolume = v),
          ],
        );

      case StudioTab.timeline:
        return Column(
          children: [
            _slider('Frame', _frame.toDouble(), 0, _totalFrames.toDouble(), (v) => _frame = v.round()),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final f in [24, 30, 60])
                  ChoiceChip(
                    label: Text('$
