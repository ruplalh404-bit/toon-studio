import 'dart:io';
import 'package:flutter/material.dart';

enum AppCategoryFolder {
  animations('Animations'),
  cutoutPuppet('Cutout_Puppet'),
  cartoon2D('Cartoon_2D'),
  human('Human'),
  savedHumans('Saved_Rendered_Humans'),
  vehicles('Vehicles'),
  birdsFeeders('Birds_Feeders'),
  animals('Animals');

  final String path;
  const AppCategoryFolder(this.path);
}

enum RigPose5 { front, threeQuarterFront, side, threeQuarterBack, back }

enum GenderType { male, female, animal, bird }

enum PathMoveMode {
  none,
  horizontal,
  vertical,
  up,
  down,
  diagonal,
  circle,
  waypoints,
}

enum LayerKind {
  bg,
  characters,
  objects,
  loopers,
  overlays,
  vfx,
  transitions,
}

const List<String> kRigParts18 = [
  'hairBack',
  'head',
  'hairFront',
  'beard',
  'eyes',
  'eyesClosed',
  'mouth',
  'propMouth',
  'body',
  'armL',
  'palmL',
  'armR',
  'palmR',
  'legL',
  'legR',
  'vehicle',
  'propL',
  'propR',
];

const List<String> kEmotions8 = [
  'Neutral',
  'Happy',
  'Sad',
  'Angry',
  'Scared',
  'Surprised',
  'Laugh',
  'Thinking',
];

const List<String> kActionLibrary = [
  'idle',
  'walk',
  'eat',
  'drinkTea',
  'phoneCall',
  'digHoe',
  'cutGrass',
  'drawWell',
  'carryBasket',
  'pushCart',
  'sleep',
  'oxCart',
  'cycle',
  'bikeRide',
  'carDrive',
];

class PartState {
  File? png;
  bool visible;
  double x;
  double y;
  double scaleX;
  double scaleY;
  double rotation;
  double blur;

  PartState({
    this.png,
    this.visible = true,
    this.x = 0,
    this.y = 0,
    this.scaleX = 1,
    this.scaleY = 1,
    this.rotation = 0,
    this.blur = 0,
  });

  PartState copy() => PartState(
        png: png,
        visible: visible,
        x: x,
        y: y,
        scaleX: scaleX,
        scaleY: scaleY,
        rotation: rotation,
        blur: blur,
      );

  Map<String, dynamic> toJson() => {
        'png': png?.path,
        'visible': visible,
        'x': x,
        'y': y,
        'scaleX': scaleX,
        'scaleY': scaleY,
        'rotation': rotation,
        'blur': blur,
      };
}

class LayerItem {
  final String id;
  final String title;
  final LayerKind kind;
  bool visible;
  double x;
  double y;
  double scale;
  double blur;

  LayerItem({
    required this.id,
    required this.title,
    required this.kind,
    this.visible = true,
    this.x = 0,
    this.y = 0,
    this.scale = 1,
    this.blur = 0,
  });

  LayerItem copy() => LayerItem(
        id: id,
        title: title,
        kind: kind,
        visible: visible,
        x: x,
        y: y,
        scale: scale,
        blur: blur,
      );
}

class TimelineClip {
  final String id;
  final String track; // BG, Char, Audio
  String label;
  double startSec;
  double durationSec;
  double volume;

  TimelineClip({
    required this.id,
    required this.track,
    required this.label,
    this.startSec = 0,
    this.durationSec = 5,
    this.volume = 1,
  });

  TimelineClip copy() => TimelineClip(
        id: id,
        track: track,
        label: label,
        startSec: startSec,
        durationSec: durationSec,
        volume: volume,
      );
}

class CharacterSlot {
  String name;
  GenderType gender;
  RigPose5 pose;
  bool flipLR;
  bool beard;
  bool lipSync;
  bool autoBlink;
  double blinkGapSec;
  String emotion;
  String activeAction;
  PathMoveMode pathMode;
  double circleRadius;
  bool loopPath;
  bool showPathGhost;
  final List<Offset> waypoints;
  double posX;
  double posY;
  double scale;
  double rotation;
  double opacity;
  double blur;
  double speed;
  final Map<String, PartState> parts;
  final Map<String, PartState> backupParts;

