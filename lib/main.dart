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
  layers,
  scenes,
  properties,
  audio,
  timeline,
  exportTab,
}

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

enum TouchAdjustTool {
  none,
  scale,
  stretch,
}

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

class StageLayerItem {
  final String id;
  String title;
  StageLayerType type;
  String preset;
  String? path;
  double dx;
  double dy;
  double scale;
  double opacity;
  double blur;
  bool visible;

  StageLayerItem({
    required this.id,
    required this.title,
    required this.type,
    this.preset = 'none',
    this.path,
    this.dx = 0,
    this.dy = 0,
    this.scale = 1.0,
    this.opacity = 1.0,
    this.blur = 0.0,
    this.visible = true,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'type': type.name,
        'preset': preset,
        'path': path,
        'dx': dx,
        'dy': dy,
        'scale': scale,
        'opacity': opacity,
        'blur': blur,
        'visible': visible,
      };

  factory StageLayerItem.fromJson(Map<String, dynamic> m) => StageLayerItem(
        id: (m['id'] as String?) ?? 'lyr_${DateTime.now().microsecondsSinceEpoch}',
        title: (m['title'] as String?) ?? 'Layer',
        type: StageLayerType.values.firstWhere(
          (e) => e.name == m['type'],
          orElse: () => StageLayerType.object,
        ),
        preset: (m['preset'] as String?) ?? 'none',
        path: m['path'] as String?,
        dx: (m['dx'] as num?)?.toDouble() ?? 0,
        dy: (m['dy'] as num?)?.toDouble() ?? 0,
        scale: (m['scale'] as num?)?.toDouble() ?? 1.0,
        opacity: (m['opacity'] as num?)?.toDouble() ?? 1.0,
        blur: (m['blur'] as num?)?.toDouble() ?? 0.0,
        visible: (m['visible'] as bool?) ?? true,
      );
}

class TimelineClip {
  final String id;
  String title;
  double startSec;
  double durationSec;
  String? path;
  bool greenBg;
  String? charId;
  StudioViewPose? poseOverride;
  ActionPreset? actionOverride;

  TimelineClip({
    required this.id,
    required this.title,
    required this.startSec,
    required this.durationSec,
    this.path,
    this.greenBg = false,
    this.charId,
    this.poseOverride,
    this.actionOverride,
  });

  double get endSec => startSec + durationSec;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'startSec': startSec,
        'durationSec': durationSec,
        'path': path,
        'greenBg': greenBg,
        'charId': charId,
        'poseOverride': poseOverride?.name,
        'actionOverride': actionOverride?.name,
      };

  factory TimelineClip.fromJson(Map<String, dynamic> m) => TimelineClip(
        id: (m['id'] as String?) ?? 'clip_${DateTime.now().microsecondsSinceEpoch}',
        title: (m['title'] as String?) ?? 'Clip',
        startSec: (m['startSec'] as num?)?.toDouble() ?? 0,
        durationSec: (m['durationSec'] as num?)?.toDouble() ?? 10,
        path: m['path'] as String?,
        greenBg: (m['greenBg'] as bool?) ?? false,
        charId: m['charId'] as String?,
        poseOverride: (m['poseOverride'] as String?) == null
            ? null
            : StudioViewPose.values.firstWhere(
                (v) => v.name == m['poseOverride'],
                orElse: () => StudioViewPose.front,
              ),
        actionOverride: (m['actionOverride'] as String?) == null
            ? null
            : ActionPreset.values.firstWhere(
                (v) => v.name == m['actionOverride'],
                orElse: () => ActionPreset.idle,
              ),
      );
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
}

class StudioCharacter {
  final String id;
  String name;
  String gender = 'Male';
  IndianCharacterModelType modelType = IndianCharacterModelType.cutoutPuppet2D;
  StudioViewPose viewPose = StudioViewPose.front;
  PathMoveMode pathMode = PathMoveMode.none;
  bool autoPoseDirection = false;
  bool pathGhostEnabled = false;
  bool flipLR = false;
  bool lipSync = true;
  bool autoBlink = true;
  bool forceBlink = false;
  int blinkIntervalFrames = 90;
  bool pathLoop = true;
  double pathRadius = 55;
  final List<Offset> pathPoints = [
    const Offset(-110, 20),
    const Offset(0, -25),
    const Offset(110, 20),
  ];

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

  bool get isBackFacing =>
      viewPose == StudioViewPose.back || viewPose == StudioViewPose.threeQuarterBack;

  PathMoveMode get effectivePathMode {
    if (!autoPoseDirection) return pathMode;
    return switch (viewPose) {
      StudioViewPose.front => PathMoveMode.horizontal,
      StudioViewPose.side => PathMoveMode.horizontal,
      StudioViewPose.threeQuarterFront => PathMoveMode.diagonal,
      StudioViewPose.threeQuarterBack => PathMoveMode.diagonal,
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
        'id': id,
        'name': name,
        'gender': gender,
        'modelType': modelType.name,
        'viewPose': viewPose.name,
        'pathMode': pathMode.name,
        'autoPoseDirection': autoPoseDirection,
        'pathGhostEnabled': pathGhostEnabled,
        'flipLR': flipLR,
        'lipSync': lipSync,
        'autoBlink': autoBlink,
        'forceBlink': forceBlink,
        'blinkIntervalFrames': blinkIntervalFrames,
        'pathLoop': pathLoop,
        'pathRadius': pathRadius,
        'pathPoints': pathPoints.map((p) => {'dx': p.dx, 'dy': p.dy}).toList(),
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
        'eyesClosed': eyesClosed.toJson(),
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
        'poseHeadPaths': poseHeadPaths,
        'poseBodyPaths': poseBodyPaths,
        'poseHairBackPaths': poseHairBackPaths,
      };

  void applyJson(Map<String, dynamic> m) {
    name = (m['name'] as String?) ?? name;
    gender = (m['gender'] as String?) ?? gender;
    final modelName = m['modelType'] as String?;
    if (modelName != null) {
      modelType = IndianCharacterModelType.values.firstWhere(
        (e) => e.name == modelName,
        orElse: () => IndianCharacterModelType.cutoutPuppet2D,
      );
    }
    final poseName = (m['viewPose'] as String?) ?? (m['viewMode'] as String?);
    if (poseName != null) {
      viewPose = StudioViewPose.values.firstWhere(
        (v) => v.name == poseName || v.label.toLowerCase() == poseName.toLowerCase(),
        orElse: () => StudioViewPose.front,
      );
    }
    final modeName = m['pathMode'] as String?;
    if (modeName != null) {
      pathMode = PathMoveMode.values.firstWhere((e) => e.name == modeName, orElse: () => PathMoveMode.none);
    }
    autoPoseDirection = (m['autoPoseDirection'] as bool?) ?? autoPoseDirection;
    pathGhostEnabled = (m['pathGhostEnabled'] as bool?) ?? pathGhostEnabled;
    flipLR = (m['flipLR'] as bool?) ?? flipLR;
    lipSync = (m['lipSync'] as bool?) ?? lipSync;
    autoBlink = (m['autoBlink'] as bool?) ?? autoBlink;
    forceBlink = (m['forceBlink'] as bool?) ?? forceBlink;
    blinkIntervalFrames = (m['blinkIntervalFrames'] as num?)?.toInt() ?? blinkIntervalFrames;
    pathLoop = (m['pathLoop'] as bool?) ?? pathLoop;
    pathRadius = (m['pathRadius'] as num?)?.toDouble() ?? pathRadius;

    final pts = m['pathPoints'] as List?;
    if (pts != null && pts.isNotEmpty) {
      pathPoints.clear();
      for (final item in pts) {
        if (item is Map) {
          pathPoints.add(Offset(
            (item['dx'] as num?)?.toDouble() ?? 0,
            (item['dy'] as num?)?.toDouble() ?? 0,
          ));
        }
      }
    }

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
    eyesClosed.applyJson(m['eyesClosed'] as Map<String, dynamic>?);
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

    for (final entry in [
      ('poseHeadPaths', poseHeadPaths),
      ('poseBodyPaths', poseBodyPaths),
      ('poseHairBackPaths', poseHairBackPaths),
    ]) {
      final raw = m[entry.$1];
      if (raw is Map) {
        entry.$2.clear();
        raw.forEach((k, v) => entry.$2[k.toString()] = v as String?);
      }
    }
  }
}

class SceneItem {
  String title;
  String? bgPath;
  bool greenBg;
  double bgScale;
  double bgDx;
  double bgDy;
  double bgBlur;

