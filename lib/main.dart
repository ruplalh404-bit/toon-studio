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

enum StudioTab { parts, characters, library, layers, scenes, properties, audio, timeline, exportTab }

enum StudioViewPose {
  front('Front'),
  threeQuarterFront('3/4 Front'),
  side('Side'),
  threeQuarterBack('3/4 Back'),
  back('Back');

  final String label;
  const StudioViewPose(this.label);
}

enum IndianCharacterModelType {
  cutoutPuppet2D('2D Indian Cutout Puppet'),
  cartoonCharacter2D('2D Indian Cartoon Character');

  final String label;
  const IndianCharacterModelType(this.label);
}

enum StudioLibraryFolder {
  animations('Animations', '01_Animations'),
  characters('Characters', '02_Characters'),
  birdFeeders('Bird Feeders', '03_Bird_Feeders'),
  animals('Animals', '04_Animals'),
  humans('Humans', '05_Humans'),
  vehicles('Vehicles', '06_Vehicles'),
  assembledRigs('Assembled Rigs', '07_Assembled_Rigs'),
  exports('Exports', '08_Exports');

  final String label;
  final String folderName;
  const StudioLibraryFolder(this.label, this.folderName);
}

enum TouchAdjustTool { none, scale, stretch }
enum StudioMaskMode { none, circle, rrect, wipeH, wipeV }

enum PathMoveMode {
  none('Stay / No Path'),
  horizontal('Horizontal L/R'),
  vertical('Vertical Up/Down'),
  up('Move Up'),
  down('Move Down'),
  diagonal('Diagonal'),
  circle('Circle / Arc'),
  waypoints('Waypoints');

  final String label;
  const PathMoveMode(this.label);
}

enum Emotion { neutral, talk, angry, silent, happy, sad, fear, surprised }
enum ActionCategory { all, movement, talk, hands, sleep, vehicle }

enum ActionPreset {
  idle(ActionCategory.movement),
  stand(ActionCategory.movement),
  sit(ActionCategory.movement),
  walk(ActionCategory.movement),
  run(ActionCategory.movement),
  animalwalk(ActionCategory.movement),
  birdFlap(ActionCategory.movement),
  eat(ActionCategory.hands),
  drinkTea(ActionCategory.hands),
  phoneCall(ActionCategory.hands),
  digHoe(ActionCategory.hands),
  cutGrass(ActionCategory.hands),
  drawWell(ActionCategory.hands),
  carryBasket(ActionCategory.hands),
  pushCart(ActionCategory.hands),
  sleep(ActionCategory.sleep),
  oxCart(ActionCategory.vehicle),
  cycle(ActionCategory.vehicle),
  bikeRide(ActionCategory.vehicle),
  carDrive(ActionCategory.vehicle);

  final ActionCategory category;
  const ActionPreset(this.category);
}

enum StageLayerType {
  bg('BG'),
  character('Characters'),
  object('Objects'),
  looper('Loopers'),
  overlay('Overlays'),
  vfx('VFX'),
  transition('Transitions');

  final String label;
  const StageLayerType(this.label);
}

class CameraKeyframe {
  final int frame;
  final double zoom, panX, panY, shake;
  const CameraKeyframe({required this.frame, required this.zoom, required this.panX, required this.panY, this.shake = 0});
}

class CustomKeyPose {
  final int frame;
  final Map<String, dynamic> poseData;
  const CustomKeyPose({required this.frame, required this.poseData});
}

class StageLayerItem {
  final String id;
  String title;
  StageLayerType type;
  String preset;
  String? path;
  double dx, dy, scale, opacity, blur;
  bool visible, locked;

  StageLayerItem({
    required this.id, required this.title, required this.type, this.preset = 'none', this.path,
    this.dx = 0, this.dy = 0, this.scale = 1.0, this.opacity = 1.0, this.blur = 0.0,
    this.visible = true, this.locked = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id, 'title': title, 'type': type.name, 'preset': preset, 'path': path,
        'dx': dx, 'dy': dy, 'scale': scale, 'opacity': opacity, 'blur': blur,
        'visible': visible, 'locked': locked,
      };

  factory StageLayerItem.fromJson(Map<String, dynamic> m) => StageLayerItem(
        id: (m['id'] as String?) ?? 'lyr_${DateTime.now().microsecondsSinceEpoch}',
        title: (m['title'] as String?) ?? 'Layer',
        type: StageLayerType.values.firstWhere((e) => e.name == m['type'], orElse: () => StageLayerType.object),
        preset: (m['preset'] as String?) ?? 'none',
        path: m['path'] as String?,
        dx: (m['dx'] as num?)?.toDouble() ?? 0,
        dy: (m['dy'] as num?)?.toDouble() ?? 0,
        scale: (m['scale'] as num?)?.toDouble() ?? 1.0,
        opacity: (m['opacity'] as num?)?.toDouble() ?? 1.0,
        blur: (m['blur'] as num?)?.toDouble() ?? 0.0,
        visible: (m['visible'] as bool?) ?? true,
        locked: (m['locked'] as bool?) ?? false,
      );
}

class TimelineClip {
  final String id;
  String title;
  double startSec, durationSec;
  String? path;
  bool greenBg;
  String? charId;
  StudioViewPose? poseOverride;
  ActionPreset? actionOverride;

  TimelineClip({
    required this.id, required this.title, required this.startSec, required this.durationSec,
    this.path, this.greenBg = false, this.charId, this.poseOverride, this.actionOverride,
  });

  double get endSec => startSec + durationSec;

  Map<String, dynamic> toJson() => {
        'id': id, 'title': title, 'startSec': startSec, 'durationSec': durationSec,
        'path': path, 'greenBg': greenBg, 'charId': charId,
        'poseOverride': poseOverride?.name, 'actionOverride': actionOverride?.name,
      };

  factory TimelineClip.fromJson(Map<String, dynamic> m) => TimelineClip(
        id: (m['id'] as String?) ?? 'clip_${DateTime.now().microsecondsSinceEpoch}',
        title: (m['title'] as String?) ?? 'Clip',
        startSec: (m['startSec'] as num?)?.toDouble() ?? 0,
        durationSec: (m['durationSec'] as num?)?.toDouble() ?? 10,
        path: m['path'] as String?,
        greenBg: (m['greenBg'] as bool?) ?? false,
        charId: m['charId'] as String?,
        poseOverride: (m['poseOverride'] as String?) == null ? null : StudioViewPose.values.firstWhere((v) => v.name == m['poseOverride'], orElse: () => StudioViewPose.front),
        actionOverride: (m['actionOverride'] as String?) == null ? null : ActionPreset.values.firstWhere((v) => v.name == m['actionOverride'], orElse: () => ActionPreset.idle),
      );
}

class PartSlot {
  String? path;
  double dx, dy, scaleX, scaleY, rotation, opacity, blur;
  bool visible;

  PartSlot({this.path, this.dx = 0, this.dy = 0, this.scaleX = 1, this.scaleY = 1, this.rotation = 0, this.opacity = 1, this.blur = 0, this.visible = true});

  PartSlot clone() => PartSlot(path: path, dx: dx, dy: dy, scaleX: scaleX, scaleY: scaleY, rotation: rotation, opacity: opacity, blur: blur, visible: visible);

  Map<String, dynamic> toJson() => {'path': path, 'dx': dx, 'dy': dy, 'scaleX': scaleX, 'scaleY': scaleY, 'rotation': rotation, 'opacity': opacity, 'blur': blur, 'visible': visible};

