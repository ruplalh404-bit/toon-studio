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

enum StudioTab { parts, characters, library, scenes, properties, audio, timeline, exportTab }
enum CharacterView { front, side, back }

class StudioActor {
  final String id;
  String name;
  String category;

  // Modular transparent PNG parts
  String? headPng;
  String? bodyPng;
  String? mouthClosedPng;
  String? mouthOpenPng;
  String? armLeftPng;
  String? armRightPng;
  String? legLeftPng;
  String? legRightPng;

  CharacterView view = CharacterView.front;
  bool lipSync = true;
  bool carMode = false;
  bool flipLR = false;
  bool pathMotion = false;
  bool chromaKey = true;

  double posX = 0;
  double posY = 0;
  double scaleX = 1;
  double scaleY = 1;
  double rotationDeg = 0;
  double opacity = 1;
  double blur = 0;
  double speed = 1;

  StudioActor(this.id, this.name, {this.category = 'Humans'});

  StudioActor copy(String newId) => StudioActor(newId, '$name+', category: category)
    ..headPng = headPng
    ..bodyPng = bodyPng
    ..mouthClosedPng = mouthClosedPng
    ..mouthOpenPng = mouthOpenPng
    ..armLeftPng = armLeftPng
    ..armRightPng = armRightPng
    ..legLeftPng = legLeftPng
    ..legRightPng = legRightPng
    ..view = view
    ..lipSync = lipSync
    ..carMode = carMode
    ..flipLR = flipLR
    ..pathMotion = pathMotion
    ..chromaKey = chromaKey
    ..posX = posX + 18
    ..posY = posY
    ..scaleX = scaleX
    ..scaleY = scaleY
    ..rotationDeg = rotationDeg
    ..opacity = opacity
    ..blur = blur
    ..speed = speed;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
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
  StudioTab _tab = StudioTab.parts;

  final List<StudioActor> _library = [
    StudioActor('l1', 'Hero', category: 'Humans'),
    StudioActor('l2', 'Car Prop', category: 'Props')..carMode = true,
    StudioActor('l3', 'Loop Walk', category: 'Loopers')..pathMotion = true,
  ];
  final List<StudioActor> _stage = [StudioActor('a1', 'Actor 1')];
  int _selected = 0;

  String? _bgImagePath;
  int _bgIndex = 1; // 0: light, 1: green screen, 2: dark, 3: teal
  int _fps = 30;
  int _frame = 0;
  int _shots = 0;
  String? _audioPath;
  String _audioLabel = 'None';
  double _volume = 0.8;
  String _lastSaved = '';
  bool _playing = false;
  bool _rendering = false;
  Timer? _timer;

  static const _bgs = [
    Color(0xFFF3EFEA),
    Color(0xFF00B140),
    Color(0xFF0F172A),
    Color(0xFF0F766E),
  ];

  StudioActor get _actor => _stage[_selected.clamp(0, _stage.length - 1)];

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<String?> _pickImage({String mime = 'image/png'}) async {
    try {
      final res = await _channel.invokeMethod('pickFile', {'mime': mime});
      return res?['path'] as String?;
    } catch (e) {
      _toast('Pick failed: $e');
      return null;
    }
  }

  Future<void> _setPart(String key) async {
    final path = await _pickImage(mime: 'image/*');
    if (path == null) return;
    final a = _actor;
    setState(() {
      switch (key) {
        case 'head':
          a.headPng = path;
          break;
        case 'body':
          a.bodyPng = path;
          break;
        case 'mouthClosed':
          a.mouthClosedPng = path;
          break;
        case 'mouthOpen':
          a.mouthOpenPng = path;
          break;
        case 'armL':
          a.armLeftPng = path;
          break;
        case 'armR':
          a.armRightPng = path;
          break;
        case 'legL':
          a.legLeftPng = path;
          break;
        case 'legR':
          a.legRightPng = path;
          break;
      }
    });
    _toast('$key PNG attached');
  }

  Future<void> _pickBg() async {
    final path = await _pickImage(mime: 'image/*');
    if (path == null) return;
    setState(() => _bgImagePath = path);
    _toast('Background PNG loaded');
  }