  SceneItem(
    this.title, {
    this.bgPath,
    this.greenBg = false,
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
  ActionCategory _actionCat = ActionCategory.all;
  StudioLibraryFolder _activeFolder = StudioLibraryFolder.humans;
  TouchAdjustTool _touchTool = TouchAdjustTool.none;
  PartSlot? _draftSlot;
  String? _draftKey;

  final List<StudioCharacter> _chars = [
    StudioCharacter('c1', 'Puppet 1', modelType: IndianCharacterModelType.cutoutPuppet2D),
  ];
  int _selectedChar = 0;
  String _selectedPartKey = 'head';

  final List<SceneItem> _scenes = [SceneItem('Scene 1')];
  int _selectedScene = 0;

  final List<StageLayerItem> _layers = [
    StageLayerItem(id: 'l_bg', title: 'Background', type: StageLayerType.bg),
    StageLayerItem(id: 'l_obj_tree', title: 'Tree', type: StageLayerType.object, preset: 'tree', dx: -120, dy: 25),
    StageLayerItem(id: 'l_char', title: 'Characters', type: StageLayerType.character),
    StageLayerItem(id: 'l_obj_gate', title: 'Gate', type: StageLayerType.object, preset: 'gate', dx: 115, dy: 30),
    StageLayerItem(id: 'l_loop', title: 'Birds Loop', type: StageLayerType.looper, preset: 'birds'),
    StageLayerItem(id: 'l_ov', title: 'Rain Overlay', type: StageLayerType.overlay, preset: 'rain', opacity: 0.45),
    StageLayerItem(id: 'l_vfx', title: 'Glow VFX', type: StageLayerType.vfx, preset: 'glow', opacity: 0.12),
    StageLayerItem(id: 'l_tr', title: 'Fade Transition', type: StageLayerType.transition, preset: 'fade', opacity: 0.0),
  ];
  int _selectedLayerIdx = 2;

  final List<TimelineClip> _bgClips = [
    TimelineClip(id: 'bg1', title: 'Scene 1 BG', startSec: 0, durationSec: 20),
  ];
  final List<TimelineClip> _charClips = [
    TimelineClip(id: 'ch1', title: 'Puppet 1', startSec: 0, durationSec: 20, charId: 'c1'),
  ];
  final List<TimelineClip> _audioClips = [
    TimelineClip(id: 'au1', title: 'None', startSec: 0, durationSec: 20),
  ];

  String _activeTrack = 'char';
  String? _selectedClipId;
  String? _playingAudioPath;

  double _camZoom = 1.0;
  Offset _camPan = Offset.zero;

  final int _fps = 30;
  int _frame = 0;
  int _exportMinutes = 1;
  double _volume = 0.85;

  String? _audioPath;
  String _audioName = 'None';
  String _lastSaved = '';
  bool _playing = false;
  bool _rendering = false;
  bool _showPathOverlay = true;
  Timer? _timer;

  final List<String> _undoStack = [];
  Map<String, dynamic> _namedRigs = {};

  StudioCharacter get _c => _chars[_selectedChar.clamp(0, _chars.length - 1)];
  SceneItem get _scene => _scenes[_selectedScene.clamp(0, _scenes.length - 1)];
  StageLayerItem get _activeLayer => _layers[_selectedLayerIdx.clamp(0, _layers.length - 1)];
  double get _curSec => _frame / _fps;

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<Directory> _folderDir(StudioLibraryFolder folder) async {
    final base = await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/ToonStudio_Library/${folder.folderName}');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  void _pushUndo() {
    _undoStack.add(jsonEncode({
      'frame': _frame,
      'selectedChar': _selectedChar,
      'selectedScene': _selectedScene,
      'selectedLayerIdx': _selectedLayerIdx,
      'activeTrack': _activeTrack,
      'selectedClipId': _selectedClipId,
      'camZoom': _camZoom,
      'camPanX': _camPan.dx,
      'camPanY': _camPan.dy,
      'chars': _chars.map((e) => e.toJson()).toList(),
      'layers': _layers.map((e) => e.toJson()).toList(),
      'bgPath': _scene.bgPath,
      'greenBg': _scene.greenBg,
      'bgScale': _scene.bgScale,
      'bgDx': _scene.bgDx,
      'bgDy': _scene.bgDy,
      'bgBlur': _scene.bgBlur,
      'bgClips': _bgClips.map((e) => e.toJson()).toList(),
      'charClips': _charClips.map((e) => e.toJson()).toList(),
      'audioClips': _audioClips.map((e) => e.toJson()).toList(),
      'audioPath': _audioPath,
      'audioName': _audioName,
    }));
    if (_undoStack.length > 50) _undoStack.removeAt(0);
  }

  void _undo() {
    if (_undoStack.isEmpty) {
      _toast('Nothing to undo');
      return;
    }
    final snap = jsonDecode(_undoStack.removeLast()) as Map<String, dynamic>;
    setState(() {
      _frame = (snap['frame'] as num?)?.toInt() ?? _frame;
      _selectedScene = ((snap['selectedScene'] as num?)?.toInt() ?? _selectedScene).clamp(0, _scenes.length - 1);
      _activeTrack = (snap['activeTrack'] as String?) ?? _activeTrack;
      _selectedClipId = snap['selectedClipId'] as String?;
      _camZoom = (snap['camZoom'] as num?)?.toDouble() ?? _camZoom;
      _camPan = Offset((snap['camPanX'] as num?)?.toDouble() ?? 0, (snap['camPanY'] as num?)?.toDouble() ?? 0);
      _scene.bgPath = snap['bgPath'] as String? ?? _scene.bgPath;
      _scene.greenBg = (snap['greenBg'] as bool?) ?? _scene.greenBg;
      _scene.bgScale = (snap['bgScale'] as num?)?.toDouble() ?? _scene.bgScale;
      _scene.bgDx = (snap['bgDx'] as num?)?.toDouble() ?? _scene.bgDx;
      _scene.bgDy = (snap['bgDy'] as num?)?.toDouble() ?? _scene.bgDy;
      _scene.bgBlur = (snap['bgBlur'] as num?)?.toDouble() ?? _scene.bgBlur;
      _audioPath = snap['audioPath'] as String? ?? _audioPath;
      _audioName = (snap['audioName'] as String?) ?? _audioName;

      final lRaw = snap['layers'] as List?;
      if (lRaw != null && lRaw.isNotEmpty) {
        _layers
          ..clear()
          ..addAll(lRaw.map((e) => StageLayerItem.fromJson(e as Map<String, dynamic>)));
        _selectedLayerIdx = ((snap['selectedLayerIdx'] as num?)?.toInt() ?? 0).clamp(0, _layers.length - 1);
      }

      List<TimelineClip> restoreClips(String key, List<TimelineClip> fallback) {
        final raw = snap[key] as List?;
        if (raw == null) return fallback;
        return raw.map((e) => TimelineClip.fromJson(e as Map<String, dynamic>)).toList();
      }

      _bgClips..clear()..addAll(restoreClips('bgClips', _bgClips));
      _charClips..clear()..addAll(restoreClips('charClips', _charClips));
      _audioClips..clear()..addAll(restoreClips('audioClips', _audioClips));

      final list = snap['chars'] as List?;
      if (list != null) {
        _chars
          ..clear()
          ..addAll(List.generate(list.length, (i) {
            final item = list[i] as Map<String, dynamic>;
            final sc = StudioCharacter((item['id'] as String?) ?? 'c${i + 1}', (item['name'] as String?) ?? 'Hero ${i + 1}');
            sc.applyJson(item);
            return sc;
          }));
        _selectedChar = ((snap['selectedChar'] as num?)?.toInt() ?? 0).clamp(0, _chars.length - 1);
      }
    });
    _toast('Undo applied');
  }

  void _ensureDraftSnapshot() {
    if (_draftKey == _selectedPartKey && _draftSlot != null) return;
    _draftKey = _selectedPartKey;
    _draftSlot = _slotByKey(_c, _selectedPartKey).clone();
  }

  void _autoMatchPart() {
    _ensureDraftSnapshot();
    _pushUndo();
    final s = _slotByKey(_c, _selectedPartKey);
    final sideBias = _c.viewPose == StudioViewPose.side ? 12.0 : 0.0;
    setState(() {
      switch (_selectedPartKey) {
        case 'head': s.dx = 0; s.dy = -68;
        case 'hairBack': s.dx = 0; s.dy = -74;
        case 'hairFront': s.dx = 0; s.dy = -84;
        case 'beard': s.dx = sideBias; s.dy = -46;
        case 'eyes':
        case 'eyesClosed': s.dx = sideBias; s.dy = -78;
        case 'body': s.dx = 0; s.dy = 10;
        case 'armL': s.dx = -34; s.dy = 14;
        case 'armR': s.dx = 34; s.dy = 14;
        case 'legL': s.dx = -20; s.dy = 82;
        case 'legR': s.dx = 24; s.dy = 82;
        case 'vehicle': s.dx = 0; s.dy = 64;
        default: s.dx = 0; s.dy = 0;
      }
      s.scaleX = 1.0;
      s.scaleY = 1.0;
      s.rotation = 0.0;
    });
    _toast('Auto Matched $_selectedPartKey');
  }

  void _resetPartImage() {
    _ensureDraftSnapshot();
    _pushUndo();
    setState(() {
      final s = _slotByKey(_c, _selectedPartKey);
      s.path = null;
      s.scaleX = 1.0;
      s.scaleY = 1.0;
      s.rotation = 0.0;
      _touchTool = TouchAdjustTool.none;
    });
    _toast('Reset $_selectedPartKey');
  }

  void _cancelPartEdit() {
    if (_draftSlot != null && _draftKey == _selectedPartKey) {
      setState(() {
        final s = _slotByKey(_c, _selectedPartKey);
        s.applyJson(_draftSlot!.toJson());
        _touchTool = TouchAdjustTool.none;
      });
      _toast('Cancelled edit');
    }
  }

  void _replyPartEdit() {
    _undo();
    _draftSlot = null;
    _draftKey = null;
  }

  void _applyPartEdit() {
    _draftSlot = _slotByKey(_c, _selectedPartKey).clone();
    _draftKey = _selectedPartKey;
    setState(() => _touchTool = TouchAdjustTool.none);
    _toast('Applied $_selectedPartKey');
  }

  void _moveLayer(int delta) {
    final target = _selectedLayerIdx + delta;
    if (target < 0 || target >= _layers.length) return;
    _pushUndo();
    setState(() {
      final item = _layers.removeAt(_selectedLayerIdx);
      _layers.insert(target, item);
      _selectedLayerIdx = target;
    });
  }

  Future<void> _addStageLayer(StageLayerType type, String preset, String title) async {
    final path = type == StageLayerType.object ? await _pickFile('image/*') : null;
    _pushUndo();
    setState(() {
      _layers.add(StageLayerItem(
        id: 'lyr_${DateTime.now().microsecondsSinceEpoch}',
        title: title,
        type: type,
        preset: preset,
        path: path,
        opacity: type == StageLayerType.overlay ? 0.5 : 1.0,
      ));
      _selectedLayerIdx = _layers.length - 1;
    });
    _toast('$title layer added');
  }

  List<TimelineClip> _clipsForTrack(String track) => switch (track) {
        'bg' => _bgClips,
        'audio' => _audioClips,
        _ => _charClips,
      };

  TimelineClip? _findClipAtSec(List<TimelineClip> clips, double sec) {
    for (final cl in clips) {
      if (sec >= cl.startSec && sec <= cl.endSec) return cl;
    }
    return null;
  }

  TimelineClip? _activeClip(String track) {
    final clips = _clipsForTrack(track);
    if (_selectedClipId != null) {
      for (final cl in clips) {
        if (cl.id == _selectedClipId) return cl;
      }
    }
    return _findClipAtSec(clips, _curSec) ?? (clips.isEmpty ? null : clips.first);
  }

  void _splitSelectedTrack() {
    final clips = _clipsForTrack(_activeTrack);
    final idx = clips.indexWhere((cl) => _curSec > cl.startSec + 0.2 && _curSec < cl.endSec - 0.2);
    if (idx == -1) {
      _toast('Move playhead inside a clip to split');
      return;
    }
    _pushUndo();
    final target = clips[idx];
    setState(() {
      final firstDur = _curSec - target.startSec;
      final secondDur = target.endSec - _curSec;
      target.durationSec = firstDur;
      final right = TimelineClip(
        id: '${_activeTrack}_${DateTime.now().microsecondsSinceEpoch}',
        title: '${target.title} (Cut)',
        startSec: _curSec,
        durationSec: secondDur,
        path: target.path,
        greenBg: target.greenBg,
        charId: target.charId,
        poseOverride: target.poseOverride,
        actionOverride: target.actionOverride,
      );
      clips.insert(idx + 1, right);
      _selectedClipId = right.id;
    });
    _toast('Clip split at ${_curSec.toStringAsFixed(1)}s');
  }

  void _deleteSelectedClip() {
    final clips = _clipsForTrack(_activeTrack);
    final clip = _activeClip(_activeTrack);
    if (clip == null) return;
    _pushUndo();
    setState(() {
      clips.removeWhere((c) => c.id == clip.id);
      if (clips.isEmpty) {
        clips.add(TimelineClip(id: '${_activeTrack}_empty_${DateTime.now().microsecondsSinceEpoch}', title: 'Empty', startSec: 0, durationSec: 10, greenBg: true));
      }
      _selectedClipId = clips.first.id;
    });
    _toast('Clip deleted');
  }

  Future<void> _replaceSelectedClip() async {
    final clip = _activeClip(_activeTrack);
    if (clip == null) return;
    if (_activeTrack == 'bg') {
      final path = await _pickFile('image/*');
      if (path == null) return;
      _pushUndo();
      setState(() {
        clip.path = path;
        clip.greenBg = false;
        clip.title = path.split('/').last;
        _scene.bgPath = path;
        _scene.greenBg = false;
      });
    } else if (_activeTrack == 'audio') {
      final path = await _pickFile('audio/*');
      if (path == null) return;
      _pushUndo();
      setState(() {
        clip.path = path;
        clip.title = path.split('/').last;
        _audioPath = path;
        _audioName = clip.title;
      });
    } else {
      _pushUndo();
      setState(() {
        clip.charId = _c.id;
        clip.title = '${_c.name} [${_c.viewPose.label}]';
        clip.poseOverride = _c.viewPose;
        clip.actionOverride = _c.action;
      });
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
    setState(() {
      final nc = TimelineClip(
        id: '${_activeTrack}_${DateTime.now().microsecondsSinceEpoch}',
        title: path != null ? path.split('/').last : '${_c.name} [${_c.viewPose.label}]',
        startSec: nextStart,
        durationSec: _activeTrack == 'audio' ? 12 : 10,
        path: path,
        charId: _activeTrack == 'char' ? _c.id : null,
        poseOverride: _activeTrack == 'char' ? _c.viewPose : null,
        actionOverride: _activeTrack == 'char' ? _c.action : null,
      );
      clips.add(nc);
      _selectedClipId = nc.id;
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

  Future<void> _attachPart(String key) async {
    final path = await _pickFile('image/*');
    if (path == null) return;
    _pushUndo();
    setState(() {
      _selectedPartKey = key;
      final s = _slotByKey(_c, key);
      s.path = path;
      s.visible = true;
      _draftKey = key;
      _draftSlot = s.clone();
      if (key == 'head') _c.poseHeadPaths[_c.viewPose.name] = path;
      if (key == 'body') _c.poseBodyPaths[_c.viewPose.name] = path;
      if (key == 'hairBack') _c.poseHairBackPaths[_c.viewPose.name] = path;
    });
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
        'layers': _layers.map((e) => e.toJson()).toList(),
        'namedRigs': _namedRigs,
        'bgClips': _bgClips.map((e) => e.toJson()).toList(),
        'charClips': _charClips.map((e) => e.toJson()).toList(),
        'audioClips': _audioClips.map((e) => e.toJson()).toList(),
      }));
      setState(() => _lastSaved = f.path);
      _toast('Rig, Layers & Timeline saved');
    } catch (e) {
      _toast('Save error: $e');
    }
  }

  Future<void> _saveAssembledRigToFolder() async {
    try {
      final dir = await _folderDir(StudioLibraryFolder.assembledRigs);
      final ts = DateTime.now().millisecondsSinceEpoch;
      final rigFile = File('${dir.path}/${_c.name.replaceAll(' ', '_')}_$ts.json');
      await rigFile.writeAsString(jsonEncode(_c.toJson()));
      await _snapshotPng();
      setState(() => _lastSaved = rigFile.path);
      _toast('Assembled rig saved to 07_Assembled_Rigs');
    } catch (e) {
      _toast('Assembled save error: $e');
    }
  }

  Future<void> _saveNamedRigDialog() async {
    final ctrl = TextEditingController(text: _c.name);
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Save Named Rig'),
        content: TextField(controller: ctrl),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              _namedRigs[name] = _c.toJson();
              await _saveRigJson();
              if (mounted) { Navigator.pop(context); setState(() {}); }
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
      if (!await f.exists()) { _toast('No saved rig found'); return; }
      _pushUndo();
      final data = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      if (data['namedRigs'] is Map) _namedRigs = Map<String, dynamic>.from(data['namedRigs'] as Map);
      final lRaw = data['layers'] as List?;
      if (lRaw != null && lRaw.isNotEmpty) {
        setState(() { _layers..clear()..addAll(lRaw.map((e) => StageLayerItem.fromJson(e as Map<String, dynamic>))); _selectedLayerIdx = 0; });
      }
      final list = data['characters'] as List?;
      if (list != null && list.isNotEmpty) {
        setState(() {
          _chars..clear()..addAll(List.generate(list.length, (i) {
            final item = list[i] as Map<String, dynamic>;
            return StudioCharacter((item['id'] as String?) ?? 'c${i + 1}', (item['name'] as String?) ?? 'Hero ${i + 1}')..applyJson(item);
          }));
          _selectedChar = 0;
        });
      }
    } catch (e) {
      _toast('Load error: $e');
    }
  }

  double _actionStep(ActionPreset a) => switch (a) {
        ActionPreset.run => 2.8, ActionPreset.walk || ActionPreset.pushCart || ActionPreset.animalwalk => 1.35,
        ActionPreset.cycle => 2.2, ActionPreset.bikeRide => 2.9, ActionPreset.carDrive => 3.6,
        ActionPreset.oxCart => 1.1, ActionPreset.birdFlap => 1.8, _ => 0.0,
      };

  void _stepPathAnimation(StudioCharacter c, int frame) {
    final mode = c.effectivePathMode;
    final step = _actionStep(c.action) * c.speed;
    if (mode == PathMoveMode.none || step <= 0 || !c.pathLoop) return;
    final dir = c.flipLR ? -1.0 : 1.0;
    switch (mode) {
      case PathMoveMode.none: break;
      case PathMoveMode.horizontal: c.x += step * dir; if (c.x > 165) c.x = -165; if (c.x < -165) c.x = 165; break;
      case PathMoveMode.vertical: c.y -= step * dir; if (c.y < -115) c.y = 115; if (c.y > 115) c.y = -115; break;
      case PathMoveMode.up: c.y -= step; if (c.y < -115) c.y = 115; break;
      case PathMoveMode.down: c.y += step; if (c.y > 115) c.y = -115; break;
      case PathMoveMode.diagonal: c.x += step * 0.85 * dir; c.y -= step * 0.45 * dir; if (c.x > 165 || c.y < -115) { c.x = -150; c.y = 95; } break;
      case PathMoveMode.circle: final a = frame * 0.045 * c.speed * dir; c.x = math.cos(a) * c.pathRadius; c.y = math.sin(a) * (c.pathRadius * 0.55); break;
      case PathMoveMode.waypoints:
        if (c.pathPoints.length >= 2) {
          final n = c.pathPoints.length; final p = (frame * 0.015 * c.speed) % n; final i0 = p.floor() % n; final i1 = (i0 + 1) % n; final f = p - p.floor();
          c.x = c.pathPoints[i0].dx + (c.pathPoints[i1].dx - c.pathPoints[i0].dx) * f;
          c.y = c.pathPoints[i0].dy + (c.pathPoints[i1].dy - c.pathPoints[i0].dy) * f;
        }
        break;
    }
  }

  Future<void> _syncAudioForSec(double sec) async {
    final path = _findClipAtSec(_audioClips, sec)?.path ?? _audioPath;
    if (path == null || path == _playingAudioPath) return;
    _playingAudioPath = path;
    try { await _channel.invokeMethod('playAudio', {'path': path, 'volume': _volume}); } catch (_) {}
  }

  void _startTimerLoop() {
    _timer?.cancel();
    _timer = Timer.periodic(Duration(milliseconds: (1000 / _fps).round().clamp(16, 100)), (_) async {
      setState(() {
        _frame++;
        if (_findClipAtSec(_charClips, _curSec) == null) return;
        for (final c in _chars) { _stepPathAnimation(c, _frame); }
      });
      await _syncAudioForSec(_curSec);
    });
  }

  Future<void> _togglePlay() async {
    if (_playing) {
      _timer?.cancel(); _playingAudioPath = null;
      try { await _channel.invokeMethod('pauseAudio'); } catch (_) {}
      setState(() => _playing = false); return;
    }
    await _syncAudioForSec(_curSec);
    setState(() => _playing = true);
    _startTimerLoop();
  }

  Future<void> _stopPlayback() async {
    _timer?.cancel();
    _playingAudioPath = null;
    try { await _channel.invokeMethod('pauseAudio'); } catch (_) {}
    setState(() {
      _playing = false;
      _frame = 0;
    });
  }

  void _stepFrame(int deltaFrames) {
    final maxFrames = _exportMinutes * 60 * _fps;
    setState(() {
      _frame = (_frame + deltaFrames).clamp(0, maxFrames);
    });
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
      _toast('PNG saved: $_lastSaved');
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
        setState(() { _frame++; for (final c in _chars) { _stepPathAnimation(c, _frame); } });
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
      _toast('MP4 exported ($total frames)');
    } catch (e) { _toast('MP4 error: $e'); } finally { setState(() { _rendering = false; _playing = false; }); }
  }

