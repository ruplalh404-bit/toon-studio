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
  bikeRide,
  carDrive,
  pushCart,
  animalwalk,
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

  void applyJson(Map<String, dynamic>? m) {
    if (m == null) return;
    path = m['path'] as String?;
    dx = (m['dx'] as num?)?.toDouble() ?? dx;
    dy = (m['dy'] as num?)?.toDouble() ?? dy;
    scaleX = (m['scaleX'] as num?)?.toDouble() ?? scaleX;
    scaleY = (m['scaleY'] as num?)?.toDouble() ?? scaleY;
    rotation = (m['rotation'] as num?)?.toDouble() ?? rotation;
    opacity = (m['opacity'] as num?)?.toDouble() ?? opacity;
    blur = (m['blur'] as num?)?.toDouble() ?? blur;
    visible = (m['visible'] as bool?) ?? visible;
  }

  PartSlot clone() => PartSlot(
        path: path,
        dx: dx,
        dy: dy,
        scaleX: scaleX,
        scaleY: scaleY,
        rotation: rotation,
        opacity: opacity,
        blur: blur,
        visible: visible,
      );
}

class StudioCharacter {
  final String id;
  String name;
  String gender = 'Male';
  String viewMode = 'Front';
  bool flipLR = false;
  bool lipSync = true;
  bool pathLoop = true;

  Emotion emotion = Emotion.neutral;
  ActionPreset action = ActionPreset.idle;

  double x = 0;
  double y = 0;
  double scaleX = 1;
  double scaleY = 1;
  double rotation = 0;
  double opacity = 1;
  double speed = 1;
  double charBlur = 0;

  final PartSlot hairBack = PartSlot(dy: -74, scaleX: 1.15, scaleY: 1.15);
  final PartSlot head = PartSlot(dy: -68);
  final PartSlot hairFront = PartSlot(dy: -84);
  final PartSlot beard = PartSlot(dy: -46, visible: false);
  final PartSlot eyes = PartSlot(dy: -78);
  final PartSlot body = PartSlot(dy: 10);
  final PartSlot armL = PartSlot(dx: -34, dy: 14);
  final PartSlot armR = PartSlot(dx: 34, dy: 14);
  final PartSlot legL = PartSlot(dx: -20, dy: 82);
  final PartSlot legR = PartSlot(dx: 24, dy: 82);