  void applyJson(Map<String, dynamic>? m) {
    if (m == null) return;
    path = m['path'] as String?;
    dx = (m['dx'] as num?)?.toDouble() ?? dx; dy = (m['dy'] as num?)?.toDouble() ?? dy;
    scaleX = (m['scaleX'] as num?)?.toDouble() ?? scaleX; scaleY = (m['scaleY'] as num?)?.toDouble() ?? scaleY;
    rotation = (m['rotation'] as num?)?.toDouble() ?? rotation; opacity = (m['opacity'] as num?)?.toDouble() ?? opacity;
    blur = (m['blur'] as num?)?.toDouble() ?? blur; visible = (m['visible'] as bool?) ?? visible;
  }
}
class StudioCharacter {
  final String id;
  String name;
  String gender = 'Male';
  IndianCharacterModelType modelType = IndianCharacterModelType.cutoutPuppet2D;
  StudioViewPose viewPose = StudioViewPose.front;
  PathMoveMode pathMode = PathMoveMode.none;
  bool autoPoseDirection = false, pathGhostEnabled = false, flipLR = false, lipSync = true, autoBlink = true, forceBlink = false, pathLoop = true;
  bool visible = true, locked = false;
  int blinkIntervalFrames = 90;
  double pathRadius = 55;
  final List<Offset> pathPoints = [const Offset(-110, 20), const Offset(0, -25), const Offset(110, 20)];
  Emotion emotion = Emotion.neutral;
  ActionPreset action = ActionPreset.idle;
  double x = 0, y = 0, scaleX = 1, scaleY = 1, rotation = 0, opacity = 1, speed = 1, charBlur = 0;

  final PartSlot hairBack = PartSlot(dy: -74, scaleX: 1.15, scaleY: 1.15);
  final PartSlot head = PartSlot(dy: -68);
  final PartSlot hairFront = PartSlot(dy: -84);
  final PartSlot beard = PartSlot(dy: -46, visible: false);
  final PartSlot eyes = PartSlot(dy: -78);
  final PartSlot eyesClosed = PartSlot(dy: -78);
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
  final Map<String, String?> poseHeadPaths = {};
  final Map<String, String?> poseBodyPaths = {};
  final Map<String, String?> poseHairBackPaths = {};

  StudioCharacter(this.id, this.name, {this.modelType = IndianCharacterModelType.cutoutPuppet2D});

  bool get isBackFacing => viewPose == StudioViewPose.back || viewPose == StudioViewPose.threeQuarterBack;

  PathMoveMode get effectivePathMode {
    if (!autoPoseDirection) return pathMode;
    return switch (viewPose) {
      StudioViewPose.front || StudioViewPose.side => PathMoveMode.horizontal,
      StudioViewPose.threeQuarterFront || StudioViewPose.threeQuarterBack => PathMoveMode.diagonal,
      StudioViewPose.back => PathMoveMode.vertical,
    };
  }

  PartSlot activeMouth(bool talkOpen) {
    if (emotion == Emotion.silent) return mouths[3];
    if (emotion == Emotion.talk && lipSync) return mouths[talkOpen ? 1 : 0];
    return mouths[emotion.index.clamp(0, 7)];
  }

  PartSlot activeBrow() => brows[emotion.index.clamp(0, 7)];

  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'gender': gender, 'modelType': modelType.name, 'viewPose': viewPose.name,
        'pathMode': pathMode.name, 'autoPoseDirection': autoPoseDirection, 'pathGhostEnabled': pathGhostEnabled,
        'flipLR': flipLR, 'lipSync': lipSync, 'autoBlink': autoBlink, 'forceBlink': forceBlink,
        'blinkIntervalFrames': blinkIntervalFrames, 'pathLoop': pathLoop, 'visible': visible, 'locked': locked,
        'pathRadius': pathRadius, 'pathPoints': pathPoints.map((p) => {'dx': p.dx, 'dy': p.dy}).toList(),
        'emotion': emotion.name, 'action': action.name, 'x': x, 'y': y, 'scaleX': scaleX, 'scaleY': scaleY,
        'rotation': rotation, 'opacity': opacity, 'speed': speed, 'charBlur': charBlur,
        'hairBack': hairBack.toJson(), 'head': head.toJson(), 'hairFront': hairFront.toJson(), 'beard': beard.toJson(),
        'eyes': eyes.toJson(), 'eyesClosed': eyesClosed.toJson(), 'body': body.toJson(),
        'armL': armL.toJson(), 'armR': armR.toJson(), 'legL': legL.toJson(), 'legR': legR.toJson(),
        'vehicle': vehicle.toJson(), 'propR': propR.toJson(), 'propL': propL.toJson(), 'propMouth': propMouth.toJson(),
        'mouths': mouths.map((e) => e.toJson()).toList(), 'brows': brows.map((e) => e.toJson()).toList(),
        'poseHeadPaths': poseHeadPaths, 'poseBodyPaths': poseBodyPaths, 'poseHairBackPaths': poseHairBackPaths,
      };

  void applyJson(Map<String, dynamic> m) {
    name = (m['name'] as String?) ?? name;
    gender = (m['gender'] as String?) ?? gender;
    final modelName = m['modelType'] as String?;
    if (modelName != null) modelType = IndianCharacterModelType.values.firstWhere((e) => e.name == modelName, orElse: () => IndianCharacterModelType.cutoutPuppet2D);
    final poseName = (m['viewPose'] as String?) ?? (m['viewMode'] as String?);
    if (poseName != null) viewPose = StudioViewPose.values.firstWhere((v) => v.name == poseName || v.label.toLowerCase() == poseName.toLowerCase(), orElse: () => StudioViewPose.front);
    final modeName = m['pathMode'] as String?;
    if (modeName != null) pathMode = PathMoveMode.values.firstWhere((e) => e.name == modeName, orElse: () => PathMoveMode.none);
    autoPoseDirection = (m['autoPoseDirection'] as bool?) ?? autoPoseDirection;
    pathGhostEnabled = (m['pathGhostEnabled'] as bool?) ?? pathGhostEnabled;
    flipLR = (m['flipLR'] as bool?) ?? flipLR;
    lipSync = (m['lipSync'] as bool?) ?? lipSync;
    autoBlink = (m['autoBlink'] as bool?) ?? autoBlink;
    forceBlink = (m['forceBlink'] as bool?) ?? forceBlink;
    blinkIntervalFrames = (m['blinkIntervalFrames'] as num?)?.toInt() ?? blinkIntervalFrames;
    pathLoop = (m['pathLoop'] as bool?) ?? pathLoop;
    visible = (m['visible'] as bool?) ?? visible;
    locked = (m['locked'] as bool?) ?? locked;
    pathRadius = (m['pathRadius'] as num?)?.toDouble() ?? pathRadius;
    final pts = m['pathPoints'] as List?;
    if (pts != null && pts.isNotEmpty) {
      pathPoints..clear()..addAll(pts.whereType().map((item) => Offset((item['dx'] as num?)?.toDouble() ?? 0, (item['dy'] as num?)?.toDouble() ?? 0)));
    }
    final emoName = m['emotion'] as String?;
    if (emoName != null) emotion = Emotion.values.firstWhere((e) => e.name == emoName, orElse: () => Emotion.neutral);
    final actName = m['action'] as String?;
    if (actName != null) action = ActionPreset.values.firstWhere((e) => e.name == actName, orElse: () => ActionPreset.idle);
    x = (m['x'] as num?)?.toDouble() ?? x; y = (m['y'] as num?)?.toDouble() ?? y;
    scaleX = (m['scaleX'] as num?)?.toDouble() ?? scaleX; scaleY = (m['scaleY'] as num?)?.toDouble() ?? scaleY;
    rotation = (m['rotation'] as num?)?.toDouble() ?? rotation; opacity = (m['opacity'] as num?)?.toDouble() ?? opacity;
    speed = (m['speed'] as num?)?.toDouble() ?? speed; charBlur = (m['charBlur'] as num?)?.toDouble() ?? charBlur;
    hairBack.applyJson(m['hairBack']); head.applyJson(m['head']); hairFront.applyJson(m['hairFront']); beard.applyJson(m['beard']);
    eyes.applyJson(m['eyes']); eyesClosed.applyJson(m['eyesClosed']); body.applyJson(m['body']);
    armL.applyJson(m['armL']); armR.applyJson(m['armR']); legL.applyJson(m['legL']); legR.applyJson(m['legR']);
    vehicle.applyJson(m['vehicle']); propR.applyJson(m['propR']); propL.applyJson(m['propL']); propMouth.applyJson(m['propMouth']);
    final mList = m['mouths'] as List?;
    if (mList != null) for (int i = 0; i < 8 && i < mList.length; i++) mouths[i].applyJson(mList[i]);
    final bList = m['brows'] as List?;
    if (bList != null) for (int i = 0; i < 8 && i < bList.length; i++) brows[i].applyJson(bList[i]);
    for (final entry in [('poseHeadPaths', poseHeadPaths), ('poseBodyPaths', poseBodyPaths), ('poseHairBackPaths', poseHairBackPaths)]) {
      final raw = m[entry.$1];
      if (raw is Map) { entry.$2.clear(); raw.forEach((k, v) => entry.$2[k.toString()] = v as String?); }
    }
  }
}

