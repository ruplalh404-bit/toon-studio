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

enum StudioTab {
  parts,
  characters,
  library,
  scenes,
  properties,
  audio,
  timeline,
  exportTab,
}

enum Emotion { neutral, talk, angry, silent, happy, sad, fear, surprised }

enum ActionPreset {
  idle,
  walk,
  run,
  sit,
  stand,
  sleep,
  eat,
  drinkTea,
  phoneCall,
  digHoe,
  cutGrass,
  drawWell,
  carryBasket,
  oxCart,
  cycle,
  carDrive,
  pushCart,
  animalWalk,
  birdFlap,
}

class PartSlot {
  String? path;
  double dx;
  double dy;
  double scaleX;
  double scaleY;
  double rotation;
  double opacity;
  double blur;
  bool visible;

  PartSlot({
    this.path,
    this.dx = 0,
    this.dy = 0,
    this.scaleX = 1,
    this.scaleY = 1,
    this.rotation = 0,
    this.opacity = 1,
    this.blur = 0,
    this.visible = true,
  });

  Map<String, dynamic> toJson() => {
        'path': path,
        'dx': dx,
        'dy': dy,
        'scaleX': scaleX,
        'scaleY': scaleY,
        'rotation': rotation,
        'opacity': opacity,
        'blur': blur,
        'visible': visible,
      };
}

class StudioCharacter {
  final String id;
  String name;
  String viewMode = 'Front';
  bool isAnimalOrBird = false;
  bool flipLR = false;
  bool lipSync = true;
  bool pathLoop = true;
  bool carMode = false;

  Emotion emotion = Emotion.neutral;
  ActionPreset action = ActionPreset.idle;

  double x = 0;
  double y = 0;
  double scaleX = 1;
  double scaleY = 1;
  double rotation = 0;
  double opacity = 1;
  double speed = 1;

  final PartSlot hairBack = PartSlot(dy: -72, scaleX: 1.15, scaleY: 1.15);
  final PartSlot head = PartSlot(dy: -68);
  final PartSlot hairFront = PartSlot(dy: -84);
  final PartSlot beard = PartSlot(dy: -44, visible: false);
  final PartSlot eyes = PartSlot(dy: -78);
  final PartSlot body = PartSlot(dy: 10);
  final PartSlot armL = PartSlot(dx: -54, dy: 14);
  final PartSlot armR = PartSlot(dx: 54, dy: 14);
  final PartSlot legL = PartSlot(dx: -24, dy: 82);
  final PartSlot legR = PartSlot(dx: 24, dy: 82);

  final PartSlot propR = PartSlot(dx: 12, dy: 42, visible: false);
  final PartSlot propL = PartSlot(dx: -12, dy: 42, visible: false);
  final PartSlot propMouth = PartSlot(dx: 42, dy: -50, visible: false);

  final List<PartSlot> mouths = List.generate(8, (_) => PartSlot(dy: -50));
  final List<PartSlot> brows = List.generate(8, (_) => PartSlot(dy: -92));

  StudioCharacter(this.id, this.name);

  PartSlot activeMouth(bool talkOpen) {
    if (emotion == Emotion.silent) return mouths[3];
    if (emotion == Emotion.talk && lipSync) return mouths[talkOpen ? 1 : 0];
    return mouths[emotion.index.clamp(0, 7)];
  }

  PartSlot activeBrow() => brows[emotion.index.clamp(0, 7)];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'viewMode': viewMode,
        'isAnimalOrBird': isAnimalOrBird,
        'flipLR': flipLR,
        'lipSync': lipSync,
        'pathLoop': pathLoop,
        'carMode': carMode,
        'emotion': emotion.name,
        'action': action.name,
        'x': x,
        'y': y,
        'scaleX': scaleX,
        'scaleY': scaleY,
        'rotation': rotation,
        'opacity': opacity,
        'speed': speed,
        'hairBack': hairBack.toJson(),
        'head': head.toJson(),
        'hairFront': hairFront.toJson(),
        'beard': beard.toJson(),
        'eyes': eyes.toJson(),
        'body': body.toJson(),
        'armL': armL.toJson(),
        'armR': armR.toJson(),
        'legL': legL.toJson(),
        'legR': legR.toJson(),
        'propR': propR.toJson(),
        'propL': propL.toJson(),
        'propMouth': propMouth.toJson(),
        'mouths': mouths.map((e) => e.toJson()).toList(),
        'brows': brows.map((e) => e.toJson()).toList(),
      };
}