  CharacterSlot({
    required this.name,
    this.gender = GenderType.male,
    this.pose = RigPose5.front,
    this.flipLR = false,
    this.beard = false,
    this.lipSync = true,
    this.autoBlink = true,
    this.blinkGapSec = 3.2,
    this.emotion = 'Neutral',
    this.activeAction = 'idle',
    this.pathMode = PathMoveMode.none,
    this.circleRadius = 70,
    this.loopPath = true,
    this.showPathGhost = true,
    List<Offset>? waypoints,
    this.posX = 0,
    this.posY = 0,
    this.scale = 1,
    this.rotation = 0,
    this.opacity = 1,
    this.blur = 0,
    this.speed = 1,
  })  : waypoints = waypoints ?? [const Offset(-60, 0), const Offset(60, 0)],
        parts = {for (final p in kRigParts18) p: PartState()},
        backupParts = {for (final p in kRigParts18) p: PartState()};
}

class UndoStack50 {
  final int maxSteps = 50;
  final List> _stack = [];

  int get length => _stack.length;

  void push(Map<String, dynamic> snapshot) {
    _stack.add(snapshot);
    if (_stack.length > maxSteps) _stack.removeAt(0);
  }

  Map<String, dynamic>? pop() {
    if (_stack.isEmpty) return null;
    return _stack.removeLast();
  }
}
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'toon_core.dart';

class ToonStorageIO {
  static Future<Directory> rootDir() async {
    final base = await getApplicationDocumentsDirectory();
    final root = Directory('${base.path}/ToonStudio_Workspace');
    if (!await root.exists()) await root.create(recursive: true);
    for (final f in AppCategoryFolder.values) {
      final d = Directory('${root.path}/${f.path}');
      if (!await d.exists()) await d.create(recursive: true);
    }
    return root;
  }

  static Future<File> saveRigJson({
    required String rigName,
    required CharacterSlot slot,
  }) async {
    final root = await rootDir();
    final dir = Directory('${root.path}/${AppCategoryFolder.animations.path}');
    final safe = rigName.trim().isEmpty
        ? 'rig_backup'
        : rigName.trim().replaceAll(RegExp(r'[^\w\-]+'), '_');
    final file = File('${dir.path}/$safe.json');
    final payload = {
      'name': slot.name,
      'gender': slot.gender.name,
      'pose': slot.pose.name,
      'emotion': slot.emotion,
      'action': slot.activeAction,
      'pathMode': slot.pathMode.name,
      'parts': {for (final e in slot.parts.entries) e.key: e.value.toJson()},
    };
    return file.writeAsString(jsonEncode(payload), flush: true);
  }

  static Future<File?> exportPngSnapshot({
    required GlobalKey boundaryKey,
    required String label,
    double pixelRatio = 3.0,
  }) async {
    final ctx = boundaryKey.currentContext;
    if (ctx == null) return null;
    final ro = ctx.findRenderObject();
    if (ro is! RenderRepaintBoundary) return null;
    final ui.Image img = await ro.toImage(pixelRatio: pixelRatio);
    final bd = await img.toByteData(format: ui.ImageByteFormat.png);
    if (bd == null) return null;
    final root = await rootDir();
    final out = Directory('${root.path}/${AppCategoryFolder.savedHumans.path}');
    if (!await out.exists()) await out.create(recursive: true);
    final file = File(
      '${out.path}/${label}_${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await file.writeAsBytes(bd.buffer.asUint8List(), flush: true);
    return file;
  }
}
import 'package:flutter/material.dart';
import 'toon_core.dart';

class ToonStudioDockPanel extends StatelessWidget {
  final String activeTab;
  final CharacterSlot slot;
  final String selectedPart;
  final List<LayerItem> layers;
  final List<TimelineClip> clips;
  final double camZoom, camX, camY, bgScale, bgBlur, bgX, bgY, frameSec;
  final bool greenBg;
  final String exportDuration;
  final ValueChanged<String> onSelectPart;
  final VoidCallback onAttachPartPng, onTestBlink, onAddWaypoint, onResetPath;
  final VoidCallback onMoveLayerUp, onMoveLayerDown, onUndo, onSaveRig, onSaveNamedRig, onLoadRigJson;
  final VoidCallback onExportPng, onExportMp4, onAddClip, onSplitClip, onDeleteClip;
  final ValueChanged<double> onCamZoom, onCamX, onCamY, onBgScale, onBgBlur, onBgX, onBgY, onScrub;
  final ValueChanged<bool> onGreenBg;
  final ValueChanged<String> onExportDuration;
  final VoidCallback onClose;

