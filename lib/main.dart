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

enum StudioTab { rigParts, expressions, actions, vehicles, blurVfx, audio, exportTab }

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

class PartTransform {
  String? path;
  double dx;
  double dy;
  double scale;
  double blur;
  bool visible;

  PartTransform({
    this.path,
    this.dx = 0,
    this.dy = 0,
    this.scale = 1,
    this.blur = 0,
    this.visible = true,
  });

  Map<String, dynamic> toJson() => {
        'path': path,
        'dx': dx,
        'dy': dy,
        'scale': scale,
        'blur': blur,
        'visible': visible,
      };
}

class StudioActor {
  final String id;
  String name;
  bool isAnimalOrBird = false;
  bool flipLR = false;
  bool lipSync = true;
  bool autoActionMotion = true;

  Emotion emotion = Emotion.neutral;
  ActionPreset action = ActionPreset.idle;

  double stageX = 0;
  double stageY = 0;
  double stageScale = 1;
  double rotationDeg = 0;
  double speed = 1;

  // Core body + hair + beard
  final PartTransform hairBack = PartTransform(dy: -72, scale: 1.15);
  final PartTransform head = PartTransform(dy: -68);
  final PartTransform beard = PartTransform(dy: -44, visible: false);
  final PartTransform eyes = PartTransform(dy: -78);
  final PartTransform hairFront = PartTransform(dy: -84);
  final PartTransform body = PartTransform(dy: 10);
  final PartTransform armL = PartTransform(dx: -54, dy: 14);
  final PartTransform armR = PartTransform(dx: 54, dy: 14);
  final PartTransform legL = PartTransform(dx: -24, dy: 82);
  final PartTransform legR = PartTransform(dx: 24, dy: 82);

  // Separate props: Right hand, Left hand, Mouth (e.g. bird carrying letter/news)
  final PartTransform propR = PartTransform(dx: 12, dy: 42, visible: false);
  final PartTransform propL = PartTransform(dx: -12, dy: 42, visible: false);
  final PartTransform propMouth = PartTransform(dx: 42, dy: -50, visible: false);

  // 8 Mouths & 8 Eyebrows
  final List<PartTransform> mouths = List.generate(8, (_) => PartTransform(dy: -50));
  final List<PartTransform> brows = List.generate(8, (_) => PartTransform(dy: -92));

  StudioActor(this.id, this.name);

  PartTransform activeMouth(bool talkOpen) {
    if (emotion == Emotion.silent) return mouths[3];
    if (emotion == Emotion.talk && lipSync) return mouths[talkOpen ? 1 : 0];
    return mouths[emotion.index.clamp(0, 7)];
  }

  PartTransform activeBrow() => brows[emotion.index.clamp(0, 7)];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'isAnimalOrBird': isAnimalOrBird,
        'flipLR': flipLR,
        'lipSync': lipSync,
        'emotion': emotion.name,
        'action': action.name,
        'stageX': stageX,
        'stageY': stageY,
        'stageScale': stageScale,
        'rotationDeg': rotationDeg,
        'speed': speed,
        'hairBack': hairBack.toJson(),
        'head': head.toJson(),
        'beard': beard.toJson(),
        'eyes': eyes.toJson(),
        'hairFront': hairFront.toJson(),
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

  StudioTab _tab = StudioTab.rigParts;
  final List<StudioActor> _actors = [StudioActor('a1', 'Character 1')];
  int _selected = 0;
  String _selectedPartKey = 'head';

  String? _bgPath;
  int _fps = 30;
  int _frame = 0;
  int _exportMinutes = 1;
  String? _audioPath;
  String _audioName = 'None';
  double _volume = 0.8;
  String _lastSaved = '';
  bool _playing = false;
  bool _rendering = false;
  Timer? _timer;

  StudioActor get _actor => _actors[_selected.clamp(0, _actors.length - 1)];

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

