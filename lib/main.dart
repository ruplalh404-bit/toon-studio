import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

void main() => runApp(const MyToonStudioApp());

enum StudioTab { characters, library, scenes, properties, audio, timeline, exportTab }
enum CharacterView { front, side, back }

class StudioActor {
  final String id;
  String name;
  String category;
  String? imagePath;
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

  StudioActor(this.id, this.name, {this.category = 'Humans', this.imagePath});

  StudioActor copy(String newId) {
    final c = StudioActor(newId, '$name+', category: category, imagePath: imagePath);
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
        'imagePath': imagePath,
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
  static const _channel = MethodChannel('com.mytoonstudio/media');

  final GlobalKey _stageKey = GlobalKey();
  StudioTab _tab = StudioTab.characters;

  final List<StudioActor> _library = [
    StudioActor('l1', 'Hero', category: 'Humans'),
    StudioActor('l2', 'Car Prop', category: 'Props')..carMode = true,
    StudioActor('l3', 'Loop Walk', category: 'Loopers')..pathMotion = true,
  ];
  final List<StudioActor> _stage = [StudioActor('a1', 'Actor 1')];
  int _selected = 0;

  String? _bgImagePath;
  int _bgIndex = 0;
  int _fps = 30;
  int _frame = 0;
  int _shots = 0;
  String _vfx = 'None';
  String _overlay = 'None';
  String _transition = 'Cut';
  String? _audioUriOrPath;
  String _audioLabel = 'None';
  double _volume = 0.8;
  String _preset = '1080p (1920x1080)';
  String _lastSavedPath = '';
  bool _playing = false;
  bool _renderingMp4 = false;
  Timer? _timer;

  static const _bgs = [
    Color(0xFFF3EFEA),
    Color(0xFF0F172A),
    Color(0xFF0F766E),
    Color(0xFF7C2D12),
  ];

  StudioActor get _actor => _stage[_selected.clamp(0, _stage.length - 1)];

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _pickCharacterPng() async {
    try {
      final res = await _channel.invokeMethod('pickFile', {'mime': 'image/png'});
      final path = res?['path'] as String?;
      final name = (res?['name'] as String?) ?? 'Character.png';
      if (path == null) return;
      setState(() {
        _actor.imagePath = path;
        _library.add(StudioActor('lib_${DateTime.now().millisecondsSinceEpoch}', name, imagePath: path));
      });
      _toast('Character PNG loaded');
    } catch (e) {
      _toast('PNG pick failed: $e');
    }
  }

  Future<void> _pickBgPng() async {
    try {
      final res = await _channel.invokeMethod('pickFile', {'mime': 'image/*'});
      final path = res?['path'] as String?;
      if (path == null) return;
      setState(() => _bgImagePath = path);
      _toast('Background PNG loaded');
    } catch (e) {
      _toast('BG pick failed: $e');
    }
  }

  Future<void> _pickAudio() async {
    try {
      final res = await _channel.invokeMethod('pickFile', {'mime': 'audio/*'});
      final path = res?['path'] as String?;
      final name = (res?['name'] as String?) ?? 'audio.mp3';
      if (path == null) return;
      setState(() {
        _audioUriOrPath = path;
        _audioLabel = name;
      });
      await _channel.invokeMethod('setVolume', {'volume': _volume});
      _toast('Audio loaded: $name');
    } catch (e) {
      _toast('Audio pick failed: $e');
    }
  }

  Future<void> _togglePlay() async {
    if (_playing) {
      _timer?.cancel();
      try {
        await _channel.invokeMethod('pauseAudio');
      } catch (_) {}
      setState(() => _playing = false);
      return;
    }
    if (_audioUriOrPath != null) {
      try {
        await _channel.invokeMethod('playAudio', {'path': _audioUriOrPath, 'volume': _volume});
      } catch (_) {}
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

  Future<void> _snapshotToGallery() async {
    try {
      final b = _stageKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (b == null) return;
      final img = await b.toImage(pixelRatio: 2.5);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return;
      final dir = await getTemporaryDirectory();
      final name = 'toon_snap_${DateTime.now().millisecondsSinceEpoch}.png';
      final out = File('${dir.path}/$name');
      await out.writeAsBytes(data.buffer.asUint8List());
      final saved = await _channel.invokeMethod<String>('savePngToGallery', {
        'path': out.path,
        'name': name,
      });
      setState(() {
        _shots++;
        _lastSavedPath = saved ?? 'Pictures/MyToonStudio/$name';
      });
      _toast('Saved to Gallery: $_lastSavedPath');
    } catch (e) {
      _toast('Gallery save failed: $e');
    }
  }

  Future<void> _exportMp4() async {
    if (_renderingMp4) return;
    setState(() {
      _renderingMp4 = true;
      _playing = true;
    });
    try {
      final b = _stageKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (b == null) return;
      final dir = await getTemporaryDirectory();
      final framePaths = <String>[];
      const count = 45;
      for (int i = 0; i < count; i++) {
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
        await WidgetsBinding.instance.endOfFrame;
        final img = await b.toImage(pixelRatio: 1.5);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        if (bytes != null) {
          final f = File('${dir.path}/frame_${i.toString().padLeft(3, '0')}.png');
          await f.writeAsBytes(bytes.buffer.asUint8List());
          framePaths.add(f.path);
        }
      }
      final saved = await _channel.invokeMethod<String>('exportMp4', {
        'frames': framePaths,
        'fps': _fps,
        'width': 1280,
        'height': 720,
      });
      setState(() => _lastSavedPath = saved ?? 'Movies/MyToonStudio');
      _toast('MP4 exported: $_lastSavedPath');
    } catch (e) {
      _toast('MP4 export failed: $e');
    } finally {
      setState(() {
        _renderingMp4 = false;
        _playing = false;
      });
    }
  }

  Future<void> _saveJson() async {
    try {
      final dir = await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/toon_scene_${DateTime.now().millisecondsSinceEpoch}.json');
      await file.writeAsString(jsonEncode({
        'fps': _fps,
        'frame': _frame,
        'bgImagePath': _bgImagePath,
        'audioPath': _audioUriOrPath,
        'vfx': _vfx,
        'overlay': _overlay,
        'transition': _transition,
        'preset': _preset,
        'actors': _stage.map((e) => e.toJson()).toList(),
      }));
      setState(() => _lastSavedPath = file.path);
      _toast('JSON saved');
    } catch (e) {
      _toast('JSON save failed: $e');
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    try {
      _channel.invokeMethod('releaseAudio');
    } catch (_) {}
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
          IconButton(onPressed: _pickBgPng, icon: const Icon(Icons.wallpaper)),
          IconButton(onPressed: _snapshotToGallery, icon: const Icon(Icons.hd)),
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
                  image: _bgImagePath != null
                      ? DecorationImage(image: FileImage(File(_bgImagePath!)), fit: BoxFit.cover)
                      : null,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.black26),
                ),
                child: Stack(
                  children: [
                    Positioned(top: 6, left: 10, child: Text('$_fps FPS | F:$_frame/300 | $_audioLabel')),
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
                onPressed: _renderingMp4 ? null : _togglePlay,
                icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                label: Text(_renderingMp4 ? 'Rendering MP4...' : (_playing ? 'Pause' : 'Play ($_fps FPS)')),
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
                ActionChip(avatar: const Icon(Icons.add_photo_alternate, size: 16), label: const Text('PNG Gallery'), onPressed: _pickCharacterPng),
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
            ActionChip(label: const Text('BG PNG'), onPressed: _pickBgPng),
            ActionChip(
              label: const Text('Clear BG'),
              onPressed: () => setState(() {
                _bgImagePath = null;
                _bgIndex = (_bgIndex + 1) % _bgs.length;
              }),
            ),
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
            _slider('Speed', a.speed, 0.2, 3, (v) => a.speed = v),
          ],
        );
      case StudioTab.audio:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FilledButton.icon(onPressed: _pickAudio, icon: const Icon(Icons.audiotrack), label: const Text('Pick MP3 / WAV')),
            Text('Selected: $_audioLabel', style: const TextStyle(fontSize: 12)),
            _slider('Volume', _volume, 0, 1, (v) async {
              _volume = v;
              try {
                await _channel.invokeMethod('setVolume', {'volume': v});
              } catch (_) {}
            }),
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
              spacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _renderingMp4 ? null : _exportMp4,
                  icon: const Icon(Icons.movie_creation),
                  label: Text(_renderingMp4 ? 'Rendering...' : 'Export MP4'),
                ),
                OutlinedButton.icon(onPressed: _snapshotToGallery, icon: const Icon(Icons.photo_library), label: Text('PNG ($_shots)')),
                OutlinedButton.icon(onPressed: _saveJson, icon: const Icon(Icons.save), label: const Text('JSON')),
              ],
            ),
            if (_lastSavedPath.isNotEmpty) Text('Saved: $_lastSavedPath', style: const TextStyle(fontSize: 11)),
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
                  child: a.imagePath != null
                      ? Container(
                          width: 140,
                          height: 190,
                          decoration: BoxDeco