  final PartSlot vehicle = PartSlot(dx: 0, dy: 64, scaleX: 1.2, scaleY: 1.2, visible: false);
  final PartSlot propR = PartSlot(dx: 56, dy: 28, visible: false);
  final PartSlot propL = PartSlot(dx: -56, dy: 28, visible: false);
  final PartSlot propMouth = PartSlot(dx: 40, dy: -40, visible: false);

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
        'gender': gender,
        'viewMode': viewMode,
        'flipLR': flipLR,
        'lipSync': lipSync,
        'pathLoop': pathLoop,
        'emotion': emotion.name,
        'action': action.name,
        'x': x,
        'y': y,
        'scaleX': scaleX,
        'scaleY': scaleY,
        'rotation': rotation,
        'opacity': opacity,
        'speed': speed,
        'charBlur': charBlur,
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
        'vehicle': vehicle.toJson(),
        'propR': propR.toJson(),
        'propL': propL.toJson(),
        'propMouth': propMouth.toJson(),
        'mouths': mouths.map((e) => e.toJson()).toList(),
        'brows': brows.map((e) => e.toJson()).toList(),
      };

  void applyJson(Map<String, dynamic> m) {
    name = (m['name'] as String?) ?? name;
    gender = (m['gender'] as String?) ?? gender;
    viewMode = (m['viewMode'] as String?) ?? viewMode;
    flipLR = (m['flipLR'] as bool?) ?? flipLR;
    lipSync = (m['lipSync'] as bool?) ?? lipSync;
    pathLoop = (m['pathLoop'] as bool?) ?? pathLoop;
    final emoName = m['emotion'] as String?;
    if (emoName != null) {
      emotion = Emotion.values.firstWhere((e) => e.name == emoName, orElse: () => Emotion.neutral);
    }
    final actName = m['action'] as String?;
    if (actName != null) {
      action = ActionPreset.values.firstWhere((e) => e.name == actName, orElse: () => ActionPreset.idle);
    }
    x = (m['x'] as num?)?.toDouble() ?? x;
    y = (m['y'] as num?)?.toDouble() ?? y;
    scaleX = (m['scaleX'] as num?)?.toDouble() ?? scaleX;
    scaleY = (m['scaleY'] as num?)?.toDouble() ?? scaleY;
    rotation = (m['rotation'] as num?)?.toDouble() ?? rotation;
    opacity = (m['opacity'] as num?)?.toDouble() ?? opacity;
    speed = (m['speed'] as num?)?.toDouble() ?? speed;
    charBlur = (m['charBlur'] as num?)?.toDouble() ?? charBlur;

    hairBack.applyJson(m['hairBack'] as Map<String, dynamic>?);
    head.applyJson(m['head'] as Map<String, dynamic>?);
    hairFront.applyJson(m['hairFront'] as Map<String, dynamic>?);
    beard.applyJson(m['beard'] as Map<String, dynamic>?);
    eyes.applyJson(m['eyes'] as Map<String, dynamic>?);
    body.applyJson(m['body'] as Map<String, dynamic>?);
    armL.applyJson(m['armL'] as Map<String, dynamic>?);
    armR.applyJson(m['armR'] as Map<String, dynamic>?);
    legL.applyJson(m['legL'] as Map<String, dynamic>?);
    legR.applyJson(m['legR'] as Map<String, dynamic>?);
    vehicle.applyJson(m['vehicle'] as Map<String, dynamic>?);
    propR.applyJson(m['propR'] as Map<String, dynamic>?);
    propL.applyJson(m['propL'] as Map<String, dynamic>?);
    propMouth.applyJson(m['propMouth'] as Map<String, dynamic>?);

    final mList = m['mouths'] as List?;
    if (mList != null) {
      for (int i = 0; i < 8 && i < mList.length; i++) {
        mouths[i].applyJson(mList[i] as Map<String, dynamic>?);
      }
    }
    final bList = m['brows'] as List?;
    if (bList != null) {
      for (int i = 0; i < 8 && i < bList.length; i++) {
        brows[i].applyJson(bList[i] as Map<String, dynamic>?);
      }
    }
  }

  StudioCharacter clone() {
    final c = StudioCharacter(id, name);
    c.applyJson(toJson());
    return c;
  }
}

class SceneItem {
  String title;
  String? bgPath;
  bool greenBg;
  int durationSec;
  double bgScale;
  double bgDx;
  double bgDy;
  double bgBlur;

  SceneItem(
    this.title, {
    this.bgPath,
    this.greenBg = false,
    this.durationSec = 10,
    this.bgScale = 1.0,
    this.bgDx = 0,
    this.bgDy = 0,
    this.bgBlur = 0,
  });
}