  PartTransform _partByKey(StudioActor a, String key) {
    if (key.startsWith('mouth_')) {
      final idx = int.tryParse(key.split('_').last) ?? 0;
      return a.mouths[idx.clamp(0, 7)];
    }
    if (key.startsWith('brow_')) {
      final idx = int.tryParse(key.split('_').last) ?? 0;
      return a.brows[idx.clamp(0, 7)];
    }
    switch (key) {
      case 'hairBack':
        return a.hairBack;
      case 'hairFront':
        return a.hairFront;
      case 'beard':
        return a.beard;
      case 'eyes':
        return a.eyes;
      case 'body':
        return a.body;
      case 'armL':
        return a.armL;
      case 'armR':
        return a.armR;
      case 'legL':
        return a.legL;
      case 'legR':
        return a.legR;
      case 'propR':
        return a.propR;
      case 'propL':
        return a.propL;
      case 'propMouth':
        return a.propMouth;
      default:
        return a.head;
    }
  }

  Future<void> _attachPartPng(String key) async {
    final path = await _pickFile('image/*');
    if (path == null) return;
    setState(() {
      _selectedPartKey = key;
      final p = _partByKey(_actor, key);
      p.path = path;
      p.visible = true;
    });
    _toast('$key PNG attached');
  }

  Future<void> _saveRigJson() async {
    try {
      final dir = await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/rig_${_actor.id}_${DateTime.now().millisecondsSinceEpoch}.json');
      await file.writeAsString(jsonEncode(_actor.toJson()));
      setState(() => _lastSaved = file.path);
      _toast('Rig saved');
    } catch (e) {
      _toast('Save failed: $e');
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
        for (final a in _actors) {
          if (!a.autoActionMotion) continue;
          final moveSpeed = switch (a.action) {
            ActionPreset.run => 2.6,
            ActionPreset.walk || ActionPreset.pushCart || ActionPreset.animalWalk => 1.3,
            ActionPreset.cycle => 2.2,
            ActionPreset.carDrive => 3.5,
            ActionPreset.oxCart => 1.0,
            _ => 0.0,
          };
          if (moveSpeed > 0) {
            a.stageX += (a.flipLR ? -moveSpeed : moveSpeed) * a.speed;
            if (a.stageX > 150) a.stageX = -150;
            if (a.stageX < -150) a.stageX = 150;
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
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return;
      final dir = await getTemporaryDirectory();
      final name = 'toon_snap_${DateTime.now().millisecondsSinceEpoch}.png';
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
    final totalFrames = (_exportMinutes * 60 * _fps).clamp(30, 600);
    setState(() {
      _rendering = true;
      _playing = true;
    });
    try {
      final b = _stageKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (b == null) return;
      final dir = await getTemporaryDirectory();
      final frames = <String>[];
      for (int i = 0; i < totalFrames; i++) {
        setState(() => _frame++);
        await WidgetsBinding.instance.endOfFrame;
        final img = await b.toImage(pixelRatio: 1.2);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        if (bytes != null) {
          final f = File('${dir.path}/f_${i.toString().padLeft(4, '0')}.png');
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
      _toast('MP4 saved ($totalFrames frames): $_lastSaved');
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
    final a = _actor;
    final t = _playing ? _frame * 0.18 * a.speed : 0.0;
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
              if (p != null) setState(() => _bgPath = p);
            },
          ),
          IconButton(icon: const Icon(Icons.save), onPressed: _saveRigJson),
          IconButton(icon: const Icon(Icons.photo_library), onPressed: _snapshotToGallery),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Row(
              children: [
                Text('$_fps FPS | F:$_frame | Audio: $_audioName', style: const TextStyle(fontSize: 11)),
                const Spacer(),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.person_add),
                  onPressed: () => setState(() {
                    _actors.add(StudioActor('a${_actors.length + 1}', 'Char ${_actors.length + 1}')..stageX = 60);
                    _selected = _actors.length - 1;
                  }),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 38,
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
                  color: const Color(0xFF1E293B),
                  image: _bgPath != null
                      ? DecorationImage(image: FileImage(File(_bgPath!)), fit: BoxFit.cover)
                      : null,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    for (int i = 0; i < _actors.length; i++) _drawActor(_actors[i], i, t, blink, talkOpen),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            flex: 4,
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: _buildPanel(a),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _rendering ? null : _togglePlay,
                icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                label: Text(_rendering ? 'Rendering MP4...' : (_playing ? 'Pause' : 'Play Animation')),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPanel(StudioActor a) {
    final p = _partByKey(a, _selectedPartKey);
    switch (_tab) {
      case StudioTab.rigParts:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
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
              spacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: () => _attachPartPng(_selectedPartKey),
                  icon: const Icon(Icons.add_photo_alternate),
                  label: Text('Attach $_selectedPartKey PNG'),
                ),
                Switch(
                  value: p.visible,
                  onChanged: (v) => setState(() => p.visible = v),
                ),
                OutlinedButton(onPressed: _saveRigJson, child: const Text('Save Rig')),
              ],
            ),
            _slider('Offset X', p.dx, -140, 140, (v) => p.dx = v),
            _slider('Offset Y', p.dy, -140, 140, (v) => p.dy = v),
            _slider('Part Scale', p.scale, 0.3, 2.5, (v) => p.scale = v),
          ],
        );

      case StudioTab.expressions:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final e in Emotion.values)
                  ChoiceChip(
                    label: Text(e.name),
                    selected: a.emotion == e,
                    onSelected: (_) => setState(() => a.emotion = e),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            const Text('8 Mouth PNGs', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            Wrap(
              spacing: 4,
              children: [
                for (int i = 0; i < 8; i++)
                  ActionChip(
                    label: Text('M${i + 1}${a.mouths[i].path != null ? "✓" : ""}'),
                    onPressed: () => _attachPartPng('mouth_$i'),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            const Text('8 Eyebrow PNGs', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            Wrap(
              spacing: 4,
              children: [
                for (int i = 0; i < 8; i++)
                  ActionChip(
                    label: Text('B${i + 1}${a.brows[i].path != null ? "✓" : ""}'),
                    onPressed: () => _attachPartPng('brow_$i'),
                  ),
              ],
            ),
          ],
        );

      case StudioTab.actions:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              dense: true,
              title: const Text('Animal / Bird Rig Mode'),
              value: a.isAnimalOrBird,
              onChanged: (v) => setState(() => a.isAnimalOrBird = v),
            ),
            SwitchListTile(
              dense: true,
              title: const Text('Flip Left / Right'),
              value: a.flipLR,
              onChanged: (v) => setState(() => a.flipLR = v),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final act in ActionPreset.values)
                  ChoiceChip(
                    label: Text(act.name),
                    selected: a.action == act,
                    onSelected: (_) => setState(() => a.action = act),
                  ),
              ],
            ),
            _slider('Speed', a.speed, 0.2, 3.0, (v) => a.speed = v),
          ],
        );

      case StudioTab.vehicles:
        return Column(
          children: [
            Wrap(
              spacing: 6,
              children: [
                for (final vAct in [ActionPreset.oxCart, ActionPreset.cycle, ActionPreset.carDrive, ActionPreset.pushCart])
                  ChoiceChip(
                    label: Text(vAct.name),
                    selected: a.action == vAct,
                    onSelected: (_) => setState(() {
                      a.action = vAct;
                      a.propR.visible = true;
                    }),
                  ),
              ],
            ),
            FilledButton.icon(
              onPressed: () => _attachPartPng('propR'),
              icon: const Icon(Icons.directions_car),
              label: const Text('Attach Vehicle / Tool PNG (Right Hand)'),
            ),
            _slider('Stage X', a.stageX, -180, 180, (v) => a.stageX = v),
            _slider('Stage Y', a.stageY, -140, 140, (v) => a.stageY = v),
            _slider('Stage Scale', a.stageScale, 0.4, 2.0, (v) => a.stageScale = v),
          ],
        )