  const ToonStudioDockPanel({
    super.key,
    required this.activeTab,
    required this.slot,
    required this.selectedPart,
    required this.layers,
    required this.clips,
    required this.camZoom,
    required this.camX,
    required this.camY,
    required this.bgScale,
    required this.bgBlur,
    required this.bgX,
    required this.bgY,
    required this.frameSec,
    required this.greenBg,
    required this.exportDuration,
    required this.onSelectPart,
    required this.onAttachPartPng,
    required this.onTestBlink,
    required this.onAddWaypoint,
    required this.onResetPath,
    required this.onMoveLayerUp,
    required this.onMoveLayerDown,
    required this.onUndo,
    required this.onSaveRig,
    required this.onSaveNamedRig,
    required this.onLoadRigJson,
    required this.onExportPng,
    required this.onExportMp4,
    required this.onAddClip,
    required this.onSplitClip,
    required this.onDeleteClip,
    required this.onCamZoom,
    required this.onCamX,
    required this.onCamY,
    required this.onBgScale,
    required this.onBgBlur,
    required this.onBgX,
    required this.onBgY,
    required this.onScrub,
    required this.onGreenBg,
    required this.onExportDuration,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 195,
      color: const Color(0xFF1B1924),
      padding: const EdgeInsets.all(8),
      child: Column(
        children: [
          Row(
            children: [
              Text(activeTab.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold)),
              const Spacer(),
              IconButton(icon: const Icon(Icons.close, size: 18), onPressed: onClose),
            ],
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    switch (activeTab) {
      case 'parts':
        final p = slot.parts[selectedPart]!;
        return ListView(
          children: [
            Wrap(
              spacing: 4,
              children: kRigParts18
                  .map((k) => ChoiceChip(
                        label: Text(k, style: const TextStyle(fontSize: 10)),
                        selected: k == selectedPart,
                        onSelected: (_) => onSelectPart(k),
                      ))
                  .toList(),
            ),
            Row(
              children: [
                ActionChip(label: const Text('PNG Attach'), onPressed: onAttachPartPng),
                const SizedBox(width: 6),
                Text('Vis:${p.visible} X:${p.x.toInt()} Y:${p.y.toInt()}'),
              ],
            ),
          ],
        );
      case 'characters':
        return ListView(
          children: [
            Wrap(
              spacing: 6,
              children: [
                for (final g in GenderType.values)
                  ChoiceChip(label: Text(g.name), selected: slot.gender == g, onSelected: (_) {}),
                for (final pose in RigPose5.values)
                  ChoiceChip(label: Text(pose.name), selected: slot.pose == pose, onSelected: (_) {}),
              ],
            ),
            Wrap(
              spacing: 6,
              children: [
                ActionChip(label: const Text('Test Blink'), onPressed: onTestBlink),
                for (final m in ['M1', 'M2', 'M3', 'M4', 'M5', 'M6', 'M7', 'M8'])
                  Chip(label: Text(m)),
                for (final b in ['B1', 'B2', 'B3', 'B4', 'B5', 'B6', 'B7', 'B8'])
                  Chip(label: Text(b)),
              ],
            ),
          ],
        );
      case 'library':
        return ListView(
          children: [
            Wrap(
              spacing: 4,
              children: PathMoveMode.values
                  .map((m) => ChoiceChip(label: Text(m.name), selected: slot.pathMode == m, onSelected: (_) {}))
                  .toList(),
            ),
            Row(
              children: [
                ActionChip(label: const Text('+ Waypoint'), onPressed: onAddWaypoint),
                const SizedBox(width: 6),
                ActionChip(label: const Text('Reset Path'), onPressed: onResetPath),
              ],
            ),
            Wrap(
              spacing: 4,
              children: kActionLibrary
                  .map((a) => ChoiceChip(label: Text(a), selected: slot.activeAction == a, onSelected: (_) {}))
                  .toList(),
            ),
          ],
        );
      case 'layers':
        return Column(
          children: [
            Row(
              children: [
                IconButton(icon: const Icon(Icons.arrow_upward), onPressed: onMoveLayerUp),
                IconButton(icon: const Icon(Icons.arrow_downward), onPressed: onMoveLayerDown),
                const Text('▲/▼ Z-Order (BG, Gate, Rain, Vignette, Fade)'),
              ],
            ),
            Expanded(
              child: ListView(
                children: layers
                    .map((l) => ListTile(dense: true, title: Text('${l.title} (${l.kind.name})')))
                    .toList(),
              ),
            ),
          ],
        );
      case 'scenes':
        return ListView(
          children: [
            SwitchListTile(dense: true, title: const Text('Green BG'), value: greenBg, onChanged: onGreenBg),
            _slider('Cam Zoom', camZoom, 0.5, 2.5, onCamZoom),
            _slider('Cam X', camX, -200, 200, onCamX),
            _slider('Cam Y', camY, -200, 200, onCamY),
            _slider('BG Scale', bgScale, 0.5, 2.5, onBgScale),
            _slider('BG Blur', bgBlur, 0, 12, onBgBlur),
          ],
        );
      case 'audio':
      case 'timeline':
        return Column(
          children: [
            Slider(value: frameSec, min: 0, max: 1200, onChanged: onScrub),
            Row(
              children: [
                ActionChip(label: const Text('Add Clip'), onPressed: onAddClip),
                const SizedBox(width: 4),
                ActionChip(label: const Text('Split'), onPressed: onSplitClip),
                const SizedBox(width: 4),
                ActionChip(label: const Text('Delete'), onPressed: onDeleteClip),
              ],
            ),
            Expanded(
              child: ListView(
                children: clips.map((c) => Text('${c.track}: ${c.label} (${c.durationSec}s)')).toList(),
              ),
            ),
          ],
        );
      default:
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ActionChip(label: const Text('Undo (50)'), onPressed: onUndo),
            ActionChip(label: const Text('Save Named Rig'), onPressed: onSaveNamedRig),
            ActionChip(label: const Text('Save Rig'), onPressed: onSaveRig),
            ActionChip(label: const Text('Load Rig (JSON)'), onPressed: onLoadRigJson),
            ActionChip(label: const Text('PNG Snapshot'), onPressed: onExportPng),
            for (final d in ['1m', '5m', '10m', '20m'])
              ChoiceChip(
                label: Text('MP4 $d'),
                selected: exportDuration == d,
                onSelected: (_) => onExportDuration(d),
              ),
            FilledButton(onPressed: onExportMp4, child: const Text('Export MP4')),
          ],
        );
    }
  }

  Widget _slider(String label, double val, double min, double max, ValueChanged<double> cb) => Row(
        children: [
          SizedBox(width: 76, child: Text(label, style: const TextStyle(fontSize: 11))),
          Expanded(child: Slider(value: val, min: min, max: max, onChanged: cb)),
        ],
      );
}
import 'package:flutter/material.dart';
import 'toon_core.dart';
import 'toon_docks_and_tabs.dart';
import 'toon_storage_io.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyToonStudioApp());
}

class MyToonStudioApp extends StatelessWidget {
  const MyToonStudioApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'My Toon Studio',
        theme: ThemeData.dark(),
        home: const MyToonStudioHome(),
      );
}