class SceneItem {
  String title;
  String? bgPath;
  bool greenBg;
  int durationSec;
  SceneItem(this.title, {this.bgPath, this.greenBg = false, this.durationSec = 10});
}

class MyToonStudioApp extends StatelessWidget {
  const MyToonStudioApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'My Toon Studio',
        theme: ThemeData(colorSchemeSeed: Colors.deepPurple, useMaterial3: true),
        home: const StudioWorkspace(),
      );
}

class StudioWorkspace extends StatefulWidget {
  const StudioWorkspace({super.key});
  @override
  State<StudioWorkspace> createState() => _StudioWorkspaceState();
}

class _StudioWorkspaceState extends State<StudioWorkspace> {
  static const _channel = MethodChannel('com.mytoonstudio/media');
  final GlobalKey _stageKey = GlobalKey();

  StudioTab _tab = StudioTab.parts;
  final List<StudioCharacter> _chars = [StudioCharacter('c1', 'Hero 1')];
  int _selectedChar = 0;
  String _selectedPartKey = 'head';

  final List<SceneItem> _scenes = [SceneItem('Scene 1')];
  int _selectedScene = 0;

  final int _fps = 30;
  int _frame = 0;
  int _exportMinutes = 1;
  double _volume = 0.85;
  String? _audioPath;
  String _audioName = 'None';
  String _lastSaved = '';
  bool _playing = false;
  bool _rendering = false;
  Timer? _timer;

  StudioCharacter get _c => _chars[_selectedChar.clamp(0, _chars.length - 1)];
  SceneItem get _scene => _scenes[_selectedScene.clamp(0, _scenes.length - 1)];

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<String?> _pickFile(String mime) async {
    try {
      final res = await _channel.invokeMethod('pickFile', {'mime': mime});
      return res?['path'] as String?;
    } catch (e) {
      _toast('Pick error: $e');
      return null;
    }
  }

  PartSlot _slotByKey(StudioCharacter c, String key) {
    if (key.startsWith('mouth_')) {
      final idx = int.tryParse(key.split('_').last) ?? 0;
      return c.mouths[idx.clamp(0, 7)];
    }
    if (key.startsWith('brow_')) {
      final idx = int.tryParse(key.split('_').last) ?? 0;
      return c.brows[idx.clamp(0, 7)];
    }
    return switch (key) {
      'hairBack' => c.hairBack,
      'hairFront' => c.hairFront,
      'beard' => c.beard,
      'eyes' => c.eyes,
      'body' => c.body,
      'armL' => c.armL,
      'armR' => c.armR,
      'legL' => c.legL,
      'legR' => c.legR,
      'propR' => c.propR,
      'propL' => c.propL,
      'propMouth' => c.propMouth,
      _ => c.head,
    };
  }

  Future<void> _attachPart(String key) async {
    final path = await _pickFile('image/*');
    if (path == null) return;
    setState(() {
      _selectedPartKey = key;
      final s = _slotByKey(_c, key);
      s.path = path;
      s.visible = true;
    });
    _toast('$key PNG attached');
  }