  Future<void> _pickAudio() async {
    try {
      final res = await _channel.invokeMethod('pickFile', {'mime': 'audio/*'});
      final path = res?['path'] as String?;
      final name = (res?['name'] as String?) ?? 'audio.mp3';
      if (path == null) return;
      setState(() {
        _audioPath = path;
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
    if (_audioPath != null) {
      try {
        await _channel.invokeMethod('playAudio', {'path': _audioPath, 'volume': _volume});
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
      final img = await b.toImage(pixelRatio: 2.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return;
      final dir = await getTemporaryDirectory();
      final name = 'toon_snap_${DateTime.now().millisecondsSinceEpoch}.png';
      final out = File('${dir.path}/$name');
      await out.writeAsBytes(data.buffer.asUint8List());
      final saved = await _channel.invokeMethod<String>('savePngToGallery', {'path': out.path, 'name': name});
      setState(() {
        _shots++;
        _lastSaved = saved ?? 'Pictures/MyToonStudio/$name';
      });
      _toast('Saved to Gallery: $_lastSaved');
    } catch (e) {
      _toast('PNG save failed: $e');
    }
  }

  Future<void> _exportMp4() async {
    if (_rendering) return;
    setState(() {
      _rendering = true;
      _playing = true;
    });
    try {
      final b = _stageKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (b == null) return;
      final dir = await getTemporaryDirectory();
      final frames = <String>[];
      for (int i = 0; i < 60; i++) {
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
          final f = File('${dir.path}/f_${i.toString().padLeft(3, '0')}.png');
          await f.writeAsBytes(bytes.buffer.asUint8List());
          frames.add(f.path);
        }
      }
      final saved = await _channel.invokeMethod<String>('exportMp4', {
        'frames': frames,
        'fps': _fps,
        'width': 1280,
        'height': 720,
      });
      setState(() => _lastSaved = saved ?? 'Movies/MyToonStudio');
      _toast('MP4 saved: $_lastSaved');
    } catch (e) {
      _toast('MP4 failed: $e');
    } finally {
      setState(() {
        _rendering = false;
        _playing = false;
      });
    }
  }

  Future<void> _saveJson() async {
    try {
      final dir = await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/toon_${DateTime.now().millisecondsSinceEpoch}.json');
      await file.writeAsString(jsonEncode({
        'fps': _fps,
        'frame': _frame,
        'bgImagePath': _bgImagePath,
        'audioPath': _audioPath,
        'actors': _stage.map((e) => e.toJson()).toList(),
      }));
      setState(() => _lastSaved = file.path);
      _toast('JSON saved');
    } catch (e) {
      _toast('JSON failed: $e');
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
    final bob = _playing ? math.sin(phase * 2).abs() * -7.0 : 0.0;
    final blink = _playing && (_frame % 90 < 4);
    final mouthOpen = _playing && a.lipSync && a.view != CharacterView.back && (_frame % 12 < 6);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Toon Studio'),
        actions: [
          IconButton(onPressed: _pickBg, icon: const Icon(Icons.wallpaper)),
          IconButton(onPressed: _snapshotToGallery, icon: const Icon(Icons.photo_library)),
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
                  color: _bgImagePath != null ? Colors.black : (a.chromaKey ? _bgs[1] : _bgs[_bgIndex]),
                  image: _bgImagePath != null
                      ? DecorationImage(image: FileImage(File(_bgImagePath!)), fit: BoxFit.cover)
                      : null,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.black26),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      top: 6,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        color: Colors.black45,
                        child: Text('$_fps FPS | F:$_frame/300 | $_audioLabel', style: const TextStyle(color: Colors.white, fontSize: 11)),
                      ),
                    ),
                    for (int i = 0; i < _stage.length; i++) _rigActor(_stage[i], i, leg, arm, bob, blink, mouthOpen),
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
                onPressed: _rendering ? null : _togglePlay,
                icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                label: Text(_rendering ? 'Rendering MP4...' : (_playing ? 'Pause' : 'Play ($_fps FPS)')),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _panel(StudioActor a) {
    switch (_tab) {
      case StudioTab.parts:
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _partChip('Head PNG', 'head', a.headPng != null),
            _partChip('Body PNG', 'body', a.bodyPng != null),
            _partChip('Mouth Closed', 'mouthClosed', a.mouthClosedPng != null),
            _partChip('Mouth Open', 'mouthOpen', a.mouthOpenPng != null),
            _partChip('Arm L', 'armL', a.armLeftPng != null),
            _partChip('Arm R', 'armR', a.armRightPng != null),
            _partChip('Leg L', 'legL', a.legLeftPng != null),
            _partChip('Leg R', 'legR', a.legRightPng != null),
            ActionChip(
              label: const Text('Clear Parts'),
              onPressed: () => setState(() {
                a.headPng = a.bodyPng = a.mouthClosedPng = a.mouthOpenPng = null;
                a.armLeftPng = a.armRightPng = a.legLeftPng = a.legRightPng = null;
              }),
            ),
          ],
        );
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
                FilterChip(label: const Text('Green BG'), selected: a.chromaKey, onSelected: (v) => setState(() => a.chromaKey = v)),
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
            ActionChip(label: const Text('BG PNG'), onPressed: _pickBg),
            ActionChip(
              label: const Text('Clear BG'),
              onPressed: () => setState(() {
                _bgImagePath = null;
                _bgIndex = (_bgIndex + 1) % _bgs.length;
              }),
            ),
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
                  onPressed: _rendering ? null : _exportMp4,
                  icon: const Icon(Icons.movie_creation),
                  label: Text(_rendering ? 'Rendering...' : 'Export MP4'),
                ),
                OutlinedButton.icon(onPressed: _snapshotToGallery, icon: const Icon(Icons.photo_library), label: Text('PNG ($_shots)')),
                OutlinedButton.icon(onPressed: _saveJson, icon: const Icon(Icons.save), label: const Text('JSON')),
              ],
            ),
            if (_lastSaved.isNotEmpty) Text('Saved: $_lastSaved', style: const TextStyle(fontSize: 11)),
          ],
        );
    }
  }

  Widget _partChip(String label, String key, bool loaded) => ActionChip(
        avatar: Icon(loaded ? Icons.check_circle : Icons.add_photo_alternate, size: 16),
        label: Text(label),
        onPressed: () => _setPart(key),
      );

  Widget _slider(String label, double val, double min, double max, void Function(double) cb) => Row(
        children: [
          SizedBox(width: 82, child: Text(label, style: const TextStyle(fontSize: 12))),
          Expanded(child: Slider(value: val.clamp(min, max), min: min, max: max, onChanged: (v) => setState(() => cb(v)))),
          SizedBox(width: 40, child: Text(val.toStringAsFixed(1), style: const TextStyle(fontSize: 11))),
        ],
      );
    Widget _rigActor(StudioActor a, int i, double leg, double arm, double bob, bool blink, bool mouthOpen) {
    final mouthPath = mouthOpen ? (a.mouthOpenPng ?? a.mouthClosedPng) : (a.mouthClosedPng ?? a.mouthOpenPng);
    return Positioned(
      left: 95 + a.posX,
      top: 56 + a.posY,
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
                child: Container(
                  decoration: BoxDecoration(
                    border: i == _selected ? Border.all(color: Colors.amber, width: 1.5) : null,
                  ),
                  child: Transform.translate(
                    offset: Offset(0, bob - (a.carMode ? 16 : 0)),
                    child: SizedBox(
                      width: 160,
                      height: 225,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned(
                            bottom: 4,
                            left: 44,
                            child: Transform.rotate(
                              angle: leg,
                              alignment: Alignment.topCenter,
                              child: _partView(a.legLeftPng, 28, 76, Colors.blueGrey.shade700, 'L-LEG'),
                            ),
                          ),
                          Positioned(
                            bottom: 4,
                            right: 44,
                            child: Transform.rotate(
                              angle: -leg,
                              alignment: Alignment.topCenter,
                              child: _partView(a.legRightPng, 28, 76, Colors.blueGrey.shade900, 'R-LEG'),
                            ),
                          ),
                          if (a.view != CharacterView.side) ...[
                            Positioned(
                              top: 86,
                              left: 10,
                              child: Transform.rotate(
                                angle: -arm,
                                alignment: Alignment.topCenter,
                                child: _partView(a.armLeftPng, 26, 68, Colors.purple.shade700, 'L-ARM'),
                              ),
                            ),
                            Positioned(
                              top: 86,
                              right: 10,
                              child: Transform.rotate(
                                angle: arm,
                                alignment: Alignment.topCenter,
                                child: _partView(a.armRightPng, 26, 68, Colors.purple.shade700, 'R-ARM'),
                              ),
                            ),
                          ],
                          Positioned(
                            top: 76,
                            child: _partView(a.bodyPng, a.view == CharacterView.side ? 56 : 84, 82, Colors.purple, 'BODY'),
                          ),
                          Positioned(
                            top: 6,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                _partView(a.headPng, 72, 70, Colors.brown.shade400, 'HEAD'),
                                if (mouthPath != null && a.view != CharacterView.back)
                                  Positioned(
                                    bottom: 8,
                                    child: Image.file(File(mouthPath), width: 32, height: 18, fit: BoxFit.contain),
                                  )
                                else if (a.view != CharacterView.back) ...[
                                  Positioned(top: 18, child: Text(blink ? '--' : 'o o', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold))),
                                  Positioned(bottom: 10, child: Text(mouthOpen ? 'O' : '-', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
                                ],
                              ],
                            ),
                          ),
                          if (a.carMode) Positioned(bottom: -4, child: _partView(null, 190, 52, Colors.redAccent, 'CAR')),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _partView(String? path, double w, double h, Color fallback, String label) {
    if (path != null) {
      return Image.file(File(path), width: w, height: h, fit: BoxFit.contain);
    }
    return Container(
      width: w,
      height: h,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fallback.withOpacity(0.85),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.black, width: 1.5),
      ),
      child: Text(label, style: const TextStyle(fontSize: 8, color: Colors.white, fontWeight: FontWeight.bold)),
    );
  }
}