class MyToonStudioHome extends StatefulWidget {
  const MyToonStudioHome({super.key});
  @override
  State<MyToonStudioHome> createState() => _MyToonStudioHomeState();
}

class _MyToonStudioHomeState extends State<MyToonStudioHome> {
  final GlobalKey _canvasKey = GlobalKey();
  final UndoStack50 _undo = UndoStack50();
  final List<CharacterSlot> _chars = [CharacterSlot(name: 'Hero 1')];
  int _charIdx = 0;
  String _selectedPart = 'head';
  String? _openDock;
  bool _autoClose = true;
  bool _hideGuides = false;
  bool _greenBg = false;
  double _camZoom = 1, _camX = 0, _camY = 0, _bgScale = 1, _bgBlur = 0, _bgX = 0, _bgY = 0, _frameSec = 0;
  String _exportDur = '1m';

  final List<LayerItem> _layers = [
    LayerItem(id: '1', title: 'BG', kind: LayerKind.bg),
    LayerItem(id: '2', title: 'Characters', kind: LayerKind.characters),
    LayerItem(id: '3', title: 'Gate / Tree', kind: LayerKind.objects),
    LayerItem(id: '4', title: 'Birds', kind: LayerKind.loopers),
    LayerItem(id: '5', title: 'Rain', kind: LayerKind.overlays),
    LayerItem(id: '6', title: 'Vignette', kind: LayerKind.vfx),
    LayerItem(id: '7', title: 'Fade', kind: LayerKind.transitions),
  ];