  Future<void> _saveProjectJson() async {
    try {
      final dir = await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
      final f = File('${dir.path}/my_toon_studio_${DateTime.now().millisecondsSinceEpoch}.json');
      await f.writeAsString(jsonEncode({
        'scene': _scene.title,
        'characters': _chars.map((e) => e.toJson()).toList(),
      }));
      setState(() => _lastSaved = f.path);
      _toast('Project JSON saved');
    } catch (e) {
      _toast('JSON error: $e');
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
        _frame++;
        for (final c in _chars) {
          final step = switch (c.action) {
            ActionPreset.run => 2.7,
            ActionPreset.walk || ActionPreset.pushCart || ActionPreset.animalWalk => 1.35,
            ActionPreset.cycle => 2.2,
            ActionPreset.carDrive => 3.5,
            ActionPreset.oxCart => 1.1,
            _ => 0.0,
          };
          if (step > 0 && c.pathLoop) {
            c.x += (c.flipLR ? -step : step) * c.speed;
            if (c.x > 165) c.x = -165;
            if (c.x < -165) c.x = 165;
          }
        }
      });
    });
  }

  Future<void> _snapshotPng() async {
    try {
      final b = _stageKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (b == null) return;
      final img = await b.toImage(pixelRatio: 2.0);
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return;
      final dir = await getTemporaryDirectory();
      final name = 'my_toon_${DateTime.now().millisecondsSinceEpoch}.png';
      final f = File('${dir.path}/$name');
      await f.writeAsBytes(bytes.buffer.asUint8List());
      final saved = await _channel.invokeMethod<String>('savePngToGallery', {'path': f.path, 'name': name});
      setState(() => _lastSaved = saved ?? 'Pictures/MyToonStudio/$name');
      _toast('PNG saved: $_lastSaved');
    } catch (e) {
      _toast('PNG error: $e');
    }
  }

  Future<void> _exportMp4() async {
    if (_rendering) return;
    final total = (_exportMinutes * 60 * _fps).clamp(30, 600);
    setState(() {
      _rendering = true;
      _playing = true;
    });
    try {
      final b = _stageKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (b == null) return;
      final dir = await getTemporaryDirectory();
      final frames = <String>[];
      for (int i = 0; i < total; i++) {
        setState(() => _frame++);
        await WidgetsBinding.instance.endOfFrame;
        final img = await b.toImage(pixelRatio: 1.2);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        if (bytes != null) {
          final f = File('${dir.path}/frame_${i.toString().padLeft(4, '0')}.png');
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
      _toast('MP4 exported ($total frames)');
    } catch (e) {
      _toast('MP4 error: $e');
    } finally {
      setState(() {
        _rendering = false;
        _playing = false;
      });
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
    final t = _playing ? _frame * 0.18 * _c.speed : 0.0;
    final talkOpen = _playing && (_frame % 10 < 5);
    final blink = _playing && (_frame % 95 < 4);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Toon Studio'),
        actions: [
          IconButton(
            icon: const Icon(Icons.wallpaper),
            onPressed: () async {
              final p = await _pickFile('image/*');
              if (p != null) setState(() => _scene.bgPath = p);
            },
          ),
          IconButton(icon: const Icon(Icons.save), onPressed: _saveProjectJson),
          IconButton(icon: const Icon(Icons.photo_library), onPressed: _snapshotPng),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            child: Row(
              children: [
                Text(
                  '${_scene.title} | $_fps FPS | F:$_frame | Audio:$_audioName',
                  style: const TextStyle(fontSize: 11),
                ),
                const Spacer(),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.person_add),
                  onPressed: () => setState(() {
                    _chars.add(StudioCharacter('c${_chars.length + 1}', 'Hero ${_chars.length + 1}')..x = 65);
                    _selectedChar = _chars.length - 1;
                  }),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                for (final tab in StudioTab.values)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: ChoiceChip(
                      label: Text(tab.name),
                      selected: _tab == tab,
                      onSelected: (_) => setState(() => _tab = tab),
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
                  color: _scene.greenBg ? const Color(0xFF00B140) : const Color(0xFF1E293B),
                  image: !_scene.greenBg && _scene.bgPath != null
                      ? DecorationImage(image: FileImage(File(_scene.bgPath!)), fit: BoxFit.cover)
                      : null,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    for (int i = 0; i < _chars.length; i++) _drawChar(_chars[i], i, t, blink, talkOpen),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            flex: 4,
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: _buildTabPanel(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _rendering ? null : _togglePlay,
                icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                label: Text(_rendering ? 'Exporting MP4...' : (_playing ? 'Pause' : 'Play Animation')),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabPanel() {
    final c = _c;
    final slot = _slotByKey(c, _selectedPartKey);

    switch (_tab) {
      case StudioTab.parts:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final k in [
                  'hairBack',
                  'head',
                  'hairFront',
                  'beard',
                  'eyes',
                  'body',
                  'armL',
                  'armR',
                  'legL',
                  'legR',
                  'propR',
                  'propL',
                  'propMouth',
                ])
                  ChoiceChip(
                    label: Text(k),
                    selected: _selectedPartKey == k,
                    onSelected: (_) => setState(() => _selectedPartKey = k),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                FilledButton.icon(
                  onPressed: () => _attachPart(_selectedPartKey),
                  icon: const Icon(Icons.add_photo_alternate),
                  label: Text('Attach $_selectedPartKey'),
                ),
                Switch(value: slot.visible, onChanged: (v) => setState(() => slot.visible = v)),
              ],
            ),
            _slider('Part X', slot.dx, -140, 140, (v) => slot.dx = v),
            _slider('Part Y', slot.dy, -140, 140, (v) => slot.dy = v),
            _slider('Scale X', slot.scaleX, 0.3, 2.5, (v) => slot.scaleX = v),
            _slider('Scale Y', slot.scaleY, 0.3, 2.5, (v) => slot.scaleY = v),
          ],
        );

      case StudioTab.characters:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              children: [
                for (final mode in ['Front', 'Side', 'Back'])
                  ChoiceChip(
                    label: Text(mode),
                    selected: c.viewMode == mode,
                    onSelected: (_) => setState(() => c.viewMode = mode),
                  ),
              ],
            ),
            SwitchListTile(
              dense: true,
              title: const Text('Lip-Sync'),
              value: c.lipSync,
              onChanged: (v) => setState(() => c.lipSync = v),
            ),
            SwitchListTile(
              dense: true,
              title: const Text('Flip L/R'),
              value: c.flipLR,
              onChanged: (v) => setState(() => c.flipLR = v),
            ),
            SwitchListTile(
              dense: true,
              title: const Text('Animal / Bird Rig'),
              value: c.isAnimalOrBird,
              onChanged: (v) => setState(() => c.isAnimalOrBird = v),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final e in Emotion.values)
                  ChoiceChip(
                    label: Text(e.name),
                    selected: c.emotion == e,
                    onSelected: (_) => setState(() => c.emotion = e),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            const Text('8 Mouth / 8 Eyebrow PNGs', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            Wrap(
              spacing: 4,
              children: [
                for (int i = 0; i < 8; i++)
                  ActionChip(
                    label: Text('M${i + 1}${c.mouths[i].path != null ? "✓" : ""}'),
                    onPressed: () => _attachPart('mouth_$i'),
                  ),
              ],
            ),
            Wrap(
              spacing: 4,
              children: [
                for (int i = 0; i < 8; i++)
                  ActionChip(
                    label: Text('B${i + 1}${c.brows[i].path != null ? "✓" : ""}'),
                    onPressed: () => _attachPart('brow_$i'),
                  ),
              ],
            ),
          ],
        );

      case StudioTab.library:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              children: [
                FilledButton.icon(
                  onPressed: () => setState(() {
                    _chars.add(StudioCharacter('c${_chars.length + 1}', 'Hero ${_chars.length + 1}')..x = 60);
                    _selectedChar = _chars.length - 1;
                  }),
                  icon: const Icon(Icons.person_add),
                  label: const Text('+ Hero'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _attachPart('propR'),
                  icon: const Icon(Icons.directions_car),
                  label: const Text('+ Car / Prop'),
                ),
                FilterChip(
                  label: const Text('Loop Walk'),
                  selected: c.pathLoop,
                  onSel