  String _fmtSec(int sec) => '${(sec ~/ 60).toString().padLeft(2, '0')}:${(sec % 60).toString().padLeft(2, '0')}';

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
    final blink = c.forceBlink || (c.autoBlink && (_frame % c.blinkIntervalFrames.clamp(20, 300) < 6));
    final totalSec = (_exportMinutes * 60).toDouble();
    final curSec = _curSec.clamp(0.0, totalSec);
    final activeBg = _findClipAtSec(_bgClips, curSec);
    final activeCharClip = _findClipAtSec(_charClips, curSec);

    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          CustomPaint(size: const Size(28, 28), painter: _ToonStudioLogoPainter()),
          const SizedBox(width: 8),
          const Flexible(child: Text('My Toon Studio', overflow: TextOverflow.ellipsis)),
        ]),
        actions: [
          IconButton(onPressed: _undoStack.isEmpty ? null : _undo, icon: const Icon(Icons.undo)),
          IconButton(onPressed: _saveNamedRigDialog, icon: const Icon(Icons.bookmark_add)),
          IconButton(onPressed: _saveRigJson, icon: const Icon(Icons.save)),
          IconButton(onPressed: _loadRigJson, icon: const Icon(Icons.folder_open)),
          IconButton(onPressed: _snapshotPng, icon: const Icon(Icons.photo_library)),
        ],
      ),
      body: Column(children: [
        SizedBox(
          height: 32,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
            for (int i = 0; i < _chars.length; i++)
              Padding(padding: const EdgeInsets.only(right: 4), child: ChoiceChip(visualDensity: VisualDensity.compact, label: Text(_chars[i].name, style: const TextStyle(fontSize: 10)), selected: _selectedChar == i, onSelected: (_) => setState(() => _selectedChar = i))),
            ActionChip(visualDensity: VisualDensity.compact, label: const Text('+ Puppet', style: TextStyle(fontSize: 10)), onPressed: () { _pushUndo(); setState(() { _chars.add(StudioCharacter('c${_chars.length + 1}', 'Puppet ${_chars.length + 1}', modelType: IndianCharacterModelType.cutoutPuppet2D)..x = 55); _selectedChar = _chars.length - 1; }); }),
            const SizedBox(width: 4),
            ActionChip(visualDensity: VisualDensity.compact, label: const Text('+ Cartoon', style: TextStyle(fontSize: 10)), onPressed: () { _pushUndo(); setState(() { _chars.add(StudioCharacter('c${_chars.length + 1}', 'Cartoon ${_chars.length + 1}', modelType: IndianCharacterModelType.cartoonCharacter2D)..x = -55); _selectedChar = _chars.length - 1; }); }),
            const SizedBox(width: 8),
            ActionChip(visualDensity: VisualDensity.compact, label: Text('Zoom ${_camZoom.toStringAsFixed(1)}x', style: const TextStyle(fontSize: 10)), onPressed: () => setState(() { _camZoom = 1.0; _camPan = Offset.zero; })),
          ]),
        ),
        SizedBox(
          height: 36,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
            for (final tab in StudioTab.values)
              Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: ChoiceChip(label: Text(tab.name), selected: _tab == tab, onSelected: (_) => setState(() => _tab = tab))),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: RepaintBoundary(
              key: _stageKey,
              child: Container(
                clipBehavior: Clip.hardEdge,
                decoration: BoxDecoration(color: (activeBg?.greenBg ?? _scene.greenBg) ? const Color(0xFF00B140) : const Color(0xFF1E293B), borderRadius: BorderRadius.circular(12)),
                child: Transform.translate(
                  offset: _camPan,
                  child: Transform.scale(
                    scale: _camZoom,
                    child: Stack(alignment: Alignment.center, children: [
                      for (int li = 0; li < _layers.length; li++) _buildStageLayer(li, _layers[li], activeBg, activeCharClip, t, blink, talkOpen),
                      if (_showPathOverlay && c.effectivePathMode == PathMoveMode.waypoints && c.pathPoints.length >= 2)
                        IgnorePointer(child: CustomPaint(size: Size.infinite, painter: _PathOverlayPainter(c.pathPoints))),
                      Positioned(left: 8, top: 6, child: Text('${c.name} | ${c.modelType == IndianCharacterModelType.cutoutPuppet2D ? "Puppet" : "Cartoon"} | ${c.viewPose.label} | ${c.action.name} | ${_fmtSec(curSec.floor())}/${_fmtSec(totalSec.floor())}', style: const TextStyle(fontSize: 10, shadows: [Shadow(blurRadius: 4, color: Colors.black)]))),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
        _buildTouchAdjustStrip(),
        _buildClipToolbar(),
        _buildDraggableTimeline(totalSec, curSec),
        Expanded(flex: 4, child: SingleChildScrollView(padding: const EdgeInsets.symmetric(horizontal: 12), child: _buildTabPanel())),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: Row(children: [
            IconButton(tooltip: 'Previous Frame', onPressed: _rendering ? null : () => _stepFrame(-_fps), icon: const Icon(Icons.skip_previous)),
            Expanded(child: FilledButton.icon(onPressed: _rendering ? null : _togglePlay, icon: Icon(_playing ? Icons.pause : Icons.play_arrow), label: Text(_rendering ? 'Exporting MP4...' : (_playing ? 'Pause' : 'Play')))),
            const SizedBox(width: 6),
            OutlinedButton.icon(onPressed: _rendering ? null : _stopPlayback, icon: const Icon(Icons.stop, size: 18), label: const Text('Stop')),
            IconButton(tooltip: 'Next Frame', onPressed: _rendering ? null : () => _stepFrame(_fps), icon: const Icon(Icons.skip_next)),
          ]),
        ),
      ]),
    );
  }

  Widget _buildTouchAdjustStrip() {
    final slot = _slotByKey(_c, _selectedPartKey);
    return SizedBox(
      height: 36,
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
        ActionChip(visualDensity: VisualDensity.compact, avatar: const Icon(Icons.auto_fix_high, size: 14), label: const Text('Auto Match', style: TextStyle(fontSize: 10)), onPressed: _autoMatchPart),
        const SizedBox(width: 4),
        ChoiceChip(visualDensity: VisualDensity.compact, label: const Text('Scale', style: TextStyle(fontSize: 10)), selected: _touchTool == TouchAdjustTool.scale, onSelected: (_) { _ensureDraftSnapshot(); setState(() => _touchTool = _touchTool == TouchAdjustTool.scale ? TouchAdjustTool.none : TouchAdjustTool.scale); }),
        const SizedBox(width: 4),
        ChoiceChip(visualDensity: VisualDensity.compact, label: const Text('Stretch', style: TextStyle(fontSize: 10)), selected: _touchTool == TouchAdjustTool.stretch, onSelected: (_) { _ensureDraftSnapshot(); setState(() => _touchTool = _touchTool == TouchAdjustTool.stretch ? TouchAdjustTool.none : TouchAdjustTool.stretch); }),
        const SizedBox(width: 4),
        ActionChip(visualDensity: VisualDensity.compact, label: const Text('Reset Img', style: TextStyle(fontSize: 10)), onPressed: _resetPartImage),
        const SizedBox(width: 4),
        ActionChip(visualDensity: VisualDensity.compact, label: const Text('Cancel', style: TextStyle(fontSize: 10)), onPressed: _cancelPartEdit),
        const SizedBox(width: 4),
        ActionChip(visualDensity: VisualDensity.compact, label: const Text('Reply', style: TextStyle(fontSize: 10)), onPressed: _replyPartEdit),
        const SizedBox(width: 4),
        ActionChip(visualDensity: VisualDensity.compact, backgroundColor: Colors.amber.shade800.withOpacity(0.45), label: Text('Apply (${slot.scaleX.toStringAsFixed(1)}x)', style: const TextStyle(fontSize: 10)), onPressed: _applyPartEdit),
      ]),
    );
  }

  Widget _buildStageLayer(int li, StageLayerItem lyr, TimelineClip? activeBg, TimelineClip? activeCharClip, double t, bool blink, bool talkOpen) {
    if (!lyr.visible) return const SizedBox.shrink();
    final bgPath = activeBg?.path ?? _scene.bgPath;
    final greenBg = activeBg?.greenBg ?? _scene.greenBg;
    return switch (lyr.type) {
      StageLayerType.bg => activeBg == null ? const SizedBox.shrink() : ImageFiltered(
          imageFilter: ui.ImageFilter.blur(sigmaX: _scene.bgBlur + lyr.blur, sigmaY: _scene.bgBlur + lyr.blur),
          child: Transform.translate(offset: Offset(_scene.bgDx + lyr.dx, _scene.bgDy + lyr.dy), child: Transform.scale(scale: _scene.bgScale * lyr.scale, child: !greenBg && bgPath != null ? Image.file(File(bgPath), fit: BoxFit.cover, width: double.infinity, height: double.infinity) : const SizedBox.expand())),
        ),
      StageLayerType.character => activeCharClip == null ? const SizedBox.shrink() : Stack(alignment: Alignment.center, children: [for (int i = 0; i < _chars.length; i++) _draggableCharLayer(i, _chars[i], t, blink, talkOpen)]),
      StageLayerType.object => GestureDetector(
          onTap: () => setState(() => _selectedLayerIdx = li),
          onPanStart: (_) { _pushUndo(); setState(() => _selectedLayerIdx = li); },
          onPanUpdate: (d) => setState(() { lyr.dx = (lyr.dx + d.delta.dx).clamp(-220, 220); lyr.dy = (lyr.dy + d.delta.dy).clamp(-140, 140); }),
          child: Opacity(opacity: lyr.opacity.clamp(0.05, 1.0), child: Transform.translate(offset: Offset(lyr.dx, lyr.dy), child: Transform.scale(scale: lyr.scale, child: lyr.path != null ? Image.file(File(lyr.path!), width: 120, height: 120, fit: BoxFit.contain) : Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: lyr.preset == 'gate' ? Colors.brown.withOpacity(0.75) : Colors.green.shade800.withOpacity(0.75), borderRadius: BorderRadius.circular(8), border: Border.all(color: _selectedLayerIdx == li ? Colors.amberAccent : Colors.white54)), child: Text(lyr.title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)))))),
        ),
      StageLayerType.looper => IgnorePointer(child: Opacity(opacity: lyr.opacity.clamp(0.05, 1.0), child: Transform.translate(offset: Offset(lyr.dx + math.sin(_frame * 0.05) * 90, lyr.dy - 55 + math.cos(_frame * 0.1) * 10), child: Text(lyr.preset == 'birds' ? '🕊️  🕊️' : '🍃  🍃', style: const TextStyle(fontSize: 18))))),
      StageLayerType.overlay => IgnorePointer(child: Opacity(opacity: lyr.opacity.clamp(0.0, 0.85), child: CustomPaint(size: Size.infinite, painter: _OverlayEffectPainter(frame: _frame, preset: lyr.preset)))),
      StageLayerType.vfx => IgnorePointer(child: Container(decoration: BoxDecoration(gradient: RadialGradient(colors: [Colors.transparent, (lyr.preset == 'vignette' ? Colors.black : Colors.amberAccent).withOpacity(lyr.opacity.clamp(0.0, 0.5))], radius: 0.95)))),
      StageLayerType.transition => IgnorePointer(child: Container(color: Colors.black.withOpacity(((math.sin(_frame * 0.04) + 1) * 0.5 * lyr.opacity).clamp(0.0, 0.9)))),
    };
  }

  Widget _draggableCharLayer(int idx, StudioCharacter ch, double t, bool blink, bool talkOpen) {
    final isSelected = _selectedChar == idx;
    return GestureDetector(
      onTap: () => setState(() => _selectedChar = idx),
      onPanStart: (_) {
        _pushUndo();
        setState(() => _selectedChar = idx);
        if (isSelected && _touchTool != TouchAdjustTool.none) _ensureDraftSnapshot();
      },
      onPanUpdate: (d) => setState(() {
        if (isSelected && _touchTool == TouchAdjustTool.scale) {
          final s = _slotByKey(ch, _selectedPartKey);
          final delta = (d.delta.dx + d.delta.dy) * 0.01;
          s.scaleX = (s.scaleX + delta).clamp(0.25, 2.8);
          s.scaleY = (s.scaleY + delta).clamp(0.25, 2.8);
          return;
        }
        if (isSelected && _touchTool == TouchAdjustTool.stretch) {
          final s = _slotByKey(ch, _selectedPartKey);
          s.scaleX = (s.scaleX + d.delta.dx * 0.012).clamp(0.25, 2.8);
          s.scaleY = (s.scaleY - d.delta.dy * 0.012).clamp(0.25, 2.8);
          return;
        }
        ch.x = (ch.x + d.delta.dx).clamp(-220, 220);
        ch.y = (ch.y + d.delta.dy).clamp(-140, 140);
        if (ch.effectivePathMode == PathMoveMode.waypoints && ch.pathPoints.isNotEmpty) ch.pathPoints[ch.pathPoints.length - 1] = Offset(ch.x, ch.y);
      }),
      child: Stack(alignment: Alignment.center, children: [
        if (isSelected && ch.pathGhostEnabled) Opacity(opacity: 0.35, child: Transform.translate(offset: const Offset(36, -14), child: _drawChar(ch, idx, t, blink, talkOpen))),
        ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: ch.charBlur, sigmaY: ch.charBlur), child: _drawChar(ch, idx, t, blink, talkOpen)),
      ]),
    );
  }

  Widget _buildClipToolbar() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Row(children: [
          for (final tr in [('bg', 'BG'), ('char', 'Char'), ('audio', 'Audio')])
            Padding(padding: const EdgeInsets.only(right: 4), child: ChoiceChip(visualDensity: VisualDensity.compact, label: Text(tr.$2, style: const TextStyle(fontSize: 10)), selected: _activeTrack == tr.$1, onSelected: (_) => setState(() => _activeTrack = tr.$1))),
          const Spacer(),
          IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.add_box_outlined, size: 18), onPressed: _addNextClip),
          IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.content_cut, size: 18), onPressed: _splitSelectedTrack),
          IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.swap_horiz, size: 18), onPressed: _replaceSelectedClip),
          IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.delete_outline, size: 18), onPressed: _deleteSelectedClip),
        ]),
      );

  Widget _buildDraggableTimeline(double totalSec, double curSec) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(color: const Color(0xFF111827), borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white12)),
        child: LayoutBuilder(builder: (context, box) {
          final trackW = math.max(120.0, box.maxWidth - 52);
          final maxSec = math.max(20.0, totalSec);
          final playheadX = ((curSec / maxSec).clamp(0.0, 1.0)) * trackW;
          return GestureDetector(
            onHorizontalDragUpdate: (d) => setState(() => _frame = (((playheadX + d.delta.dx).clamp(0.0, trackW) / trackW) * maxSec * _fps).round()),
            child: Stack(children: [
              Column(children: [
                _multiClipTrackRow('BG', 'bg', Colors.teal, _bgClips, maxSec, trackW),
                const SizedBox(height: 3),
                _multiClipTrackRow('Char', 'char', Colors.orange, _charClips, maxSec, trackW),
                const SizedBox(height: 3),
                _multiClipTrackRow('Audio', 'audio', Colors.blueAccent, _audioClips, maxSec, trackW),
              ]),
              Positioned(left: 52 + playheadX, top: 0, bottom: 0, child: Container(width: 2, color: Colors.redAccent)),
            ]),
          );
        }),
      );

  Widget _multiClipTrackRow(String label, String trackKey, Color color, List<TimelineClip> clips, double maxSec, double trackW) => Row(children: [
        GestureDetector(onTap: () => setState(() => _activeTrack = trackKey), child: SizedBox(width: 52, child: Text(label, style: TextStyle(fontSize: 10, fontWeight: _activeTrack == trackKey ? FontWeight.bold : FontWeight.normal, color: _activeTrack == trackKey ? Colors.amberAccent : Colors.white70)))),
        Expanded(
          child: SizedBox(
            height: 22,
            child: Stack(children: [
              for (final cl in clips)
                Positioned(
                  left: ((cl.startSec / maxSec).clamp(0.0, 0.92)) * trackW,
                  width: ((cl.durationSec / maxSec) * trackW).clamp(32.0, trackW),
                  top: 0, bottom: 0,
                  child: GestureDetector(
                    onTap: () => setState(() { _activeTrack = trackKey; _selectedClipId = cl.id; }),
                    onHorizontalDragStart: (_) { _pushUndo(); _activeTrack = trackKey; _selectedClipId = cl.id; },
                    onHorizontalDragUpdate: (d) => setState(() => cl.startSec = (cl.startSec + (d.delta.dx / trackW) * maxSec).clamp(0.0, maxSec - 1)),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(color: color.withOpacity(_selectedClipId == cl.id ? 0.55 : 0.30), border: Border.all(color: _selectedClipId == cl.id ? Colors.amberAccent : color), borderRadius: BorderRadius.circular(4)),
                      alignment: Alignment.centerLeft,
                      child: Row(children: [
                        Expanded(child: Text(cl.title, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9))),
                        GestureDetector(onHorizontalDragStart: (_) => _pushUndo(), onHorizontalDragUpdate: (d) => setState(() => cl.durationSec = (cl.durationSec + (d.delta.dx / trackW) * maxSec).clamp(0.8, maxSec)), child: const Icon(Icons.drag_handle, size: 12, color: Colors.white70)),
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ]);
  Widget _buildTabPanel() {
    final c = _c;
    final slot = _slotByKey(c, _selectedPartKey);
    return switch (_tab) {
      StudioTab.parts => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 6, runSpacing: 4, children: [for (final k in ['hairBack', 'head', 'hairFront', 'beard', 'eyes', 'eyesClosed', 'body', 'armL', 'armR', 'legL', 'legR', 'vehicle', 'propR', 'propL', 'propMouth']) ChoiceChip(label: Text(k), selected: _selectedPartKey == k, onSelected: (_) => setState(() => _selectedPartKey = k))]),
        const SizedBox(height: 6),
        Wrap(spacing: 6, children: [FilledButton.icon(onPressed: () => _attachPart(_selectedPartKey), icon: const Icon(Icons.add_photo_alternate), label: Text('PNG: $_selectedPartKey')), FilterChip(label: const Text('Visible'), selected: slot.visible, onSelected: (v) { _pushUndo(); setState(() => slot.visible = v); }), ActionChip(label: const Text('Save Rig'), onPressed: _saveNamedRigDialog)]),
        _slider('Part X', slot.dx, -160, 160, (v) => slot.dx = v), _slider('Part Y', slot.dy, -160, 160, (v) => slot.dy = v),
        _slider('Scale X', slot.scaleX, 0.25, 2.8, (v) => slot.scaleX = v), _slider('Scale Y', slot.scaleY, 0.25, 2.8, (v) => slot.scaleY = v),
        _slider('Blur', slot.blur, 0, 20, (v) => slot.blur = v),
      ]),
      StudioTab.characters => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Model Type:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
        Wrap(spacing: 6, children: [for (final m in IndianCharacterModelType.values) ChoiceChip(label: Text(m.label), selected: c.modelType == m, onSelected: (_) { _pushUndo(); setState(() => c.modelType = m); })]),
        const SizedBox(height: 6),
        const Text('5 View Poses:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
        Wrap(spacing: 5, runSpacing: 4, children: [for (final p in StudioViewPose.values) ChoiceChip(label: Text(p.label), selected: c.viewPose == p, onSelected: (_) { _pushUndo(); setState(() { c.viewPose = p; if (p == StudioViewPose.side) c.flipLR = false; if (c.poseHeadPaths[p.name] != null) c.head.path = c.poseHeadPaths[p.name]; if (c.poseBodyPaths[p.name] != null) c.body.path = c.poseBodyPaths[p.name]; if (c.poseHairBackPaths[p.name] != null) c.hairBack.path = c.poseHairBackPaths[p.name]; }); })]),
        SwitchListTile(dense: true, title: const Text('Path Ghost Preview'), value: c.pathGhostEnabled, onChanged: (v) { _pushUndo(); setState(() => c.pathGhostEnabled = v); }),
        SwitchListTile(dense: true, title: const Text('Auto Path by View Pose'), value: c.autoPoseDirection, onChanged: (v) { _pushUndo(); setState(() => c.autoPoseDirection = v); }),
        Wrap(spacing: 6, children: [for (final g in ['Male', 'Female', 'Animal', 'Bird']) ChoiceChip(label: Text(g), selected: c.gender == g, onSelected: (_) { _pushUndo(); setState(() { c.gender = g; if (g == 'Female') c.beard.visible = false; }); })]),
        Wrap(spacing: 6, children: [ActionChip(label: Text('Open Eyes PNG${c.eyes.path != null ? " ✓" : ""}'), onPressed: () => _attachPart('eyes')), ActionChip(label: Text('Blink/Closed PNG${c.eyesClosed.path != null ? " ✓" : ""}'), onPressed: () => _attachPart('eyesClosed'))]),
        SwitchListTile(dense: true, title: const Text('Auto Eye Blink'), value: c.autoBlink, onChanged: (v) { _pushUndo(); setState(() => c.autoBlink = v); }),
        SwitchListTile(dense: true, title: const Text('Test Blink (Closed Eye)'), value: c.forceBlink, onChanged: (v) { _pushUndo(); setState(() => c.forceBlink = v); }),
        _slider('Blink Gap', c.blinkIntervalFrames.toDouble(), 25, 240, (v) => c.blinkIntervalFrames = v.round()),
        SwitchListTile(dense: true, title: const Text('Beard (দাঁড়ি)'), value: c.beard.visible, onChanged: (v) { _pushUndo(); setState(() => c.beard.visible = v); }),
        SwitchListTile(dense: true, title: const Text('Lip-Sync / Talk'), value: c.lipSync, onChanged: (v) { _pushUndo(); setState(() => c.lipSync = v); }),
        SwitchListTile(dense: true, title: const Text('Flip L/R'), value: c.flipLR, onChanged: (v) { _pushUndo(); setState(() => c.flipLR = v); }),
        Wrap(spacing: 4, runSpacing: 4, children: [for (final e in Emotion.values) ChoiceChip(label: Text(e.name), selected: c.emotion == e, onSelected: (_) { _pushUndo(); setState(() => c.emotion = e); })]),
        Wrap(spacing: 4, children: [for (int i = 0; i < 8; i++) ActionChip(label: Text('M${i + 1}${c.mouths[i].path != null ? " ✓" : ""}'), onPressed: () => _attachPart('mouth_$i'))]),
        Wrap(spacing: 4, children: [for (int i = 0; i < 8; i++) ActionChip(label: Text('B${i + 1}${c.brows[i].path != null ? " ✓" : ""}'), onPressed: () => _attachPart('brow_$i'))]),
      ]),
      StudioTab.library => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Separate Folders:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
        Wrap(spacing: 5, runSpacing: 4, children: [for (final f in StudioLibraryFolder.values) ChoiceChip(label: Text(f.label), selected: _activeFolder == f, onSelected: (_) => setState(() => _activeFolder = f))]),
        Text('Active Folder: ToonStudio_Library/${_activeFolder.folderName}', style: const TextStyle(fontSize: 11, color: Colors.amberAccent)),
        const SizedBox(height: 6),
        const Text('Path Animation:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
        Wrap(spacing: 5, runSpacing: 4, children: [for (final m in PathMoveMode.values) ChoiceChip(label: Text(m.label), selected: c.pathMode == m, onSelected: (_) { _pushUndo(); setState(() { c.autoPoseDirection = false; c.pathMode = m; }); })]),
        _slider('Circle R', c.pathRadius, 15, 130, (v) => c.pathRadius = v),
        Wrap(spacing: 6, children: [ActionChip(label: const Text('+ Waypoint'), onPressed: () { _pushUndo(); setState(() => c.pathPoints.add(Offset(c.x, c.y))); }), ActionChip(label: const Text('Reset Path'), onPressed: () { _pushUndo(); setState(() { c.x = 0; c.y = 0; c.pathPoints..clear()..addAll([const Offset(-110, 20), const Offset(0, -25), const Offset(110, 20)]); }); }), FilterChip(label: const Text('Loop Path'), selected: c.pathLoop, onSelected: (v) { _pushUndo(); setState(() => c.pathLoop = v); })]),
        const Text('Animation Category:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
        Wrap(spacing: 5, children: [for (final cat in ActionCategory.values) ChoiceChip(label: Text(cat.name), selected: _actionCat == cat, onSelected: (_) => setState(() => _actionCat = cat))]),
        Wrap(spacing: 5, runSpacing: 4, children: [for (final a in (_actionCat == ActionCategory.all ? ActionPreset.values : ActionPreset.values.where((x) => x.category == _actionCat))) ChoiceChip(label: Text(a.name), selected: c.action == a, onSelected: (_) { _pushUndo(); setState(() { c.action = a; if (a == ActionPreset.carDrive || a == ActionPreset.bikeRide || a == ActionPreset.cycle || a == ActionPreset.oxCart || a == ActionPreset.pushCart) c.vehicle.visible = true; }); })]),
        Wrap(spacing: 6, children: [ActionChip(label: const Text('R-Prop'), onPressed: () => _attachPart('propR')), ActionChip(label: const Text('L-Prop'), onPressed: () => _attachPart('propL')), ActionChip(label: const Text('Mouth Note/Bird'), onPressed: () => _attachPart('propMouth')), ActionChip(label: const Text('Car/Bike/Cart'), onPressed: () => _attachPart('vehicle'))]),
        if (_namedRigs.isNotEmpty) Wrap(spacing: 6, children: _namedRigs.keys.map((k) => ActionChip(label: Text('Load: $k'), onPressed: () { _pushUndo(); setState(() => c.applyJson(Map<String, dynamic>.from(_namedRigs[k] as Map))); })).toList()),
      ]),
      StudioTab.layers => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 5, runSpacing: 4, children: [
          ActionChip(label: const Text('+ Object PNG'), onPressed: () => _addStageLayer(StageLayerType.object, 'prop', 'Object')),
          ActionChip(label: const Text('+ Gate'), onPressed: () => _addStageLayer(StageLayerType.object, 'gate', 'Gate')),
          ActionChip(label: const Text('+ Tree'), onPressed: () => _addStageLayer(StageLayerType.object, 'tree', 'Tree')),
          ActionChip(label: const Text('+ Birds Loop'), onPressed: () => _addStageLayer(StageLayerType.looper, 'birds', 'Birds Loop')),
          ActionChip(label: const Text('+ Rain Overlay'), onPressed: () => _addStageLayer(StageLayerType.overlay, 'rain', 'Rain Overlay')),
          ActionChip(label: const Text('+ Vignette VFX'), onPressed: () => _addStageLayer(StageLayerType.vfx, 'vignette', 'Vignette VFX')),
          ActionChip(label: const Text('+ Fade Tr'), onPressed: () => _addStageLayer(StageLayerType.transition, 'fade', 'Fade Transition')),
        ]),
        Row(children: [
          IconButton(onPressed: () => _moveLayer(-1), icon: const Icon(Icons.arrow_upward)),
          IconButton(onPressed: () => _moveLayer(1), icon: const Icon(Icons.arrow_downward)),
          const SizedBox(width: 6),
          Expanded(child: Text('Selected: ${_activeLayer.title} (${_activeLayer.type.label})', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold))),
        ]),
        for (int i = _layers.length - 1; i >= 0; i--)
          ListTile(dense: true, selected: _selectedLayerIdx == i, leading: Icon(_layers[i].visible ? Icons.visibility : Icons.visibility_off, size: 18), title: Text('${i + 1}. ${_layers[i].title}', style: const TextStyle(fontSize: 12)), subtitle: Text(_layers[i].type.label, style: const TextStyle(fontSize: 10)), onTap: () => setState(() => _selectedLayerIdx = i), trailing: IconButton(icon: const Icon(Icons.toggle_on, size: 20), onPressed: () { _pushUndo(); setState(() => _layers[i].visible = !_layers[i].visible); })),
        _slider('Layer X', _activeLayer.dx, -220, 220, (v) => _activeLayer.dx = v), _slider('Layer Y', _activeLayer.dy, -140, 140, (v) => _activeLayer.dy = v),
        _slider('Layer Scale', _activeLayer.scale, 0.3, 2.5, (v) => _activeLayer.scale = v), _slider('Layer Opacity', _activeLayer.opacity, 0.0, 1.0, (v) => _activeLayer.opacity = v),
      ]),
      StudioTab.scenes => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SwitchListTile(dense: true, title: const Text('Green BG (Chroma Key)'), value: _scene.greenBg, onChanged: (v) { _pushUndo(); setState(() { _scene.greenBg = v; final cl = _activeClip('bg'); if (cl != null) cl.greenBg = v; }); }),
        FilledButton.icon(onPressed: () async { final p = await _pickFile('image/*'); if (p != null) { _pushUndo(); setState(() { _scene.bgPath = p; _scene.greenBg = false; final cl = _activeClip('bg'); if (cl != null) { cl.path = p; cl.greenBg = false; cl.title = p.split('/').last; } }); } }, icon: const Icon(Icons.image), label: const Text('Attach / Replace BG PNG')),
        _slider('BG Scale', _scene.bgScale, 0.5, 2.5, (v) => _scene.bgScale = v), _slider('BG Blur', _scene.bgBlur, 0, 14, (v) => _scene.bgBlur = v),
        _slider('BG X', _scene.bgDx, -180, 180, (v) => _scene.bgDx = v), _slider('BG Y', _scene.bgDy, -120, 120, (v) => _scene.bgDy = v),
      ]),
      StudioTab.properties => Column(children: [
        _slider('Cam Zoom', _camZoom, 0.7, 2.5, (v) => _camZoom = v), _slider('Cam X', _camPan.dx, -160, 160, (v) => _camPan = Offset(v, _camPan.dy)), _slider('Cam Y', _camPan.dy, -100, 100, (v) => _camPan = Offset(_camPan.dx, v)),
        _slider('Pos X', c.x, -220, 220, (v) => c.x = v), _slider('Pos Y', c.y, -140, 140, (v) => c.y = v), _slider('Scale X', c.scaleX, 0.3, 2.5, (v) => c.scaleX = v), _slider('Scale Y', c.scaleY, 0.3, 2.5, (v) => c.scaleY = v),
        _slider('Rotation', c.rotation, -180, 180, (v) => c.rotation = v), _slider('Opacity', c.opacity, 0.1, 1.0, (v) => c.opacity = v), _slider('Char Blur', c.charBlur, 0, 14, (v) => c.charBlur = v), _slider('Part Blur', slot.blur, 0, 20, (v) => slot.blur = v), _slider('Speed', c.speed, 0.3, 3.0, (v) => c.speed = v),
      ]),
      StudioTab.audio => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FilledButton.icon(onPressed: () async { final p = await _pickFile('audio/*'); if (p != null) { _pushUndo(); setState(() { _audioPath = p; _audioName = p.split('/').last; final cl = _activeClip('audio'); if (cl != null) { cl.path = p; cl.title = _audioName; } }); } }, icon: const Icon(Icons.audiotrack), label: const Text('Pick / Replace Audio')),
        _slider('Volume', _volume, 0, 1, (v) async { _volume = v; try { await _channel.invokeMethod('setVolume', {'volume': v}); } catch (_) {} }),
      ]),
      StudioTab.timeline => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Frame: $_frame / ${_exportMinutes * 60 * _fps}'),
        _slider('Scrub frame', _frame.toDouble(), 0, 1800, (v) => _frame = v.round()),
        Wrap(spacing: 6, children: [FilledButton.icon(onPressed: _addNextClip, icon: const Icon(Icons.add), label: const Text('Add Clip')), OutlinedButton.icon(onPressed: _splitSelectedTrack, icon: const Icon(Icons.content_cut), label: const Text('Split')), OutlinedButton.icon(onPressed: _replaceSelectedClip, icon: const Icon(Icons.swap_horiz), label: const Text('Replace')), OutlinedButton.icon(onPressed: _deleteSelectedClip, icon: const Icon(Icons.delete_outline), label: const Text('Delete'))]),
      ]),
      StudioTab.exportTab => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 6, children: [for (final m in [1, 5, 10, 20]) ChoiceChip(label: Text('${m}m'), selected: _exportMinutes == m, onSelected: (_) => setState(() => _exportMinutes = m))]),
        const SizedBox(height: 8),
        Wrap(spacing: 6, children: [FilledButton.icon(onPressed: _rendering ? null : _exportMp4, icon: const Icon(Icons.movie), label: Text(_rendering ? 'Exporting...' : 'MP4')), OutlinedButton.icon(onPressed: _snapshotPng, icon: const Icon(Icons.image), label: const Text('PNG')), OutlinedButton.icon(onPressed: _saveAssembledRigToFolder, icon: const Icon(Icons.folder_special), label: const Text('Save Assembled')), OutlinedButton.icon(onPressed: _saveNamedRigDialog, icon: const Icon(Icons.bookmark_add), label: const Text('Save Named')), OutlinedButton.icon(onPressed: _saveRigJson, icon: const Icon(Icons.save), label: const Text('Save Rig')), OutlinedButton.icon(onPressed: _loadRigJson, icon: const Icon(Icons.folder_open), label: const Text('Load Rig'))]),
        if (_lastSaved.isNotEmpty) Text('Saved: $_lastSaved', style: const TextStyle(fontSize: 11)),
      ]),
    };
  }

  Widget _slider(String label, double val, double min, double max, void Function(double) onSet) => Row(children: [
        SizedBox(width: 86, child: Text('$label: ${val.toStringAsFixed(1)}', style: const TextStyle(fontSize: 11))),
        Expanded(child: Slider(value: val.clamp(min, max), min: min, max: max, onChangeStart: (_) => _pushUndo(), onChanged: (v) => setState(() => onSet(v)))),
      ]);

  Widget _drawChar(StudioCharacter c, int idx, double t, bool blink, bool talkOpen) {
    final pulse = math.sin(t * 2.4);
    double bob = pulse * 1.5, armLA = 0, armRA = 0, armLSX = 0, armLSY = 0, armRSX = 0, armRSY = 0, headTilt = 0, bodyRot = 0;
    switch (c.action) {
      case ActionPreset.walk || ActionPreset.run || ActionPreset.pushCart: bob = pulse * 5; armLA = -pulse * 0.48; armRA = pulse * 0.48; break;
      case ActionPreset.birdFlap: bob = math.sin(t * 3.5) * 10; armLA = -0.5 - pulse * 0.6; armRA = 0.5 + pulse * 0.6; break;
      case ActionPreset.eat || ActionPreset.drinkTea: headTilt = (pulse * 0.08).abs(); armRSX = -16; armRSY = -42 - (pulse.abs() * 14); armRA = -1.15 - (pulse.abs() * 0.35); break;
      case ActionPreset.phoneCall: armRSX = -12; armRSY = -48; armRA = -1.35; headTilt = 0.06; break;
      case ActionPreset.digHoe || ActionPreset.cutGrass: armLA = -0.6 + pulse * 0.55; armRA = -0.45 + pulse * 0.55; bodyRot = pulse * 0.08; break;
      case ActionPreset.sleep: bodyRot = -1.25; bob = 28; break;
      default: break;
    }
    final mouth = c.activeMouth(talkOpen);
    final brow = c.activeBrow();
    final eyeSlot = blink && c.eyesClosed.path != null ? c.eyesClosed : c.eyes;
    final sideOffset = c.viewPose == StudioViewPose.side ? 12.0 : ((c.viewPose == StudioViewPose.threeQuarterFront || c.viewPose == StudioViewPose.threeQuarterBack) ? 6.0 : 0.0);
    final isCartoon = c.modelType == IndianCharacterModelType.cartoonCharacter2D;

    return Opacity(
      opacity: c.opacity.clamp(0.05, 1.0),
      child: Transform.translate(offset: Offset(c.x, c.y + bob), child: Transform.rotate(angle: c.rotation * math.pi / 180 + bodyRot, child: Transform.scale(scaleX: (c.flipLR ? -1 : 1) * c.scaleX, scaleY: c.scaleY, child: Stack(alignment: Alignment.center, children: [
        if (c.vehicle.visible) _slotLayer(c.vehicle, 180, 90, Colors.teal, 'VEHICLE', 0),
        _slotLayer(c.hairBack, 92, 92, Colors.brown.shade900, '', 0),
        _slotLayer(c.legL, 28, 66, isCartoon ? Colors.orange.shade700 : Colors.blueGrey.shade700, 'L-LEG', -armLA * 0.6),
        _slotLayer(c.legR, 28, 66, isCartoon ? Colors.orange.shade800 : Colors.blueGrey.shade800, 'R-LEG', -armRA * 0.6),
        Transform.translate(offset: Offset(c.armL.dx + armLSX, c.armL.dy + armLSY), child: Transform.rotate(angle: armLA, alignment: Alignment.topCenter, child: _slotLayer(c.armL, 30, 68, isCartoon ? Colors.deepOrange : Colors.indigo.shade700, 'L-ARM', 0))),
        _slotLayer(c.body, 84, 90, isCartoon ? Colors.amber.shade700 : Colors.deepPurple, 'BODY', 0),
        Transform.rotate(angle: headTilt, child: Stack(alignment: Alignment.center, children: [
          _slotLayer(c.head, 82, 76, Colors.amber.shade300, 'HEAD', 0),
          if (!c.isBackFacing && c.gender != 'Female') Transform.translate(offset: Offset(sideOffset, 0), child: _slotLayer(c.beard, 66, 44, Colors.brown.shade800, 'BEARD', 0)),
          if (!c.isBackFacing) (eyeSlot.path != null ? Transform.translate(offset: Offset(sideOffset, 0), child: _slotLayer(eyeSlot, 54, 24, Colors.transparent, '', 0)) : Transform.translate(offset: Offset(c.eyes.dx + sideOffset, c.eyes.dy), child: Text(blink ? '--' : '•  •', style: const TextStyle(fontWeight: FontWeight.bold)))),
          if (!c.isBackFacing && brow.path != null) Transform.translate(offset: Offset(sideOffset, 0), child: _slotLayer(brow, 58, 16, Colors.transparent, '', 0)),
          if (!c.isBackFacing && mouth.path != null) Transform.translate(offset: Offset(sideOffset, 0), child: _slotLayer(mouth, 40, 20, Colors.transparent, '', 0)),
          _slotLayer(c.hairFront, 84, 58, c.isBackFacing ? Colors.brown.shade900 : Colors.brown.shade700, 'HAIR', 0),
        ])),
        if (c.propMouth.visible) _slotLayer(c.propMouth, 56, 32, Colors.amber, 'NOTE', 0),
        if (c.propR.visible) _slotLayer(c.propR, 80, 80, Colors.amber, 'PROP-R', 0),
        if (c.propL.visible) _slotLayer(c.propL, 80, 80, Colors.cyan, 'PROP-L', 0),
        Transform.translate(offset: Offset(c.armR.dx + armRSX, c.armR.dy + armRSY), child: Transform.rotate(angle: armRA, alignment: Alignment.topCenter, child: _slotLayer(c.armR, 30, 68, isCartoon ? Colors.deepOrange : Colors.indigo.shade700, (c.gender == 'Bird' || c.gender == 'Animal') ? 'WING' : 'R-ARM', 0))),
      ])))),
    );
  }

  Widget _slotLayer(PartSlot s, double w, double h, Color fallback, String label, double angle) {
    if (!s.visible) return const SizedBox.shrink();
    Widget child = s.path != null ? Image.file(File(s.path!), width: w * s.scaleX, height: h * s.scaleY, fit: BoxFit.contain) : (label.isEmpty ? const SizedBox.shrink() : Container(width: w * s.scaleX, height: h * s.scaleY, alignment: Alignment.center, decoration: BoxDecoration(color: fallback.withOpacity(0.85), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.black, width: 1.5)), child: Text(label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.white))));
    
          if (s.blur > 0) child = ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: s.blur, sigmaY: s.blur), child: child);
    return Opacity(opacity: s.opacity.clamp(0.05, 1.0), child: Transform.translate(offset: Offset(s.dx, s.dy), child: Transform.rotate(angle: angle + s.rotation, alignment: Alignment.topCenter, child: child)));
  }
}

class _ToonStudioLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = Colors.deepPurple.shade500;
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(7)), bg);
    final frame = Paint()
      ..color = Colors.amberAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(4, 5, size.width - 8, size.height - 10), const Radius.circular(3)), frame);
    final play = Path()
      ..moveTo(size.width * 0.42, size.height * 0.32)
      ..lineTo(size.width * 0.72, size.height * 0.5)
      ..lineTo(size.width * 0.42, size.height * 0.68)
      ..close();
    canvas.drawPath(play, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
    for (int i = 1; i < points.length; i++) { path.lineTo(c.dx + points[i].dx, c.dy + points[i].dy); }
    canvas.drawPath(path, p);
    final d = Paint()..color = Colors.redAccent;
    for (final pt in points) { canvas.drawCircle(c + pt, 4, d); }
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