  final List<TimelineClip> _clips = [
    TimelineClip(id: 'c1', track: 'BG', label: 'Village Scene', durationSec: 60),
    TimelineClip(id: 'c2', track: 'Char', label: 'Walk / Talk', durationSec: 60),
    TimelineClip(id: 'c3', track: 'Audio', label: 'Voice_01.mp3', durationSec: 60),
  ];

  CharacterSlot get _slot => _chars[_charIdx];
  PartState get _part => _slot.parts[_selectedPart]!;

  @override
  void initState() {
    super.initState();
    ToonStorageIO.rootDir();
  }

  void _recordUndo() => _undo.push({'char': _charIdx, 'part': _selectedPart, 'x': _part.x, 'y': _part.y});

  Future<void> _exportPng() async {
    setState(() => _hideGuides = true);
    await Future.delayed(const Duration(milliseconds: 50));
    final f = await ToonStorageIO.exportPngSnapshot(boundaryKey: _canvasKey, label: _slot.name);
    if (!mounted) return;
    setState(() => _hideGuides = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(f == null ? 'Export failed' : 'Saved: ${f.path.split('/').last}')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('My Toon Studio • ${_slot.name}'),
        actions: [
          IconButton(icon: const Icon(Icons.undo), onPressed: () => setState(() => _undo.pop())),
          IconButton(icon: const Icon(Icons.save), onPressed: () => ToonStorageIO.saveRigJson(rigName: _slot.name, slot: _slot)),
          IconButton(icon: const Icon(Icons.image), onPressed: _exportPng),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (int i = 0; i < _chars.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: ChoiceChip(label: Text(_chars[i].name), selected: i == _charIdx, onSelected: (_) => setState(() => _charIdx = i)),
                  ),
                ActionChip(
                  label: const Text('+ Char'),
                  onPressed: () => setState(() {
                    _chars.add(CharacterSlot(name: 'Hero ${_chars.length + 1}'));
                    _charIdx = _chars.length - 1;
                  }),
                ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              color: _greenBg ? const Color(0xFF0A6623) : const Color(0xFF121118),
              child: RepaintBoundary(
                key: _canvasKey,
                child: Transform.translate(
                  offset: Offset(_camX, _camY),
                  child: Transform.scale(
                    scale: _camZoom,
                    child: Center(
                      child: GestureDetector(
                        onPanStart: (_) => _recordUndo(),
                        onPanUpdate: (d) => setState(() {
                          _part.x += d.delta.dx;
                          _part.y += d.delta.dy;
                        }),
                        child: Container(
                          width: 280,
                          height: 280,
                          decoration: _hideGuides ? null : BoxDecoration(border: Border.all(color: Colors.lightBlueAccent)),
                          alignment: Alignment.center,
                          child: Text('${_slot.name} • $_selectedPart (${_slot.pose.name})'),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _btn('Auto Match', () => setState(() { _part.scaleX = 1; _part.scaleY = 1; _part.rotation = 0; })),
                _btn('Scale', () => setState(() { _part.scaleX *= 1.1; _part.scaleY *= 1.1; })),
                _btn('Stretch', () => setState(() => _part.scaleY *= 1.15)),
                _btn('Rotate', () => setState(() => _part.rotation += 0.12)),
                _btn('Reset', () => setState(() => _slot.parts[_selectedPart] = PartState())),
                _btn('Reply', () => setState(() => _slot.parts[_selectedPart] = _slot.backupParts[_selectedPart]!.copy())),
                _btn('Apply', () {
                  _slot.backupParts[_selectedPart] = _part.copy();
                  if (_autoClose) setState(() => _openDock = null);
                }),
              ],
            ),
          ),
          if (_openDock != null)
            ToonStudioDockPanel(
              activeTab: _openDock!,
              slot: _slot,
              selectedPart: _selectedPart,
              layers: _layers,
              clips: _clips,
              camZoom: _camZoom,
              camX: _camX,
              camY: _camY,
              bgScale: _bgScale,
              bgBlur: _bgBlur,
              bgX: _bgX,
              bgY: _bgY,
              frameSec: _frameSec,
              greenBg: _greenBg,
              exportDuration: _exportDur,
              onSelectPart: (p) => setState(() => _selectedPart = p),
              onAttachPartPng: () {},
              onTestBlink: () {},
              onAddWaypoint: () => setState(() => _slot.waypoints.add(const Offset(40, -20))),
              onResetPath: () => setState(() => _slot.pathMode = PathMoveMode.none),
              onMoveLayerUp: () {},
              onMoveLayerDown: () {},
              onUndo: () => setState(() => _undo.pop()),
              onSaveRig: () => ToonStorageIO.saveRigJson(rigName: _slot.name, slot: _slot),
              onSaveNamedRig: () => ToonStorageIO.saveRigJson(rigName: '${_slot.name}_named', slot: _slot),
              onLoadRigJson: () {},
              onExportPng: _exportPng,
              onExportMp4: () {},
              onAddClip: () => setState(() => _clips.add(TimelineClip(id: '${_clips.length + 1}', track: 'Audio', label: 'SFX'))),
              onSplitClip: () {},
              onDeleteClip: () => setState(() { if (_clips.isNotEmpty) _clips.removeLast(); }),
              onCamZoom: (v) => setState(() => _camZoom = v),
              onCamX: (v) => setState(() => _camX = v),
              onCamY: (v) => setState(() => _camY = v),
              onBgScale: (v) => setState(() => _bgScale = v),
              onBgBlur: (v) => setState(() => _bgBlur = v),
              onBgX: (v) => setState(() => _bgX = v),
              onBgY: (v) => setState(() => _bgY = v),
              onScrub: (v) => setState(() => _frameSec = v),
              onGreenBg: (v) => setState(() => _greenBg = v),
              onExportDuration: (d) => setState(() => _exportDur = d),
              onClose: () => setState(() => _openDock = null),
            ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final t in ['parts', 'characters', 'library', 'layers', 'scenes', 'audio', 'timeline', 'exportTab'])
                  TextButton(onPressed: () => setState(() => _openDock = _openDock == t ? null : t), child: Text(t)),
                TextButton(onPressed: () => setState(() => _autoClose = !_autoClose), child: Text(_autoClose ? 'Auto-Close: ON' : 'Auto-Close: OFF')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _btn(String label, VoidCallback cb) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: ActionChip(label: Text(label), onPressed: cb),
      );
}