class SceneItem {
  String title; String? bgPath; bool greenBg; double bgScale, bgDx, bgDy, bgBlur;
  SceneItem(this.title, {this.bgPath, this.greenBg = false, this.bgScale = 1.0, this.bgDx = 0, this.bgDy = 0, this.bgBlur = 0});
}

class MyToonStudioApp extends StatelessWidget {
  const MyToonStudioApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'My Toon Studio',
        theme: ThemeData(colorSchemeSeed: Colors.deepPurple, useMaterial3: true, brightness: Brightness.dark),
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

  StudioTab _tab = StudioTab.layers;
  ActionCategory _actionCat = ActionCategory.all;
  StudioLibraryFolder _activeFolder = StudioLibraryFolder.humans;
  TouchAdjustTool _touchTool = TouchAdjustTool.none;
  PartSlot? _draftSlot;
  String? _draftKey;

  bool _stageEmptyMode = false, _showBonesOverlay = true, _boneConnectMode = false, _showPathOverlay = true, _maskEnabled = false;
  String? _boneLinkSource;

  StudioMaskMode _maskMode = StudioMaskMode.none;
  double _maskSize = 0.92;
  bool _animateMask = false;

  bool _camAnimEnabled = true;
  double _camShake = 0.0;
  final List<CameraKeyframe> _camKeys = [const CameraKeyframe(frame: 0, zoom: 1.0, panX: 0, panY: 0, shake: 0)];
  final List<CustomKeyPose> _keyPoses = [];

  Map<String, dynamic> _customAnimations = {};
  List<FileSystemEntity> _folderFiles = [];
  bool _loadingFolder = false;

  final List<StudioCharacter> _chars = [StudioCharacter('c1', 'Puppet 1', modelType: IndianCharacterModelType.cutoutPuppet2D)];
  int _selectedChar = 0;
  String _selectedPartKey = 'head';

  final List<SceneItem> _scenes = [SceneItem('Scene 1')];
  int _selectedScene = 0;

  final List<StageLayerItem> _layers = [
    StageLayerItem(id: 'l_bg', title: 'Background', type: StageLayerType.bg),
    StageLayerItem(id: 'l_loop', title: 'Birds Loop', type: StageLayerType.looper, preset: 'birds'),
    StageLayerItem(id: 'l_ov', title: 'Rain Overlay', type: StageLayerType.overlay, preset: 'rain', opacity: 0.45),
    StageLayerItem(id: 'l_vfx', title: 'Glow VFX', type: StageLayerType.vfx, preset: 'glow', opacity: 0.12),
    StageLayerItem(id: 'l_tr', title: 'Fade Transition', type: StageLayerType.transition, preset: 'fade', opacity: 0.0),
  ];
  int _selectedLayerIdx = 0;

  final List<TimelineClip> _bgClips = [TimelineClip(id: 'bg1', title: 'Scene 1 BG', startSec: 0, durationSec: 20)];
  final List<TimelineClip> _charClips = [];
  final List<TimelineClip> _audioClips = [TimelineClip(id: 'au1', title: 'None', startSec: 0, durationSec: 20)];

  String _activeTrack = 'char';
  String? _selectedClipId, _playingAudioPath;
  double _camZoom = 1.0, _volume = 0.85;
  Offset _camPan = Offset.zero;
  final int _fps = 30;
  int _frame = 0, _exportMinutes = 1;
  String? _audioPath;
  String _audioName = 'None', _lastSaved = '';
  bool _playing = false, _rendering = false;
  Timer? _timer;
  final List<String> _undoStack = [];
  Map<String, dynamic> _namedRigs = {};

  StudioCharacter get _c => _chars.isEmpty ? StudioCharacter('empty', 'Empty') : _chars[_selectedChar.clamp(0, _chars.length - 1)];
  SceneItem get _scene => _scenes[_selectedScene.clamp(0, _scenes.length - 1)];
  StageLayerItem get _activeLayer => _layers[_selectedLayerIdx.clamp(0, _layers.length - 1)];
  double get _curSec => _frame / _fps;

  void _toast(String msg) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _addSingleCharacter({String? name, IndianCharacterModelType modelType = IndianCharacterModelType.cutoutPuppet2D}) {
    _pushUndo();
    final id = 'c_${DateTime.now().microsecondsSinceEpoch}';
    final ch = StudioCharacter(id, name ?? 'Puppet ${_chars.length + 1}', modelType: modelType);
    setState(() {
      _stageEmptyMode = false;
      _chars.add(ch);
      _selectedChar = _chars.length - 1;
      final clipId = 'ch_$id';
      _charClips.add(TimelineClip(id: clipId, title: ch.name, startSec: 0, durationSec: 15, charId: ch.id, poseOverride: ch.viewPose, actionOverride: ch.action));
      _selectedClipId = clipId;
    });
  }

  void _deleteCharacterById(String id) {
    final idx = _chars.indexWhere((c) => c.id == id);
    if (idx == -1) return;
    _pushUndo();
    setState(() {
      _chars.removeAt(idx);
      _charClips.removeWhere((clip) => clip.charId == id);
      _selectedChar = _chars.isEmpty ? 0 : idx.clamp(0, _chars.length - 1);
      if (_chars.isEmpty) _selectedClipId = null;
    });
  }

  void _deleteSelectedCharacter() {
    if (_chars.isEmpty) return;
    _deleteCharacterById(_chars[_selectedChar.clamp(0, _chars.length - 1)].id);
  }
    void _pushUndo() {
    _undoStack.add(jsonEncode({
      'frame': _frame, 'selectedChar': _selectedChar, 'selectedScene': _selectedScene,
      'chars': _chars.map((e) => e.toJson()).toList(),
      'bgPath': _scene.bgPath, 'greenBg': _scene.greenBg,
    }));
    if (_undoStack.length > 50) _undoStack.removeAt(0);
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    final snap = jsonDecode(_undoStack.removeLast()) as Map<String, dynamic>;
    setState(() {
      _frame = (snap['frame'] as num?)?.toInt() ?? _frame;
      final list = snap['chars'] as List?;
      if (list != null) {
        _chars..clear()..addAll(List.generate(list.length, (i) => StudioCharacter((list[i]['id'] as String?) ?? 'c$i', (list[i]['name'] as String?) ?? 'Hero $i')..applyJson(list[i] as Map<String, dynamic>)));
        _selectedChar = ((snap['selectedChar'] as num?)?.toInt() ?? 0).clamp(0, math.max(0, _chars.length - 1));
      }
    });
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
    if (key.startsWith('mouth_')) return c.mouths[(int.tryParse(key.split('_').last) ?? 0).clamp(0, 7)];
    if (key.startsWith('brow_')) return c.brows[(int.tryParse(key.split('_').last) ?? 0).clamp(0, 7)];
    return switch (key) {
      'hairBack' => c.hairBack, 'hairFront' => c.hairFront, 'beard' => c.beard, 'eyes' => c.eyes,
      'eyesClosed' => c.eyesClosed, 'body' => c.body, 'armL' => c.armL, 'armR' => c.armR,
      'legL' => c.legL, 'legR' => c.legR, 'vehicle' => c.vehicle, 'propR' => c.propR,
      'propL' => c.propL, 'propMouth' => c.propMouth, _ => c.head,
    };
  }