class MyToonStudioApp extends StatelessWidget {
  const MyToonStudioApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'My Toon Studio',
      theme: ThemeData(colorSchemeSeed: Colors.deepPurple, useMaterial3: true, brightness: Brightness.dark),
      home: const StudioWorkspace(),
    );
  }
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

  final List<String> _undoStack = [];
  Map<String, dynamic> _namedRigs = {};

  StudioCharacter get _c => _chars[_selectedChar.clamp(0, _chars.length - 1)];
  SceneItem get _scene => _scenes[_selectedScene.clamp(0, _scenes.length - 1)];

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _pushUndo() {
    _undoStack.add(jsonEncode({
      'frame': _frame,
      'chars': _chars.map((e) => e.toJson()).toList(),
      'bgScale': _scene.bgScale,
      'bgDx': _scene.bgDx,
      'bgDy': _scene.bgDy,
      'bgBlur': _scene.bgBlur,
    }));
    if (_undoStack.length > 35) _undoStack.removeAt(0);
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    final snap = jsonDecode(_undoStack.removeLast()) as Map<String, dynamic>;
    setState(() {
      _frame = (snap['frame'] as num?)?.toInt() ?? _frame;
      _scene.bgScale = (snap['bgScale'] as num?)?.toDouble() ?? _scene.bgScale;
      _scene.bgDx = (snap['bgDx'] as num?)?.toDouble() ?? _scene.bgDx;
      _scene.bgDy = (snap['bgDy'] as num?)?.toDouble() ?? _scene.bgDy;
      _scene.bgBlur = (snap['bgBlur'] as num?)?.toDouble() ?? _scene.bgBlur;
      final list = snap['chars'] as List?;
      if (list != null && list.length == _chars.length) {
        for (int i = 0; i < list.length; i++) {
          _chars[i].applyJson(list[i] as Map<String, dynamic>);
        }
      }
    });
    _toast('Undo applied');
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
      'vehicle' => c.vehicle,
      'propR' => c.propR,
      'propL' => c.propL,
      'propMouth' => c.propMouth,
      _ => c.head,
    };
  }

  Future<void> _attachPart(String key) async {
    final path = await _pickFile('image/*');
    if (path == null) return;
    _pushUndo();
    setState(() {
      _selectedPartKey = key;
      final s = _slotByKey(_c, key);
      s.path = path;
      s.visible = true;
    });
    _toast('$key PNG attached');
  }

  Future<File> _rigSaveFile() async {
    final dir = await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
    return File('${dir.path}/my_toon_studio_rig.json');
  }

  Future<void> _saveRigJson() async {
    try {
      final f = await _rigSaveFile();
      await f.writeAsString(jsonEncode({
        'scene': _scene.title,
        'characters': _chars.map((e) => e.toJson()).toList(),
      }));
      setState(() => _lastSaved = f.path);
      _toast('Rig & Project saved');
    } catch (e) {
      _toast('Save error: $e');
    }
  }

  Future<void> _saveNamedRigDialog() async {
    final ctrl = TextEditingController(text: _c.name);
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Save Named Rig'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(hintText: 'Rig name')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              _namedRigs[name] = _c.toJson();
              final f = await _rigSaveFile();
              await f.writeAsString(jsonEncode({
                'scene': _scene.title,
                'characters': _chars.map((e) => e.toJson()).toList(),
                'namedRigs': _namedRigs,
              }));
              if (mounted) {
                Navigator.pop(context);
                setState(() {});
                _toast('"$name" rig saved');
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _loadRigJson() async {
    try {
      final f = await _rigSaveFile();
      if (!await f.exists()) {
        _toast('No saved rig found');
        return;
      }
      _pushUndo();
      final data = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      if (data['namedRigs'] is Map) {
        _namedRigs = Map<String, dynamic>.from(data['namedRigs'] as Map);
      }
      final list = data['characters'] as List?;
      if (list != null && list.isNotEmpty) {
        setState(() {
          _chars.clear();
          for (int i = 0; i < list.length; i++) {
            final item = list[i] as Map<String, dynamic>;
            final sc = StudioCharacter((item['id'] as String?) ?? 'c${i + 1}', (item['name'] as String?) ?? 'Hero ${i + 1}');
            sc.applyJson(item);
            _chars.add(sc);
          }
          _selectedChar = 0;
        });
        _toast('Saved rig loaded');
      }
    } catch (e) {
      _toast('Load error: $e');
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
          double step = 0;
          switch (c.action) {
            case ActionPreset.run:
              step = 2.8;
              break;
            case ActionPreset.walk:
            case ActionPreset.pushCart:
            case ActionPreset.animalwalk:
              step = 1.35;
              break;
            case ActionPreset.cycle:
              step = 2.2;
              break;
            case ActionPreset.bikeRide:
              step = 2.9;
              break;
            case ActionPreset.carDrive:
              step = 3.6;
              break;
            case ActionPreset.oxCart:
              step = 1.1;
              break;
            default:
              step = 0;
          }
          if (step > 0 && c.pathLoop) {
            c.x += (c.flipLR ? -step : step) * c.speed;
            if (c.x > 170) c.x = -170;
            if (c.x < -170) c.x = 170;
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

  String _fmtSec(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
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
    final c = _c;
    final t = _playing ? _frame * 0.18 * c.speed : 0.0;
    final talkOpen = _playing && (_frame % 10 < 5);
    final blink = _playing && (_frame % 95 < 4);
    final totalSec = _exportMinutes * 60;
    final curSec = (_frame ~/ _fps).clamp(0, totalSec);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Toon Studio'),
        actions: [
          IconButton(onPressed: _undoStack.isEmpty ? null : _undo, icon: const Icon(Icons.undo), tooltip: 'Undo'),
          IconButton(onPressed: _saveNamedRigDialog, icon: const Icon(Icons.bookmark_add), tooltip: 'Save Named Rig'),
          IconButton(onPressed: _saveRigJson, icon: const Icon(Icons.save), tooltip: 'Save Rig'),
          IconButton(onPressed: _loadRigJson, icon: const Icon(Icons.folder_open), tooltip: 'Load Rig'),
          IconButton(onPressed: _snapshotPng, icon: const Icon(Icons.photo_library), tooltip: 'PNG'),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${c.name} (${c.gender}) | $_fps FPS | ${_fmtSec(curSec)}/${_fmtSec(totalSec)} | Audio: $_audioName',
                    style: const TextStyle(fontSize: 11),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.person_add),
                  onPressed: () {
                    _pushUndo();
                    setState(() {
                      _chars.add(StudioCharacter('c${_chars.length + 1}', 'Hero ${_chars.length + 1}')..x = 65);
                      _selectedChar = _chars.length - 1;
                    });
                  },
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: RepaintBoundary(
                key: _stageKey,
                child: Container(
                  clipBehavior: Clip.hardEdge,
                  decoration: BoxDecoration(
                    color: _scene.greenBg ? const Color(0xFF00B140) : const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      ImageFiltered(
                        imageFilter: ui.ImageFilter.blur(sigmaX: _scene.bgBlur, sigmaY: _scene.bgBlur),
                        child: Transform.translate(
                          offset: Offset(_scene.bgDx, _scene.bgDy),
                          child: Transform.scale(
                            scale: _scene.bgScale,
                            child: !_scene.greenBg && _scene.bgPath != null
                                ? Image.file(File(_scene.bgPath!), fit: BoxFit.cover, width: double.infinity, height: double.infinity)
                                : const SizedBox.expand(),
                          ),
                        ),
                      ),
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          for (int i = 0; i < _chars.length; i++)
                            ImageFiltered(
                              imageFilter: ui.ImageFilter.blur(sigmaX: _chars[i].charBlur, sigmaY: _chars[i].charBlur),
                              child: _drawChar(_chars[i], i, t, blink, talkOpen),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFF111827),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white12),
            ),
            child: Column(
              children: [
                _trackRow('BG', Colors.teal, 1.0, _scene.title),
                const SizedBox(height: 2),
                _trackRow('Char', Colors.orange, 0.85, c.name),
                const SizedBox(height: 2),
                _trackRow('Audio', Colors.blueAccent, _audioPath != null ? 0.75 : 0.2, _audioName),
              ],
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
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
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

  Widget _trackRow(String label, Color color, double frac, String sub) {
    return Row(
      children: [
        SizedBox(width: 46, child: Text(label, style: const TextStyle(fontSize: 10))),
        Expanded(
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: frac.clamp(0.15, 1.0),
            child: Container(
              height: 18,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: color.withOpacity(0.35),
                
                border: Border.all(color: color),
                borderRadius: BorderRadius.circular(4),
              ),
              alignment: Alignment.centerLeft,
              child: Text(sub, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10)),
            ),
          ),
        ),
      ],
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
                  'vehicle',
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
                  label: Text('PNG: $_selectedPartKey'),
                ),
                FilterChip(
                  label: const Text('Visible'),
                  selected: slot.visible,
                  onSelected: (v) {
                    _pushUndo();
                    setState(() => slot.visible = v);
                  },
                ),
                ActionChip(label: const Text('Save Rig'), onPressed: _saveNamedRigDialog),
              ],
            ),
            _slider('Part X', slot.dx, -160, 160, (v) => slot.dx = v),
            _slider('Part Y', slot.dy, -160, 160, (v) => slot.dy = v),
            _slider('Scale X', slot.scaleX, 0.25, 2.8, (v) => slot.scaleX = v),
            _slider('Scale Y', slot.scaleY, 0.25, 2.8, (v) => slot.scaleY = v),
            _slider('Blur', slot.blur, 0, 20, (v) => slot.blur = v),
          ],
        );

      case StudioTab.characters:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              children: [
                for (final g in ['Male', 'Female', 'Animal', 'Bird'])
                  ChoiceChip(
                    label: Text(g),
                    selected: c.gender == g,
                    onSelected: (_) {
                      _pushUndo();
                      setState(() {
                        c.gender = g;
                        if (g == 'Female') c.beard.visible = false;
                      });
                    },
                  ),
              ],
            ),
            SwitchListTile(
              dense: true,
              title: const Text('Beard (দাঁড়ি)'),
              value: c.beard.visible,
              onChanged: (v) => setState(() => c.beard.visible = v),
            ),
            SwitchListTile(
              dense: true,
              title: const Text('Lip-Sync / Talk'),
              value: c.lipSync,
              onChanged: (v) => setState(() => c.lipSync = v),
            ),
            SwitchListTile(
              dense: true,
              title: const Text('Flip L/R'),
              value: c.flipLR,
              onChanged: (v) => setState(() => c.flipLR = v),
            ),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final e in Emotion.values)
                  ChoiceChip(
                    label: Text(e.name),
                    selected: c.emotion == e,
                    onSelected: (_) {
                      _pushUndo();
                      setState(() => c.emotion = e);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 4,
              children: [
                for (int i = 0; i < 8; i++)
                  ActionChip(
                    label: Text('M${i + 1}${c.mouths[i].path != null ? " ✓" : ""}'),
                    onPressed: () => _attachPart('mouth_$i'),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 4,
              children: [
                for (int i = 0; i < 8; i++)
                  ActionChip(
                    label: Text('B${i + 1}${c.brows[i].path != null ? " ✓" : ""}'),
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
              runSpacing: 4,
              children: [
                ActionChip(label: const Text('R-Prop (চাপা/লাঠি)'), onPressed: () => _attachPart('propR')),
                ActionChip(label: const Text('L-Prop'), onPressed: () => _attachPart('propL')),
                ActionChip(label: const Text('Mouth Note/Bird'), onPressed: () => _attachPart('propMouth')),
                ActionChip(label: const Text('Car/Bike/Cart'), onPressed: () => _attachPart('vehicle')),
                FilterChip(
                  label: const Text('Loop Walk'),
                  selected: c.pathLoop,
                  onSelected: (v) => setState(() => c.pathLoop = v),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (_namedRigs.isNotEmpty) ...[
              const Text('Saved Rigs:', style: TextStyle(fontWeight: FontWeight.bold)),
              Wrap(
                spacing: 6,
                children: _namedRigs.keys
                    .map((k) => ActionChip(
                          label: Text('Load: $k'),
                          onPressed: () {
                            _pushUndo();
                            setState(() => c.applyJson(Map<String, dynamic>.from(_namedRigs[k] as Map)));
                            _toast('Loaded $k');
                          },
                        ))
                    .toList(),
              ),
              const SizedBox(height: 6),
            ],
            Wrap(
              spacing: 5,
              runSpacing: 4,
              children: [
                for (final act in ActionPreset.values)
                  ChoiceChip(
                    label: Text(act.name),
                    selected: c.action == act,
                    onSelected: (_) {
                      _pushUndo();
                      setState(() {
                        c.action = act;
                        if (act == ActionPreset.carDrive ||
                            act == ActionPreset.bikeRide ||
                            act == ActionPreset.cycle ||
                            act == ActionPreset.oxCart ||
                            act == ActionPreset.pushCart) {
                          c.vehicle.visible = true;
                        }
                      });
                    },
                  ),
              ],
            ),
          ],
        );

      case StudioTab.scenes:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              dense: true,
              title: const Text('Green BG (Chroma Key)'),
              value: _scene.greenBg,
              onChanged: (v) => setState(() => _scene.greenBg = v),
            ),
            FilledButton.icon(
              onPressed: () async {
                final p = await _pickFile('image/*');
                if (p != null) {
                  _pushUndo();
                  setState(() => _scene.bgPath = p);
                }
              },
              icon: const Icon(Icons.image),
              label: const Text('Attach BG PNG'),
            ),
            _slider('BG Scale', _scene.bgScale, 0.5, 2.5, (v) => _scene.bgScale = v),
            _slider('BG Blur', _scene.bgBlur, 0, 14, (v) => _scene.bgBlur = v),
            _slider('BG X', _scene.bgDx, -180, 180, (v) => _scene.bgDx = v),
            _slider('BG Y', _scene.bgDy, -120, 120, (v) => _scene.bgDy = v),
            Wrap(
              spacing: 6,
              children: [
                for (int i = 0; i < _scenes.length; i++)
                  ChoiceChip(
                    label: Text(_scenes[i].title),
                    selected: _selectedScene == i,
                    onSelected: (_) => setState(() => _selectedScene = i),
                  ),
                ActionChip(
                  label: const Text('+ Scene'),
                  onPressed: () => setState(() {
                    _scenes.add(SceneItem('Scene ${_scenes.length + 1}'));
                    _selectedScene = _scenes.length - 1;
                  }),
                ),
              ],
            ),
          ],
        );

      case StudioTab.properties:
        return Column(
          children: [
            _slider('Pos X', c.x, -180, 180, (v) => c.x = v),
            _slider('Pos Y', c.y, -140, 140, (v) => c.y = v),
            _slider('Scale X', c.scaleX, 0.3, 2.5, (v) => c.scaleX = v),
            _slider('Scale Y', c.scaleY, 0.3, 2.5, (v) => c.scaleY = v),
            _slider('Rotation', c.rotation, -180, 180, (v) => c.rotation = v),
            _slider('Opacity', c.opacity, 0.1, 1.0, (v) => c.opacity = v),
            _slider('Char Blur', c.charBlur, 0, 14, (v) => c.charBlur = v),
            _slider('Part Blur', slot.blur, 0, 20, (v) => slot.blur = v),
            _slider('Speed', c.speed, 0.3, 3.0, (v) => c.speed = v),
          ],
        );

      case StudioTab.audio:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FilledButton.icon(
              onPressed: () async {
                final path = await _pickFile('audio/*');
                if (path != null) {
                  setState(() {
                    _audioPath = path;
                    _audioName = path.split('/').last;
                  });
                }
              },
              icon: const Icon(Icons.audiotrack),
              label: const Text('Pick Audio (MP3/WAV)'),
            ),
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Frame: $_frame / ${_exportMinutes * 60 * _fps}'),
            _slider('Scrub frame', _frame.toDouble(), 0, 1800, (v) => _frame = v.round()),
          ],
        );

      case StudioTab.exportTab:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              children: [
                for (final m in [1, 5, 10, 20])
                  ChoiceChip(
                    label: Text('${m}m'),
                    selected: _exportMinutes == m,
                    onSelected: (_) => setState(() => _exportMinutes = m),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                FilledButton.icon(
                  onPressed: _rendering ? null : _exportMp4,
                  icon: const Icon(Icons.movie),
                  label: Text(_rendering ? 'Exporting...' : 'MP4'),
                ),
                OutlinedButton.icon(onPressed: _snapshotPng, icon: const Icon(Icons.image), label: const Text('PNG')),
                OutlinedButton.icon(onPressed: _saveNamedRigDialog, icon: const Icon(Icons.bookmark_add), label: const Text('Save Named')),
                OutlinedButton.icon(onPressed: _saveRigJson, icon: const Icon(Icons.save), label: const Text('Save Rig')),
                OutlinedButton.icon(onPressed: _loadRigJson, icon: const Icon(Icons.folder_open), label: const Text('Load Rig')),
              ],
            ),
            if (_lastSaved.isNotEmpty) Text('Saved: $_lastSaved', style: const TextStyle(fontSize: 11)),
          ],
        );
    }
  }

  Widget _slider(String label, double val, double min, double max, void Function(double) onSet) {
    return Row(
      children: [
        SizedBox(width: 78, child: Text('$label: ${val.toStringAsFixed(1)}', style: const TextStyle(fontSize: 11))),
        Expanded(
          child: Slider(
            value: val.clamp(min, max),
            min: min,
                        max: max,
            onChangeStart: (_) => _pushUndo(),
            onChanged: (v) => setState(() => onSet(v)),
          ),
        ),
      ],
    );
  }

  Widget _drawChar(StudioCharacter c, int idx, double t, bool blink, bool talkOpen) {
    final isBirdOrAnimal = c.gender == 'Bird' || c.gender == 'Animal';
    final bob = switch (c.action) {
      ActionPreset.walk || ActionPreset.run || ActionPreset.pushCart => math.sin(t * 2) * 5,
      ActionPreset.birdFlap => math.sin(t * 3.5) * 10,
      _ => 0.0,
    };
    final armSwing = switch (c.action) {
      ActionPreset.walk || ActionPreset.run => math.sin(t * 2) * 0.45,
      ActionPreset.digHoe || ActionPreset.cutGrass => math.sin(t * 2.5) * 0.6,
      _ => 0.0,
    };
    final mouth = c.activeMouth(talkOpen);
    final brow = c.activeBrow();

    return Opacity(
      opacity: c.opacity.clamp(0.05, 1.0),
      child: Transform.translate(
        offset: Offset(c.x, c.y + bob),
        child: Transform.rotate(
          angle: c.rotation * math.pi / 180,
          child: Transform.scale(
            scaleX: (c.flipLR ? -1 : 1) * c.scaleX,
            scaleY: c.scaleY,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (c.vehicle.visible) _slotLayer(c.vehicle, 180, 90, Colors.teal, 'VEHICLE', 0),
                _slotLayer(c.hairBack, 92, 92, Colors.brown.shade900, '', 0),
                _slotLayer(c.legL, 28, 66, Colors.blueGrey.shade700, 'L-LEG', -armSwing * 0.6),
                _slotLayer(c.legR, 28, 66, Colors.blueGrey.shade800, 'R-LEG', armSwing * 0.6),
                Transform.translate(
                  offset: Offset(c.armL.dx, c.armL.dy),
                  child: Transform.rotate(
                    angle: -armSwing,
                    alignment: Alignment.topCenter,
                    child: _slotLayer(c.armL, 30, 68, Colors.indigo.shade700, 'L-ARM', 0),
                  ),
                ),
                _slotLayer(c.body, 84, 90, Colors.deepPurple, 'BODY', 0),
                _slotLayer(c.head, 82, 76, Colors.amber.shade300, 'HEAD', 0),
                if (c.gender != 'Female') _slotLayer(c.beard, 66, 44, Colors.brown.shade800, 'BEARD', 0),
                if (c.eyes.path != null)
                  _slotLayer(c.eyes, 54, 24, Colors.transparent, '', 0)
                else
                  Transform.translate(
                    offset: Offset(c.eyes.dx, c.eyes.dy),
                    child: Text(blink ? '--' : '•  •', style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                if (brow.path != null) _slotLayer(brow, 58, 16, Colors.transparent, '', 0),
                if (mouth.path != null) _slotLayer(mouth, 40, 20, Colors.transparent, '', 0),
                _slotLayer(c.hairFront, 84, 58, Colors.brown.shade700, 'HAIR', 0),
                if (c.propMouth.visible) _slotLayer(c.propMouth, 56, 32, Colors.amber, 'NOTE', 0),
                if (c.propR.visible) _slotLayer(c.propR, 80, 80, Colors.amber, 'PROP-R', 0),
                if (c.propL.visible) _slotLayer(c.propL, 80, 80, Colors.cyan, 'PROP-L', 0),
                Transform.translate(
                  offset: Offset(c.armR.dx, c.armR.dy),
                  child: Transform.rotate(
                    angle: armSwing,
                    alignment: Alignment.topCenter,
                    child: _slotLayer(c.armR, 30, 68, Colors.indigo.shade700, isBirdOrAnimal ? 'WING' : 'R-ARM', 0),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _slotLayer(PartSlot s, double w, double h, Color fallback, String label, double angle) {
    if (!s.visible) return const SizedBox.shrink();
    Widget child = s.path != null
        ? Image.file(File(s.path!), width: w * s.scaleX, height: h * s.scaleY, fit: BoxFit.contain)
        : (label.isEmpty
            ? const SizedBox.shrink()
            : Container(
                width: w * s.scaleX,
                height: h * s.scaleY,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: fallback.withOpacity(0.85),
                  
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.black, width: 1.5),
                ),
                child: Text(label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.white)),
              ));
    if (s.blur > 0) {
      child = ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: s.blur, sigmaY: s.blur), child: child);
    }
    return Opacity(
      opacity: s.opacity.clamp(0.05, 1.0),
      child: Transform.translate(
        offset: Offset(s.dx, s.dy),
        child: Transform.rotate(angle: angle + s.rotation, alignment: Alignment.topCenter, child: child),
      ),
    );
  }
}