  void _stepPathAnimation(StudioCharacter c, int frame) {
    if (!c.visible || c.locked || !c.pathLoop) return;
    final step = switch (c.action) {
      ActionPreset.run => 2.8, ActionPreset.walk || ActionPreset.pushCart || ActionPreset.animalwalk => 1.55,
      ActionPreset.cycle => 2.2, ActionPreset.bikeRide => 2.9, ActionPreset.carDrive => 3.6,
      ActionPreset.oxCart => 1.1, ActionPreset.birdFlap => 1.8, _ => 0.0,
    } * c.speed;
    if (step <= 0) return;
    final dir = c.flipLR ? -1.0 : 1.0;
    switch (c.effectivePathMode) {
      case PathMoveMode.horizontal:
        c.x += step * dir;
        if (c.x > 165) c.x = -165;
        if (c.x < -165) c.x = 165;
      case PathMoveMode.vertical:
        c.y -= step * dir;
        if (c.y < -115) c.y = 115;
        if (c.y > 115) c.y = -115;
      case PathMoveMode.circle:
        final a = frame * 0.045 * c.speed * dir;
        c.x = math.cos(a) * c.pathRadius;
        c.y = math.sin(a) * (c.pathRadius * 0.65);
      default:
        break;
    }
  }

  void _startTimerLoop() {
    _timer?.cancel();
    _timer = Timer.periodic(Duration(milliseconds: (1000 / _fps).round().clamp(16, 100)), (_) {
      setState(() {
        _frame++;
        for (final c in _chars) _stepPathAnimation(c, _frame);
      });
    });
  }

  Future<void> _togglePlay() async {
    if (_playing) {
      _timer?.cancel();
      try { await _channel.invokeMethod('pauseAudio'); } catch (_) {}
      setState(() => _playing = false);
      return;
    }
    setState(() => _playing = true);
    _startTimerLoop();
  }

  Future<void> _stopPlayback() async {
    _timer?.cancel();
    try { await _channel.invokeMethod('pauseAudio'); } catch (_) {}
    setState(() { _playing = false; _frame = 0; });
  }

  Future<void> _snapshotPng() async {
    try {
      final b = _stageKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (b == null) return;
      final img = await b.toImage(pixelRatio: 2.0);
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return;
      final name = 'my_toon_${DateTime.now().millisecondsSinceEpoch}.png';
      final f = File('${(await getTemporaryDirectory()).path}/$name')..writeAsBytesSync(bytes.buffer.asUint8List());
      final saved = await _channel.invokeMethod<String>('savePngToGallery', {'path': f.path, 'name': name});
      setState(() => _lastSaved = saved ?? 'Pictures/MyToonStudio/$name');
      _toast('PNG saved');
    } catch (e) { _toast('PNG error: $e'); }
  }

  Future<void> _exportMp4() async {
    if (_rendering) return;
    final total = (_exportMinutes * 60 * _fps).clamp(30, 600);
    setState(() { _rendering = true; _playing = true; });
    try {
      final b = _stageKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (b == null) return;
      final dir = await getTemporaryDirectory();
      final frames = <String>[];
      for (int i = 0; i < total; i++) {
        setState(() { _frame++; for (final c in _chars) _stepPathAnimation(c, _frame); });
        await WidgetsBinding.instance.endOfFrame;
        final img = await b.toImage(pixelRatio: 1.2);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        if (bytes != null) {
          final f = File('${dir.path}/frame_${i.toString().padLeft(4, '0')}.png')..writeAsBytesSync(bytes.buffer.asUint8List());
          frames.add(f.path);
        }
      }
      final saved = await _channel.invokeMethod<String>('exportMp4', {'frames': frames, 'fps': _fps, 'width': 1280, 'height': 720});
      setState(() => _lastSaved = saved ?? 'Movies/MyToonStudio');
      _toast('MP4 exported');
    } catch (e) { _toast('MP4 error: $e'); }
    finally { setState(() { _rendering = false; _playing = false; }); }
  }

  @override
  void dispose() {
    _timer?.cancel();
    try { _channel.invokeMethod('releaseAudio'); } catch (_) {}
    super.dispose();
  }
    @override
  Widget build(BuildContext context) {
    final c = _c;
    final t = _playing ? _frame * 0.18 * c.speed : 0.0;
    final talkOpen = _playing && (_frame % 10 < 5);
    final blink = c.forceBlink || (c.autoBlink && (_frame % c.blinkIntervalFrames.clamp(20, 300) < 4));

    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          CustomPaint(size: const Size(28, 28), painter: _ToonStudioLogoPainter()),
          const SizedBox(width: 8),
          const Flexible(child: Text('My Toon Studio', overflow: TextOverflow.ellipsis)),
        ]),
        actions: [
          IconButton(onPressed: _undoStack.isEmpty ? null : _undo, icon: const Icon(Icons.undo)),
          IconButton(onPressed: _snapshotPng, icon: const Icon(Icons.photo_library)),
        ],
      ),
      body: Column(children: [
        SizedBox(
          height: 36,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
            ActionChip(label: const Text('+ Puppet'), onPressed: () => _addSingleCharacter(modelType: IndianCharacterModelType.cutoutPuppet2D)),
            const SizedBox(width: 6),
            ActionChip(label: const Text('+ Cartoon'), onPressed: () => _addSingleCharacter(modelType: IndianCharacterModelType.cartoonCharacter2D)),
            const SizedBox(width: 6),
            ActionChip(label: const Text('Delete Selected'), onPressed: _chars.isEmpty ? null : _deleteSelectedCharacter),
            const SizedBox(width: 6),
            ActionChip(label: const Text('Clear Stage'), onPressed: () {
              _pushUndo();
              setState(() {
                _stageEmptyMode = true;
                _charClips.clear();
                _layers.removeWhere((l) => l.type == StageLayerType.object || l.type == StageLayerType.character);
                _selectedLayerIdx = 0;
              });
            }),
          ]),
        ),
        SizedBox(
          height: 36,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
            for (final tab in StudioTab.values)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(label: Text(tab.name), selected: _tab == tab, onSelected: (_) => setState(() => _tab = tab)),
              ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: RepaintBoundary(
              key: _stageKey,
              child: ClipPath(
                clipper: _StudioPathMaskClipper(mode: _maskMode, progress: _maskSize.clamp(0.1, 1.0)),
                child: Container(
                  color: _scene.greenBg ? const Color(0xFF00B140) : const Color(0xFF1E293B),
                  child: Transform.translate(
                    offset: _camPan,
                    child: Transform.scale(
                      scale: _camZoom,
                      child: Stack(alignment: Alignment.center, children: [
                        if (_scene.bgPath != null && !_scene.greenBg)
                          ImageFiltered(
                            imageFilter: ui.ImageFilter.blur(sigmaX: _scene.bgBlur, sigmaY: _scene.bgBlur),
                            child: Transform.translate(
                              offset: Offset(_scene.bgDx, _scene.bgDy),
                              child: Transform.scale(
                                scale: _scene.bgScale,
                                child: Image.file(File(_scene.bgPath!), fit: BoxFit.cover, width: double.infinity, height: double.infinity),
                              ),
                            ),
                          ),
                        for (int i = 0; i < _layers.length; i++)
                          if (_layers[i].visible && _layers[i].type == StageLayerType.overlay)
                            IgnorePointer(
                              child: Opacity(
                                opacity: _layers[i].opacity.clamp(0.0, 0.85),
                                child: CustomPaint(size: Size.infinite, painter: _OverlayEffectPainter(frame: _frame, preset: _layers[i].preset)),
                              ),
                            ),
                        for (int i = 0; i < _chars.length; i++)
                          if (_chars[i].visible)
                            GestureDetector(
                              onTap: () => setState(() => _selectedChar = i),
                              onPanUpdate: (d) {
                                if (_chars[i].locked) return;
                                _pushUndo();
                                setState(() {
                                  _selectedChar = i;
                                  _chars[i].x = (_chars[i].x + d.delta.dx).clamp(-220, 220);
                                  _chars[i].y = (_chars[i].y + d.delta.dy).clamp(-140, 140);
                                });
                              },
                              child: _drawPuppet(_chars[i], t, blink, talkOpen),
                            ),
                        if (_showBonesOverlay && _chars.isNotEmpty)
                          IgnorePointer(
                            child: CustomPaint(
                              size: Size.infinite,
                              painter: _RigBonesPainter(c: c, selectedKey: _selectedPartKey, linkSource: _boneLinkSource),
                            ),
                          ),
                        if (_showPathOverlay && c.effectivePathMode == PathMoveMode.waypoints && c.pathPoints.length >= 2)
                          IgnorePointer(child: CustomPaint(size: Size.infinite, painter: _PathOverlayPainter(c.pathPoints))),
                        if (!_rendering)
                          Positioned(
                            right: 8,
                            top: 6,
                            child: Row(children: [
                              FilterChip(label: const Text('Path'), selected: _showPathOverlay, onSelected: (v) => setState(() => _showPathOverlay = v)),
                              const SizedBox(width: 6),
                              FilterChip(
                                label: const Text('Mask'),
                                selected: _maskEnabled,
                                onSelected: (v) => setState(() {
                                  _maskEnabled = v;
                                  _maskMode = v ? StudioMaskMode.circle : StudioMaskMode.none;
                                }),
                              ),
                            ]),
                          ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(10),
            child: _buildFullTabPanel(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: Row(children: [
            IconButton(onPressed: _rendering ? null : () => setState(() => _frame = (_frame - _fps).clamp(0, _exportMinutes * 60 * _fps)), icon: const Icon(Icons.skip_previous)),
            Expanded(
              child: FilledButton.icon(
                onPressed: _rendering ? null : _togglePlay,
                icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                label: Text(_rendering ? 'Exporting MP4...' : (_playing ? 'Pause' : 'Play')),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(onPressed: _rendering ? null : _stopPlayback, icon: const Icon(Icons.stop, size: 18), label: const Text('Stop')),
            IconButton(onPressed: _rendering ? null : () => setState(() => _frame = (_frame + _fps).clamp(0, _exportMinutes * 60 * _fps)), icon: const Icon(Icons.skip_next)),
          ]),
        ),
      ]),
    );
  }
    Widget _buildTracksLayerPanel() {
    return Column(children: [
      Row(children: [
        IconButton(onPressed: () => _moveLayer(-1), icon: const Icon(Icons.arrow_upward, size: 18)),
        IconButton(onPressed: () => _moveLayer(1), icon: const Icon(Icons.arrow_downward, size: 18)),
        const SizedBox(width: 6),
        Expanded(child: Text('Selected: ${_activeLayer.title} (${_activeLayer.type.label})', style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis)),
      ]),
      Expanded(
        child: ReorderableListView.builder(
          itemCount: _chars.length,
          onReorder: (oldIndex, newIndex) {
            _pushUndo();
            setState(() {
              if (newIndex > oldIndex) newIndex -= 1;
              final item = _chars.removeAt(oldIndex);
              _chars.insert(newIndex, item);
              _selectedChar = newIndex;
            });
          },
          itemBuilder: (context, i) {
            final ch = _chars[i];
            final selected = i == _selectedChar;
            return Card(
              key: ValueKey(ch.id),
              color: selected ? Colors.deepPurple.withOpacity(0.28) : null,
              child: ListTile(
                dense: true,
                leading: CircleAvatar(radius: 13, child: Text('V${i + 1}')),
                title: Text(ch.name, overflow: TextOverflow.ellipsis),
                subtitle: Text('${ch.action.name} • ${ch.emotion.name}'),
                onTap: () => setState(() => _selectedChar = i),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                    tooltip: ch.locked ? 'Unlock' : 'Lock',
                    icon: Icon(ch.locked ? Icons.lock : Icons.lock_open, size: 18),
                    onPressed: () => setState(() => ch.locked = !ch.locked),
                  ),
                  IconButton(
                    tooltip: ch.visible ? 'Hide' : 'Show',
                    icon: Icon(ch.visible ? Icons.visibility : Icons.visibility_off, size: 18),
                    onPressed: () => setState(() => ch.visible = !ch.visible),
                  ),
                  IconButton(
                    tooltip: 'Delete',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => _deleteCharacterById(ch.id),
                  ),
                  const Icon(Icons.drag_handle, size: 18),
                ]),
              ),
            );
          },
        ),
      ),
    ]);
    }
    void _moveLayer(int delta) {
    final t = _selectedLayerIdx + delta;
    if (t < 0 || t >= _layers.length) return;
    _pushUndo();
    setState(() {
      _layers.insert(t, _layers.removeAt(_selectedLayerIdx));
      _selectedLayerIdx = t;
    });
  }

  Future<void> _addStageLayer(StageLayerType type, String preset, String title) async {
    final path = type == StageLayerType.object ? await _pickFile('image/*') : null;
    _pushUndo();
    setState(() {
      _stageEmptyMode = false;
      _layers.add(StageLayerItem(id: 'lyr_${DateTime.now().microsecondsSinceEpoch}', title: title, type: type, preset: preset, path: path, opacity: type == StageLayerType.overlay ? 0.5 : 1.0));
      _selectedLayerIdx = _layers.length - 1;
    });
  }

  List<TimelineClip> _clipsForTrack(String track) => track == 'bg' ? _bgClips : (track == 'audio' ? _audioClips : _charClips);

  TimelineClip? _activeClip(String track) {
    final clips = _clipsForTrack(track);
    if (_selectedClipId != null) {
      for (final cl in clips) {
        if (cl.id == _selectedClipId) return cl;
      }
    }
    return clips.isEmpty ? null : clips.first;
  }

  void _splitSelectedTrack() {
    final clips = _clipsForTrack(_activeTrack);
    final idx = clips.indexWhere((cl) => _curSec > cl.startSec + 0.2 && _curSec < cl.endSec - 0.2);
    if (idx == -1) return;
    _pushUndo();
    final target = clips[idx];
    setState(() {
      target.durationSec = _curSec - target.startSec;
      final r = TimelineClip(id: '${_activeTrack}_${DateTime.now().microsecondsSinceEpoch}', title: '${target.title} (Cut)', startSec: _curSec, durationSec: target.endSec - _curSec, path: target.path, greenBg: target.greenBg, charId: target.charId, poseOverride: target.poseOverride, actionOverride: target.actionOverride);
      clips.insert(idx + 1, r);
      _selectedClipId = r.id;
    });
  }

  void _deleteSelectedClip() {
    if (_activeTrack == 'char') {
      _deleteSelectedCharacter();
      return;
    }
    final clips = _clipsForTrack(_activeTrack);
    final clip = _activeClip(_activeTrack);
    if (clip == null) return;
    _pushUndo();
    setState(() {
      clips.removeWhere((c) => c.id == clip.id);
      _selectedClipId = clips.isEmpty ? null : clips.first.id;
    });
  }

  Future<void> _replaceSelectedClip() async {
    final clip = _activeClip(_activeTrack);
    if (clip == null) return;
    if (_activeTrack == 'bg') {
      final p = await _pickFile('image/*');
      if (p == null) return;
      _pushUndo();
      setState(() { clip.path = p; clip.greenBg = false; clip.title = p.split('/').last; _scene.bgPath = p; _scene.greenBg = false; });
    } else if (_activeTrack == 'audio') {
      final p = await _pickFile('audio/*');
      if (p == null) return;
      _pushUndo();
      final name = p.split('/').last;
      setState(() { clip.path = p; clip.title = name; _audioPath = p; _audioName = name; });
    } else {
      _pushUndo();
      setState(() { clip.charId = _c.id; clip.title = '${_c.name} [${_c.viewPose.label}]'; clip.poseOverride = _c.viewPose; clip.actionOverride = _c.action; });
    }
  }

  Future<void> _addNextClip() async {
    final clips = _clipsForTrack(_activeTrack);
    double nextStart = 0;
    for (final cl in clips) {
      if (cl.endSec > nextStart) nextStart = cl.endSec;
    }
    final mime = _activeTrack == 'bg' ? 'image/*' : (_activeTrack == 'audio' ? 'audio/*' : null);
    final path = mime == null ? null : await _pickFile(mime);
    if (mime != null && path == null) return;
    _pushUndo();
    final nc = TimelineClip(id: '${_activeTrack}_${DateTime.now().microsecondsSinceEpoch}', title: path != null ? path.split('/').last : '${_c.name} [${_c.viewPose.label}]', startSec: nextStart, durationSec: _activeTrack == 'audio' ? 12 : 10, path: path, charId: _activeTrack == 'char' ? _c.id : null, poseOverride: _activeTrack == 'char' ? _c.viewPose : null, actionOverride: _activeTrack == 'char' ? _c.action : null);
    setState(() { _stageEmptyMode = false; clips.add(nc); _selectedClipId = nc.id; });
  }

  Future<void> _attachPart(String key) async {
    final path = await _pickFile('image/*');
    if (path == null) return;
    _pushUndo();
    setState(() {
      _selectedPartKey = key;
      final s = _slotByKey(_c, key);
      s.path = path; s.visible = true; _draftKey = key; _draftSlot = s.clone();
      if (key == 'head') _c.poseHeadPaths[_c.viewPose.name] = path;
      if (key == 'body') _c.poseBodyPaths[_c.viewPose.name] = path;
      if (key == 'hairBack') _c.poseHairBackPaths[_c.viewPose.name] = path;
    });
  }

  void _captureCharKeyframe() {
    _pushUndo();
    _keyPoses.removeWhere((k) => k.frame == _frame);
    _keyPoses.add(CustomKeyPose(frame: _frame, poseData: {'action': _c.action.name, 'x': _c.x, 'y': _c.y, 'rotation': _c.rotation, 'head': _c.head.toJson(), 'body': _c.body.toJson(), 'armL': _c.armL.toJson(), 'armR': _c.armR.toJson(), 'legL': _c.legL.toJson(), 'legR': _c.legR.toJson()}));
    _keyPoses.sort((a, b) => a.frame.compareTo(b.frame));
    setState(() {});
    _toast('Key captured @ frame $_frame');
  }

  void _applyKeyframe(CustomKeyPose kp) {
    _pushUndo();
    final m = kp.poseData;
    setState(() {
      _frame = kp.frame;
      _c.action = ActionPreset.values.firstWhere((e) => e.name == m['action'], orElse: () => _c.action);
      _c.x = (m['x'] as num?)?.toDouble() ?? _c.x; _c.y = (m['y'] as num?)?.toDouble() ?? _c.y; _c.rotation = (m['rotation'] as num?)?.toDouble() ?? _c.rotation;
      _c.head.applyJson(m['head'] as Map<String, dynamic>?); _c.body.applyJson(m['body'] as Map<String, dynamic>?);
      _c.armL.applyJson(m['armL'] as Map<String, dynamic>?); _c.armR.applyJson(m['armR'] as Map<String, dynamic>?);
      _c.legL.applyJson(m['legL'] as Map<String, dynamic>?); _c.legR.applyJson(m['legR'] as Map<String, dynamic>?);
    });
  }

  void _addCameraKeyframe() {
    _camKeys.removeWhere((k) => k.frame == _frame);
    _camKeys.add(CameraKeyframe(frame: _frame, zoom: _camZoom, panX: _camPan.dx, panY: _camPan.dy, shake: _camShake));
    _camKeys.sort((a, b) => a.frame.compareTo(b.frame));
    setState(() {});
    _toast('Camera key @ frame $_frame');
  }

  Widget _slider(String label, double val, double min, double max, void Function(double) onSet) => Row(children: [
        SizedBox(width: 86, child: Text('$label: ${val.toStringAsFixed(1)}', style: const TextStyle(fontSize: 11))),
        Expanded(child: Slider(value: val.clamp(min, max), min: min, max: max, onChangeStart: (_) => _pushUndo(), onChanged: (v) => setState(() => onSet(v)))),
      ]);
    Widget _buildFullTabPanel() {
    final c = _c;
    final slot = _slotByKey(c, _selectedPartKey);
    return switch (_tab) {
      StudioTab.parts => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 5, runSpacing: 4, children: [
            FilterChip(label: const Text('Bones Overlay'), selected: _showBonesOverlay, onSelected: (v) => setState(() => _showBonesOverlay = v)),
            FilterChip(label: Text(_boneConnectMode ? 'Tap Target Joint...' : 'Snap/Link Joints'), selected: _boneConnectMode, onSelected: (v) => setState(() { _boneConnectMode = v; _boneLinkSource = null; })),
          ]),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 4, children: [
            for (final k in ['hairBack', 'head', 'hairFront', 'beard', 'eyes', 'eyesClosed', 'body', 'armL', 'armR', 'legL', 'legR'])
              ChoiceChip(label: Text(k), selected: _selectedPartKey == k, onSelected: (_) => setState(() => _selectedPartKey = k)),
          ]),
          const SizedBox(height: 6),
          Wrap(spacing: 6, children: [
            FilledButton.icon(onPressed: () => _attachPart(_selectedPartKey), icon: const Icon(Icons.add_photo_alternate, size: 16), label: const Text('Attach')),
            FilterChip(label: const Text('Visible'), selected: slot.visible, onSelected: (v) { _pushUndo(); setState(() => slot.visible = v); }),
          ]),
          _slider('Part X', slot.dx, -160, 160, (v) => slot.dx = v),
          _slider('Part Y', slot.dy, -160, 160, (v) => slot.dy = v),
          _slider('Scale X', slot.scaleX, 0.25, 2.8, (v) => slot.scaleX = v),
          _slider('Scale Y', slot.scaleY, 0.25, 2.8, (v) => slot.scaleY = v),
          _slider('Blur', slot.blur, 0, 20, (v) => slot.blur = v),
        ]),
      StudioTab.characters => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 6, children: [
            for (final p in StudioViewPose.values)
              ChoiceChip(label: Text(p.label), selected: c.viewPose == p, onSelected: (_) { _pushUndo(); setState(() => c.viewPose = p); }),
          ]),
          SwitchListTile(dense: true, title: const Text('Path Ghost Preview'), value: c.pathGhostEnabled, onChanged: (v) { _pushUndo(); setState(() => c.pathGhostEnabled = v); }),
          SwitchListTile(dense: true, title: const Text('Auto Path by View Pose'), value: c.autoPoseDirection, onChanged: (v) { _pushUndo(); setState(() => c.autoPoseDirection = v); }),
          SwitchListTile(dense: true, title: const Text('Auto Eye Blink'), value: c.autoBlink, onChanged: (v) { _pushUndo(); setState(() => c.autoBlink = v); }),
          SwitchListTile(dense: true, title: const Text('Lip Sync / Talk'), value: c.lipSync, onChanged: (v) { _pushUndo(); setState(() => c.lipSync = v); }),
          SwitchListTile(dense: true, title: const Text('Flip L/R'), value: c.flipLR, onChanged: (v) { _pushUndo(); setState(() => c.flipLR = v); }),
          Wrap(spacing: 4, runSpacing: 4, children: [
            for (final e in Emotion.values)
              ChoiceChip(label: Text(e.name), selected: c.emotion == e, onSelected: (_) { _pushUndo(); setState(() => c.emotion = e); }),
          ]),
          const SizedBox(height: 6),
          Wrap(spacing: 4, runSpacing: 4, children: [
            for (final cat in ActionCategory.values)
              ChoiceChip(label: Text(cat.name), selected: _actionCat == cat, onSelected: (_) => setState(() => _actionCat = cat)),
          ]),
          const SizedBox(height: 6),
          Wrap(spacing: 4, runSpacing: 4, children: [
            for (final a in (_actionCat == ActionCategory.all ? ActionPreset.values : ActionPreset.values.where((x) => x.category == _actionCat)))
              ChoiceChip(label: Text(a.name), selected: c.action == a, onSelected: (_) { _pushUndo(); setState(() { c.action = a; if (a == ActionPreset.carDrive || a == ActionPreset.bikeRide || a == ActionPreset.cycle || a == ActionPreset.oxCart) c.vehicle.visible = true; }); }),
          ]),
        ]),
      StudioTab.library => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 5, runSpacing: 4, children: [
            for (final f in StudioLibraryFolder.values)
              ChoiceChip(label: Text(f.label), selected: _activeFolder == f, onSelected: (_) async { setState(() => _activeFolder = f); await _refreshFolderFiles(); }),
          ]),
          const SizedBox(height: 6),
          Wrap(spacing: 6, children: [
            for (final m in PathMoveMode.values)
              ChoiceChip(label: Text(m.label), selected: c.pathMode == m, onSelected: (_) { _pushUndo(); setState(() => c.pathMode = m); }),
          ]),
          _slider('Circle R', c.pathRadius, 15, 130, (v) => c.pathRadius = v),
        ]),
      StudioTab.layers => SizedBox(height: 290, child: _buildTracksLayerPanel()),
      StudioTab.scenes => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 5, runSpacing: 4, children: [
            for (final m in StudioMaskMode.values)
              ChoiceChip(label: Text(m.name), selected: _maskMode == m, onSelected: (v) => setState(() { _maskMode = m; _maskEnabled = m != StudioMaskMode.none; })),
          ]),
          SwitchListTile(dense: true, title: const Text('Animate Mask'), value: _animateMask, onChanged: (v) => setState(() => _animateMask = v)),
          _slider('Mask Size', _maskSize, 0.25, 1.0, (v) => _maskSize = v),
          SwitchListTile(dense: true, title: const Text('Green BG (Chroma Key)'), value: _scene.greenBg, onChanged: (v) { _pushUndo(); setState(() => _scene.greenBg = v); }),
          FilledButton.icon(onPressed: () async { final p = await _pickFile('image/*'); if (p != null) { _pushUndo(); setState(() { _scene.bgPath = p; _scene.greenBg = false; }); } }, icon: const Icon(Icons.image), label: const Text('Attach / Replace BG PNG')),
          _slider('BG Scale', _scene.bgScale, 0.5, 2.5, (v) => _scene.bgScale = v),
          _slider('BG Blur', _scene.bgBlur, 0, 14, (v) => _scene.bgBlur = v),
        ]),
      StudioTab.properties => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, children: [
            FilterChip(label: const Text('Cam Anim'), selected: _camAnimEnabled, onSelected: (v) => setState(() => _camAnimEnabled = v)),
            ActionChip(label: Text('Add Cam Key (${_camKeys.length})'), onPressed: _addCameraKeyframe),
          ]),
          _slider('Cam Shake', _camShake, 0, 2.0, (v) => _camShake = v),
          _slider('Cam Zoom', _camZoom, 0.7, 2.0, (v) => _camZoom = v),
          _slider('Pos X', c.x, -220, 220, (v) => c.x = v),
          _slider('Pos Y', c.y, -140, 140, (v) => c.y = v),
          _slider('Scale X', c.scaleX, 0.3, 2.5, (v) => c.scaleX = v),
          _slider('Scale Y', c.scaleY, 0.3, 2.5, (v) => c.scaleY = v),
          _slider('Rotation', c.rotation, -180, 180, (v) => c.rotation = v),
          _slider('Opacity', c.opacity, 0.1, 1.0, (v) => c.opacity = v),
          _slider('Char Blur', c.charBlur, 0, 14, (v) => c.charBlur = v),
          _slider('Speed', c.speed, 0.3, 3.0, (v) => c.speed = v),
        ]),
      StudioTab.audio => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FilledButton.icon(onPressed: () async { final p = await _pickFile('audio/*'); if (p != null) { _pushUndo(); setState(() { _audioPath = p; _audioName = p.split('/').last; }); } }, icon: const Icon(Icons.audiotrack), label: Text('Pick Audio ($_audioName)')),
          _slider('Volume', _volume, 0, 1, (v) async { _volume = v; try { await _channel.invokeMethod('setVolume', {'volume': v}); } catch (_) {} }),
        ]),
      StudioTab.timeline => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _buildClipToolbar(),
          Text('Frame: $_frame / ${_exportMinutes * 60 * _fps}'),
          _slider('Scrub', _frame.toDouble(), 0, 1800, (v) => _frame = v.round()),
          Wrap(spacing: 6, children: [
            FilledButton.icon(onPressed: _captureCharKeyframe, icon: const Icon(Icons.key, size: 16), label: const Text('Capture Key')),
            OutlinedButton.icon(onPressed: _splitSelectedTrack, icon: const Icon(Icons.content_cut, size: 16), label: const Text('Split')),
            OutlinedButton.icon(onPressed: _replaceSelectedClip, icon: const Icon(Icons.swap_horiz, size: 16), label: const Text('Replace')),
            OutlinedButton.icon(onPressed: _deleteSelectedClip, icon: const Icon(Icons.delete_outline, size: 16), label: const Text('Delete')),
          ]),
          if (_keyPoses.isNotEmpty) Wrap(spacing: 5, children: _keyPoses.map((kp) => ActionChip(label: Text('Key @${kp.frame}'), onPressed: () => _applyKeyframe(kp))).toList()),
        ]),
      StudioTab.exportTab => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 6, children: [for (final m in [1, 5, 10, 20]) ChoiceChip(label: Text('${m}m'), selected: _exportMinutes == m, onSelected: (_) => setState(() => _exportMinutes = m))]),
          const SizedBox(height: 8),
          FilledButton.icon(onPressed: _rendering ? null : _exportMp4, icon: const Icon(Icons.movie), label: Text(_rendering ? 'Rendering...' : 'Export MP4')),
          const SizedBox(height: 6),
          OutlinedButton.icon(onPressed: _snapshotPng, icon: const Icon(Icons.image), label: const Text('Save PNG')),
          if (_lastSaved.isNotEmpty) Text('Saved: $_lastSaved', style: const TextStyle(fontSize: 11)),
        ]),
    };
    }
    Widget _slotLayer(PartSlot s, double w, double h, Color fallback, String label, double angle) {
    if (!s.visible) return const SizedBox.shrink();
    final child = s.path != null
        ? Image.file(File(s.path!), width: w * s.scaleX, height: h * s.scaleY, fit: BoxFit.contain)
        : Container(
            width: w * s.scaleX, height: h * s.scaleY, alignment: Alignment.center,
            decoration: BoxDecoration(color: fallback.withOpacity(0.85), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.black, width: 1.5)),
            child: Text(label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.white)),
          );
    final filtered = s.blur > 0 ? ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: s.blur, sigmaY: s.blur), child: child) : child;
    return Opacity(opacity: s.opacity.clamp(0.05, 1.0), child: Transform.translate(offset: Offset(s.dx, s.dy), child: Transform.rotate(angle: angle + s.rotation, alignment: Alignment.topCenter, child: filtered)));
  }

  Widget _drawPuppet(StudioCharacter c, double t, bool blink, bool talkOpen) {
    final pulse = math.sin(t * 2.4);
    double bob = pulse * 1.5, armLA = 0, armRA = 0, headTilt = 0, bodyRot = 0;
    if (c.action == ActionPreset.walk || c.action == ActionPreset.run) { bob = pulse * 3; armLA = pulse * 0.45; armRA = -pulse * 0.45; }
    else if (c.action == ActionPreset.eat || c.action == ActionPreset.drinkTea) { headTilt = (pulse * 0.08).abs(); armRA = -1.15; }
    else if (c.action == ActionPreset.sleep) { bodyRot = -1.25; bob = 20; }
    final mouth = c.activeMouth(talkOpen), brow = c.activeBrow(), eyesSlot = blink && c.eyesClosed.path != null ? c.eyesClosed : c.eyes;
    final isCartoon = c.modelType == IndianCharacterModelType.cartoonCharacter2D;

    return ImageFiltered(
      imageFilter: ui.ImageFilter.blur(sigmaX: c.charBlur, sigmaY: c.charBlur),
      child: Opacity(
        opacity: c.opacity.clamp(0.05, 1.0),
        child: Transform.translate(
          offset: Offset(c.x, c.y + bob),
          child: Transform.rotate(
            angle: c.rotation * math.pi / 180 + bodyRot,
            child: Transform.scale(
              scaleX: (c.flipLR ? -1 : 1) * c.scaleX,
              scaleY: c.scaleY,
              child: Stack(alignment: Alignment.center, children: [
                if (c.vehicle.visible) _slotLayer(c.vehicle, 100, 50, Colors.teal, 'VEHICLE', 0),
                _slotLayer(c.hairBack, 92, 92, Colors.brown.shade900, '', 0),
                _slotLayer(c.legL, 28, 66, isCartoon ? Colors.orange.shade700 : Colors.blueGrey.shade700, 'L-LEG', -armLA * 0.5),
                _slotLayer(c.legR, 28, 66, isCartoon ? Colors.orange.shade800 : Colors.blueGrey.shade800, 'R-LEG', -armRA * 0.5),
                _slotLayer(c.body, 84, 90, isCartoon ? Colors.amber.shade700 : Colors.deepPurple, 'BODY', 0),
                Transform.rotate(angle: headTilt, child: Stack(alignment: Alignment.center, children: [
                  _slotLayer(c.head, 82, 76, Colors.amber.shade300, 'HEAD', 0),
                  if (eyesSlot.path != null) _slotLayer(eyesSlot, 54, 24, Colors.transparent, '', 0),
                  if (brow.path != null) _slotLayer(brow, 50, 16, Colors.transparent, '', 0),
                  if (mouth.path != null) _slotLayer(mouth, 40, 20, Colors.transparent, '', 0),
                  _slotLayer(c.hairFront, 84, 54, Colors.brown.shade600, 'HAIR', 0),
                ])),
                _slotLayer(c.armL, 30, 68, isCartoon ? Colors.deepOrange : Colors.indigo.shade700, 'L-ARM', armLA),
                _slotLayer(c.armR, 30, 68, isCartoon ? Colors.deepOrange : Colors.indigo.shade700, 'R-ARM', armRA),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
class _ToonStudioLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(7)), Paint()..color = Colors.deepPurple);
    final p = Path()..moveTo(size.width * 0.42, size.height * 0.32)..lineTo(size.width * 0.72, size.height * 0.5)..lineTo(size.width * 0.42, size.height * 0.68)..close();
    canvas.drawPath(p, Paint()..color = Colors.white);
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _StudioPathMaskClipper extends CustomClipper<Path> {
  final StudioMaskMode mode;
  final double progress;
  _StudioPathMaskClipper({required this.mode, required this.progress});
  @override
  Path getClip(Size size) {
    final r = Offset.zero & size;
    return switch (mode) {
      StudioMaskMode.none => Path()..addRect(r),
      StudioMaskMode.circle => Path()..addOval(Rect.fromCircle(center: size.center(Offset.zero), radius: (math.min(size.width, size.height) * 0.52) * progress)),
      StudioMaskMode.rrect => Path()..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: size.center(Offset.zero), width: size.width * progress, height: size.height * progress), const Radius.circular(20))),
      StudioMaskMode.wipeH => Path()..addRect(Rect.fromLTWH(0, 0, size.width * progress, size.height)),
      StudioMaskMode.wipeV => Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height * progress)),
    };
  }
  @override
  bool shouldReclip(covariant _StudioPathMaskClipper oldClipper) => oldClipper.mode != mode || oldClipper.progress != progress;
}

class _RigBonesPainter extends CustomPainter {
  final StudioCharacter c;
  final String selectedKey;
  final String? linkSource;
  _RigBonesPainter({required this.c, required this.selectedKey, required this.linkSource});
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2 + c.x, size.height / 2 + c.y);
    final joints = <String, Offset>{
      'head': center + Offset(c.head.dx, c.head.dy * 0.55),
      'body': center + Offset(c.body.dx, c.body.dy * 0.45),
      'armL': center + Offset(c.armL.dx * 1.3, c.armL.dy * 0.7),
      'armR': center + Offset(c.armR.dx * 1.3, c.armR.dy * 0.7),
      'legL': center + Offset(c.legL.dx * 1.2, c.legL.dy * 0.75),
      'legR': center + Offset(c.legR.dx * 1.2, c.legR.dy * 0.75),
    };
    final bp = Paint()..color = Colors.cyanAccent.withOpacity(0.85)..strokeWidth = 2.2..style = PaintingStyle.stroke;
    void link(String a, String b) { if (joints[a] != null && joints[b] != null) canvas.drawLine(joints[a]!, joints[b]!, bp); }
    link('body', 'head'); link('body', 'armL'); link('body', 'armR'); link('body', 'legL'); link('body', 'legR');
    for (final e in joints.entries) {
      final sel = e.key == selectedKey || e.key == linkSource;
      canvas.drawCircle(e.value, sel ? 7.5 : 5, Paint()..color = sel ? Colors.amberAccent : Colors.white);
    }
  }
  @override
  bool shouldRepaint(covariant _RigBonesPainter oldDelegate) => true;
}

class _PathOverlayPainter extends CustomPainter {
  final List<Offset> points;
  _PathOverlayPainter(this.points);
  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final c = Offset(size.width / 2, size.height / 2);
    final p = Paint()..color = Colors.amberAccent.withOpacity(0.85)..strokeWidth = 2.0..style = PaintingStyle.stroke;
    final path = Path()..moveTo(c.dx + points.first.dx, c.dy + points.first.dy);
    for (int i = 1; i < points.length; i++) path.lineTo(c.dx + points[i].dx, c.dy + points[i].dy);
    canvas.drawPath(path, p);
    for (final pt in points) canvas.drawCircle(c + pt, 4, Paint()..color = Colors.redAccent);
  }
  @override
  bool shouldRepaint(covariant _PathOverlayPainter oldDelegate) => oldDelegate.points != points;
}

class _OverlayEffectPainter extends CustomPainter {
  final int frame;
  final String preset;
  _OverlayEffectPainter({required this.frame, required this.preset});
  @override
  void paint(Canvas canvas, Size size) {
    if (preset != 'rain') return;
    final p = Paint()..color = Colors.lightBlueAccent.withOpacity(0.55)..strokeWidth = 1.2;
    for (int i = 0; i < 45; i++) {
      final x = ((i * 37 + frame * 5) % math.max(1, size.width.toInt())).toDouble();
      final y = ((i * 23 + frame * 16) % math.max(1, size.height.toInt())).toDouble();
      canvas.drawLine(Offset(x, y), Offset(x - 4, y + 14), p);
    }
  }
  @override
  bool shouldRepaint(covariant _OverlayEffectPainter oldDelegate) => oldDelegate.frame != frame || oldDelegate.preset != preset;
}
