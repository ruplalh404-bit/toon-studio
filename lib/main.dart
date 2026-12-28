import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyToonStudioApp());
}

class MyToonStudioApp extends StatelessWidget {
  const MyToonStudioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'My Toon Studio',
      theme: ThemeData(
        colorSchemeSeed: Colors.deepPurple,
        useMaterial3: true,
        brightness: Brightness.dark,
      ),
      home: const StudioWorkspace(),
    );
  }
}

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
  cutoutPuppet2D('2D Cutout Puppet'),
  cartoonCharacter2D('2D Cartoon Character');

  final String label;
  const IndianCharacterModelType(this.label);

  List<StudioViewPose> get allowedPoses => switch (this) {
        IndianCharacterModelType.cutoutPuppet2D => const [
            StudioViewPose.front,
            StudioViewPose.back,
            StudioViewPose.side,
          ],
        IndianCharacterModelType.cartoonCharacter2D => StudioViewPose.values,
      };
}

enum StudioLibraryFolder {
  animations('Animations', '01_Animations'),
  characters('Characters', '02_Characters'),
  props('Props', '03_Props'),
  backgrounds('Backgrounds', '04_Backgrounds'),
  audio('Audio', '05_Audio'),
  vehicles('Vehicles', '06_Vehicles'),
  assembledRigs('Assembled Rigs', '07_Assembled_Rigs'),
  exports('Exports', '08_Exports');

  final String label, folderName;
  const StudioLibraryFolder(this.label, this.folderName);
}

enum TouchAdjustTool { none, move, scale, stretch, rotate }
enum StudioMaskMode { none, circle, rrect, wipeH, wipeV }

enum PathMoveMode {
  none('Stay'),
  horizontal('Horizontal L/R'),
  vertical('Vertical Up/Down'),
  up('Move Up'),
  down('Move Down'),
  diagonal('Diagonal'),
  circle('Circle'),
  waypoints('Waypoints');

  final String label;
  const PathMoveMode(this.label);
}

enum Emotion { neutral, talk, angry, silent, happy, sad, fear, surprised }
enum ActionCategory { all, talk, movement, hands, fear, vehicle, sleep, lips }

enum ActionPreset {
  idle(ActionCategory.movement, 'Idle'),
  walk(ActionCategory.movement, 'Walk'),
  walkTwo(ActionCategory.movement, 'Walk Two'),
  breathingHeavy(ActionCategory.movement, 'Breathing Heavy'),
  lookingAround(ActionCategory.movement, 'Looking Around'),
  headFlip(ActionCategory.movement, 'Head Flip'),
  slip(ActionCategory.movement, 'Slip'),
  talkLips(ActionCategory.talk, 'Talk lips'),
  talkBothHand(ActionCategory.talk, 'Talk both hand'),
  talkLeftHand(ActionCategory.talk, 'Talk left hand'),
  talkRightHand(ActionCategory.talk, 'Talk right hand'),
  talkAngry(ActionCategory.talk, 'Talk angry'),
  talkAngryHandOnly(ActionCategory.talk, 'Talk angry hand only'),
  talkBothHandOnly(ActionCategory.talk, 'Talk both hand only'),
  talkLeftHandOnly(ActionCategory.talk, 'Talk left hand only'),
  playingHand(ActionCategory.hands, 'Playing hand'),
  lookingAtSmallPropLeft(ActionCategory.hands, 'Looking at small prop left'),
  lookingAtSmallPropRight(ActionCategory.hands, 'Looking at small prop right'),
  propOnHeadHands(ActionCategory.hands, 'Prop on head hands'),
  leftHandEating(ActionCategory.hands, 'Left hand eating'),
  rightHandEating(ActionCategory.hands, 'Right hand eating'),
  scaredFaceOne(ActionCategory.fear, 'Scared face one'),
  scaredFaceTwo(ActionCategory.fear, 'Scared face two'),
  scaredFaceThree(ActionCategory.fear, 'Scared face three'),
  fearFullBody(ActionCategory.fear, 'Fear full body'),
  doubt(ActionCategory.fear, 'Doubt'),
  carDrive(ActionCategory.vehicle, 'Car drive'),
  carDriveTwo(ActionCategory.vehicle, 'Car drive two'),
  sleepTwo(ActionCategory.sleep, 'Sleep two'),
  lipAEI(ActionCategory.lips, 'Lip a-e-i'),
  lipAngry(ActionCategory.lips, 'Lip angry'),
  lipBMP(ActionCategory.lips, 'Lip b-m-p'),
  lipCDGKNSTXYZ(ActionCategory.lips, 'Lip c-d-g-k-n-s-t-x-y-z'),
  lipChShJ(ActionCategory.lips, 'Lip ch-sh-j'),
  lipEE(ActionCategory.lips, 'Lip ee'),
  lipFV(ActionCategory.lips, 'Lip f-v'),
  lipHappy(ActionCategory.lips, 'Lip happy'),
  lipIdle(ActionCategory.lips, 'Lip idle'),
  lipL(ActionCategory.lips, 'Lip l'),
  lipO(ActionCategory.lips, 'Lip o'),
  lipQW(ActionCategory.lips, 'Lip qw'),
  lipR(ActionCategory.lips, 'Lip r'),
  lipSad(ActionCategory.lips, 'Lip sad'),
  lipScared(ActionCategory.lips, 'Lip scared'),
  lipShocked(ActionCategory.lips, 'Lip shocked'),
  lipTH(ActionCategory.lips, 'Lip th'),
  lipU(ActionCategory.lips, 'Lip u');

  final ActionCategory category;
  final String label;
  const ActionPreset(this.category, this.label);
}

enum StageLayerType { behindBg, bg, character, object, looper, overlay, vfx, transition }
class PartSlot {
  String? path;
  double dx, dy, scaleX, scaleY, rotation, opacity, blur;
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
}

class StageLayerItem {
  final String id;
  String title;
  StageLayerType type;
  String preset;
  String? path;
  double dx, dy, scale, opacity, blur;
  bool visible, locked, pathEnabled, pathGhost;
  PathMoveMode pathMode;
  List<Offset> pathPoints;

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
    this.locked = false,
    this.pathEnabled = false,
    this.pathGhost = true,
    this.pathMode = PathMoveMode.none,
    List<Offset>? pathPoints,
  }) : pathPoints = pathPoints ?? [const Offset(-70, 0), const Offset(70, 0)];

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
        'locked': locked,
        'pathEnabled': pathEnabled,
        'pathGhost': pathGhost,
        'pathMode': pathMode.name,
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
        pathEnabled: (m['pathEnabled'] as bool?) ?? false,
        pathGhost: (m['pathGhost'] as bool?) ?? true,
        pathMode: PathMoveMode.values.firstWhere((e) => e.name == m['pathMode'], orElse: () => PathMoveMode.none),
      );
}

class TimelineClip {
  final String id;
  String title;
  double startSec, durationSec;
  String? path;
  bool greenBg;
  String? charId;

  TimelineClip({
    required this.id,
    required this.title,
    required this.startSec,
    required this.durationSec,
    this.path,
    this.greenBg = false,
    this.charId,
  });

  double get endSec => startSec + durationSec;
}

class SceneItem {
  String title;
  String? bgPath;
  bool greenBg;
  double bgScale, bgDx, bgDy, bgBlur;
  SceneItem(this.title, {this.bgPath, this.greenBg = false, this.bgScale = 1.0, this.bgDx = 0, this.bgDy = 0, this.bgBlur = 0});
}
class StudioCharacter {
  final String id;
  String name, gender = 'Male';
  IndianCharacterModelType modelType = IndianCharacterModelType.cutoutPuppet2D;
  StudioViewPose viewPose = StudioViewPose.front;
  PathMoveMode pathMode = PathMoveMode.none;

  bool autoPoseDirection = false,
      pathGhostEnabled = true,
      flipLR = false,
      lipSync = true,
      autoBlink = true,
      forceBlink = false,
      pathLoop = true,
      visible = true,
      locked = false,
      lockScaleXY = true,
      shadowEnabled = true,
      rimLightingEnabled = false;

  int blinkIntervalFrames = 90;
  double pathRadius = 55,
      x = 0,
      y = 0,
      scaleX = 1,
      scaleY = 1,
      rotation = 0,
      opacity = 1,
      speed = 1,
      charBlur = 0,
      tearLevel = 0.0,
      tearScale = 1.0,
      tearDx = 0.0,
      tearDy = 0.0,
      sweatLevel = 0.0,
      sweatScale = 1.0,
      sweatDx = 0.0,
      sweatDy = 0.0,
      brightness = 0.0,
      contrast = 1.0,
      saturation = 1.0,
      shadowOpacity = 0.5,
      shadowDx = 0.0,
      shadowDy = 14.0,
      rimOpacity = 0.75,
      rimDx = 0.0,
      rimDy = 0.0;

  Color shadowColor = Colors.black;
  Color rimColor = Colors.cyanAccent;

  final List<Offset> pathPoints = [const Offset(-110, 20), const Offset(0, -25), const Offset(110, 20)];
  Emotion emotion = Emotion.neutral;
  ActionPreset action = ActionPreset.idle;

  final PartSlot hairBack = PartSlot(dy: -74, scaleX: 1.15, scaleY: 1.15);
  final PartSlot head = PartSlot(dy: -68);
  final PartSlot hairFront = PartSlot(dy: -84);
  final PartSlot beard = PartSlot(dy: -46, visible: false);
  final PartSlot eyes = PartSlot(dy: -78);
  final PartSlot eyesClosed = PartSlot(dy: -78);
  final PartSlot body = PartSlot(dy: 10);

  final PartSlot rightUpperHand = PartSlot(dx: 36, dy: 12);
  final PartSlot rightLowerHand = PartSlot(dx: 0, dy: 34);
  final PartSlot leftUpperHand = PartSlot(dx: -36, dy: 12);
  final PartSlot leftLowerHand = PartSlot(dx: 0, dy: 34);

  final PartSlot rightUpperLeg = PartSlot(dx: 24, dy: 52);
  final PartSlot rightLowerLeg = PartSlot(dx: 0, dy: 34);
  final PartSlot leftUpperLeg = PartSlot(dx: -24, dy: 52);
  final PartSlot leftLowerLeg = PartSlot(dx: 0, dy: 34);

  final PartSlot vehicle = PartSlot(dx: 0, dy: 64, scaleX: 1.2, scaleY: 1.2, visible: false);
  final PartSlot propR = PartSlot(dx: 62, dy: 28, visible: false);
  final PartSlot propL = PartSlot(dx: -62, dy: 28, visible: false);
  final PartSlot propMouth = PartSlot(dx: 40, dy: -40, visible: false);

  final List<PartSlot> mouths = List.generate(8, (_) => PartSlot(dy: -50));
  final List<PartSlot> brows = List.generate(8, (_) => PartSlot(dy: -92));

  StudioCharacter(this.id, this.name, {this.modelType = IndianCharacterModelType.cutoutPuppet2D});

  List<StudioViewPose> get allowedPoses => modelType.allowedPoses;
  bool get isBackFacing => viewPose == StudioViewPose.back || viewPose == StudioViewPose.threeQuarterBack;

  void setModelTypeSafe(IndianCharacterModelType type) {
    modelType = type;
    if (!allowedPoses.contains(viewPose)) viewPose = StudioViewPose.front;
  }

  PathMoveMode get effectivePathMode => !autoPoseDirection
      ? pathMode
      : switch (viewPose) {
          StudioViewPose.front || StudioViewPose.side => PathMoveMode.horizontal,
          StudioViewPose.threeQuarterFront || StudioViewPose.threeQuarterBack => PathMoveMode.diagonal,
          StudioViewPose.back => PathMoveMode.vertical,
        };

  PartSlot activeMouth(bool talkOpen) => emotion == Emotion.silent
      ? mouths[3]
      : (emotion == Emotion.talk && lipSync ? mouths[talkOpen ? 1 : 0] : mouths[emotion.index.clamp(0, 7)]);

  PartSlot activeBrow() => brows[emotion.index.clamp(0, 7)];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'gender': gender,
        'modelType': modelType.name,
        'viewPose': viewPose.name,
        'pathMode': pathMode.name,
        'flipLR': flipLR,
        'lipSync': lipSync,
        'autoBlink': autoBlink,
        'pathGhostEnabled': pathGhostEnabled,
        'shadowEnabled': shadowEnabled,
        'shadowColor': shadowColor.value,
        'shadowOpacity': shadowOpacity,
        'shadowDx': shadowDx,
        'shadowDy': shadowDy,
        'rimLightingEnabled': rimLightingEnabled,
        'rimColor': rimColor.value,
        'rimOpacity': rimOpacity,
        'rimDx': rimDx,
        'rimDy': rimDy,
        'tearLevel': tearLevel,
        'tearScale': tearScale,
        'tearDx': tearDx,
        'tearDy': tearDy,
        'sweatLevel': sweatLevel,
        'sweatScale': sweatScale,
        'sweatDx': sweatDx,
        'sweatDy': sweatDy,
        'x': x,
        'y': y,
        'scaleX': scaleX,
        'scaleY': scaleY,
        'rotation': rotation,
        'opacity': opacity,
        'speed': speed,
        'charBlur': charBlur,
        'action': action.name,
        'emotion': emotion.name,
        'hairBack': hairBack.toJson(),
        'head': head.toJson(),
        'hairFront': hairFront.toJson(),
        'beard': beard.toJson(),
        'eyes': eyes.toJson(),
        'eyesClosed': eyesClosed.toJson(),
        'body': body.toJson(),
        'rightUpperHand': rightUpperHand.toJson(),
        'rightLowerHand': rightLowerHand.toJson(),
        'leftUpperHand': leftUpperHand.toJson(),
        'leftLowerHand': leftLowerHand.toJson(),
        'rightUpperLeg': rightUpperLeg.toJson(),
        'rightLowerLeg': rightLowerLeg.toJson(),
        'leftUpperLeg': leftUpperLeg.toJson(),
        'leftLowerLeg': leftLowerLeg.toJson(),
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
    final modelName = m['modelType'] as String?;
    if (modelName != null) {
      modelType = IndianCharacterModelType.values.firstWhere((e) => e.name == modelName, orElse: () => IndianCharacterModelType.cutoutPuppet2D);
    }
    final poseName = m['viewPose'] as String?;
    if (poseName != null) {
      viewPose = StudioViewPose.values.firstWhere((e) => e.name == poseName, orElse: () => StudioViewPose.front);
    }
    setModelTypeSafe(modelType);
    flipLR = (m['flipLR'] as bool?) ?? flipLR;
    lipSync = (m['lipSync'] as bool?) ?? lipSync;
    autoBlink = (m['autoBlink'] as bool?) ?? autoBlink;
    pathGhostEnabled = (m['pathGhostEnabled'] as bool?) ?? pathGhostEnabled;
    shadowEnabled = (m['shadowEnabled'] as bool?) ?? shadowEnabled;
    if (m['shadowColor'] is int) shadowColor = Color(m['shadowColor'] as int);
    shadowOpacity = (m['shadowOpacity'] as num?)?.toDouble() ?? shadowOpacity;
    shadowDx = (m['shadowDx'] as num?)?.toDouble() ?? shadowDx;
    shadowDy = (m['shadowDy'] as num?)?.toDouble() ?? shadowDy;
    rimLightingEnabled = (m['rimLightingEnabled'] as bool?) ?? rimLightingEnabled;
    if (m['rimColor'] is int) rimColor = Color(m['rimColor'] as int);
    rimOpacity = (m['rimOpacity'] as num?)?.toDouble() ?? rimOpacity;
    rimDx = (m['rimDx'] as num?)?.toDouble() ?? rimDx;
    rimDy = (m['rimDy'] as num?)?.toDouble() ?? rimDy;
    tearLevel = (m['tearLevel'] as num?)?.toDouble() ?? tearLevel;
    tearScale = (m['tearScale'] as num?)?.toDouble() ?? tearScale;
    tearDx = (m['tearDx'] as num?)?.toDouble() ?? tearDx;
    tearDy = (m['tearDy'] as num?)?.toDouble() ?? tearDy;
    sweatLevel = (m['sweatLevel'] as num?)?.toDouble() ?? sweatLevel;
    sweatScale = (m['sweatScale'] as num?)?.toDouble() ?? sweatScale;
    sweatDx = (m['sweatDx'] as num?)?.toDouble() ?? sweatDx;
    sweatDy = (m['sweatDy'] as num?)?.toDouble() ?? sweatDy;
    x = (m['x'] as num?)?.toDouble() ?? x;
    y = (m['y'] as num?)?.toDouble() ?? y;
    scaleX = (m['scaleX'] as num?)?.toDouble() ?? scaleX;
    scaleY = (m['scaleY'] as num?)?.toDouble() ?? scaleY;
    rotation = (m['rotation'] as num?)?.toDouble() ?? rotation;
    opacity = (m['opacity'] as num?)?.toDouble() ?? opacity;
    speed = (m['speed'] as num?)?.toDouble() ?? speed;
    charBlur = (m['charBlur'] as num?)?.toDouble() ?? charBlur;
    final actName = m['action'] as String?;
    if (actName != null) action = ActionPreset.values.firstWhere((e) => e.name == actName, orElse: () => action);
    final emoName = m['emotion'] as String?;
    if (emoName != null) emotion = Emotion.values.firstWhere((e) => e.name == emoName, orElse: () => emotion);

    hairBack.applyJson(m['hairBack'] as Map<String, dynamic>?);
    head.applyJson(m['head'] as Map<String, dynamic>?);
    hairFront.applyJson(m['hairFront'] as Map<String, dynamic>?);
    beard.applyJson(m['beard'] as Map<String, dynamic>?);
    eyes.applyJson(m['eyes'] as Map<String, dynamic>?);
    eyesClosed.applyJson(m['eyesClosed'] as Map<String, dynamic>?);
    body.applyJson(m['body'] as Map<String, dynamic>?);
    rightUpperHand.applyJson(m['rightUpperHand'] as Map<String, dynamic>?);
    rightLowerHand.applyJson(m['rightLowerHand'] as Map<String, dynamic>?);
    leftUpperHand.applyJson(m['leftUpperHand'] as Map<String, dynamic>?);
    leftLowerHand.applyJson(m['leftLowerHand'] as Map<String, dynamic>?);
    rightUpperLeg.applyJson(m['rightUpperLeg'] as Map<String, dynamic>?);
    rightLowerLeg.applyJson(m['rightLowerLeg'] as Map<String, dynamic>?);
    leftUpperLeg.applyJson(m['leftUpperLeg'] as Map<String, dynamic>?);
    leftLowerLeg.applyJson(m['leftLowerLeg'] as Map<String, dynamic>?);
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
}
class StudioWorkspace extends StatefulWidget {
  const StudioWorkspace({super.key});
  @override
  State<StudioWorkspace> createState() => _StudioWorkspaceState();
}

class _StudioWorkspaceState extends State<StudioWorkspace> {
  static const _channel = MethodChannel('com.mytoonstudio/media');
  static const _allPartKeys = [
    'hairBack', 'head', 'hairFront', 'beard', 'eyes', 'eyesClosed', 'body',
    'rightUpperHand', 'rightLowerHand', 'leftUpperHand', 'leftLowerHand',
    'rightUpperLeg', 'rightLowerLeg', 'leftUpperLeg', 'leftLowerLeg',
    'vehicle', 'propR', 'propL', 'propMouth',
  ];

  final GlobalKey _stageKey = GlobalKey();
  StudioTab _tab = StudioTab.parts;
  StudioLibraryFolder _activeFolder = StudioLibraryFolder.assembledRigs;
  TouchAdjustTool _touchTool = TouchAdjustTool.move;

  bool _stageEmptyMode = true, _showPathOverlay = false, _editPathMode = false, _maskEnabled = false, _playing = false, _rendering = false, _loadingFolder = false;
  String? _audioPath, _selectedClipId;
  String _selectedPartKey = 'head', _lastSaved = '';
  StudioMaskMode _maskMode = StudioMaskMode.none;
  double? _stageAspectRatio = 16 / 9;
  double _stageScale = 1.0, _maskSize = 0.92, _camZoom = 1.0, _camShake = 0.0, _volume = 0.85;
  Offset _camPan = Offset.zero;
  final int _fps = 30;
  int _frame = 0, _exportMinutes = 1, _selectedChar = 0, _selectedScene = 0, _selectedLayerIdx = 0;
  Timer? _timer;

  final _undoStack = [];
  final List<StudioCharacter> _savedChars = [];
  final List<StudioCharacter> _chars = [];
  final List<SceneItem> _scenes = [SceneItem('Scene 1')];
  List<FileSystemEntity> _folderFiles = [];

  final List<StageLayerItem> _layers = [
    StageLayerItem(id: 'l_behind', title: 'Behind BG Layer', type: StageLayerType.behindBg, visible: false),
    StageLayerItem(id: 'l_bg', title: 'Background', type: StageLayerType.bg),
    StageLayerItem(id: 'l_loop', title: 'Birds Loop', type: StageLayerType.looper, preset: 'birds', pathEnabled: true, pathMode: PathMoveMode.horizontal),
    StageLayerItem(id: 'l_ov', title: 'Rain Overlay', type: StageLayerType.overlay, preset: 'rain', opacity: 0.45),
    StageLayerItem(id: 'l_vfx', title: 'Glow VFX', type: StageLayerType.vfx, preset: 'glow', opacity: 0.15),
    StageLayerItem(id: 'l_tr', title: 'Fade Transition', type: StageLayerType.transition, preset: 'fade', opacity: 0.0),
  ];

  final List<TimelineClip> _bgClips = [TimelineClip(id: 'bg1', title: 'Scene 1 BG', startSec: 0, durationSec: 20)];
  final List<TimelineClip> _charClips = [];
  final List<TimelineClip> _audioClips = [TimelineClip(id: 'au1', title: 'None', startSec: 0, durationSec: 20)];

  StudioCharacter get _c => _chars.isEmpty ? StudioCharacter('empty', 'Empty') : _chars[_selectedChar.clamp(0, _chars.length - 1)];
  SceneItem get _scene => _scenes[_selectedScene.clamp(0, _scenes.length - 1)];
  StageLayerItem get _activeLayer => _layers[_selectedLayerIdx.clamp(0, _layers.length - 1)];
  double get _curSec => _frame / _fps;

  @override
  void initState() {
    super.initState();
    _refreshFolderFiles();
    _loadSavedRigsFromDisk();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _toast(String msg) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<Directory> _folderDir(StudioLibraryFolder f) async {
    final base = await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/ToonStudio_Library/${f.folderName}');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<void> _loadSavedRigsFromDisk() async {
    try {
      final dir = await _folderDir(StudioLibraryFolder.assembledRigs);
      final files = dir.listSync().whereType<File>().where((f) => f.path.toLowerCase().endsWith('.json')).toList();
      final loaded = <StudioCharacter>[];
      for (final f in files) {
        final raw = jsonDecode(await f.readAsString());
        if (raw is Map<String, dynamic> && raw.containsKey('head')) {
          loaded.add(StudioCharacter(raw['id']?.toString() ?? f.path, raw['name']?.toString() ?? 'Saved Char')..applyJson(raw));
        }
      }
      if (mounted) setState(() => _savedChars..clear()..addAll(loaded));
    } catch (_) {}
  }

  Future<void> _refreshFolderFiles() async {
    setState(() => _loadingFolder = true);
    try {
      final dir = await _folderDir(_activeFolder);
      final items = dir.listSync().toList()..sort((a, b) => b.path.compareTo(a.path));
      if (mounted) setState(() => _folderFiles = items);
    } catch (_) {
      if (mounted) setState(() => _folderFiles = []);
    } finally {
      if (mounted) setState(() => _loadingFolder = false);
    }
  }
    void _openAnimationsSheet() {
    ActionCategory cat = ActionCategory.all;
    String query = '';
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final items = ActionPreset.values.where((a) {
            final matchCat = cat == ActionCategory.all || a.category == cat;
            final matchQ = query.trim().isEmpty || a.label.toLowerCase().contains(query.toLowerCase());
            return matchCat && matchQ;
          }).toList();

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.68,
            maxChildSize: 0.9,
            builder: (_, ctrl) => Padding(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                Text('Animations (${items.length}) — Tap to Apply', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 8),
                TextField(
                  decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search talk, lip, walk, car, fear...', isDense: true),
                  onChanged: (v) => setModal(() => query = v),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final c in ActionCategory.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(label: Text(c.name), selected: cat == c, onSelected: (_) => setModal(() => cat = c)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: GridView.builder(
                    controller: ctrl,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, childAspectRatio: 3.1, crossAxisSpacing: 6, mainAxisSpacing: 6),
                    itemCount: items.length,
                    itemBuilder: (_, i) {
                      final a = items[i];
                      final selected = _chars.isNotEmpty && _c.action == a;
                      return ChoiceChip(
                        label: Text(a.label, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                        selected: selected,
                        onSelected: (_) {
                          if (_chars.isEmpty) return;
                          _pushUndo();
                          setState(() {
                            _c.action = a;
                            if (a.category == ActionCategory.lips || a.category == ActionCategory.talk) {
                              _c.emotion = Emotion.talk;
                            } else if (a.category == ActionCategory.fear) {
                              _c.emotion = Emotion.fear;
                            }
                          });
                          Navigator.pop(ctx);
                        },
                      );
                    },
                  ),
                ),
              ]),
            ),
          );
        },
      ),
    );
    }
    void _pushUndo() {
    _undoStack.add({
      'frame': _frame,
      'chars': _chars.map((e) => e.toJson()).toList(),
      'layers': _layers.map((e) => e.toJson()).toList(),
    });
    if (_undoStack.length > 40) _undoStack.removeAt(0);
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    final snap = _undoStack.removeLast();
    setState(() {
      _frame = (snap['frame'] as int?) ?? _frame;
      final list = (snap['chars'] as List?) ?? const [];
      _chars
        ..clear()
              ..addAll(list.where((m) => m is Map).map((m) => StudioCharacter((m as Map)['id']?.toString() ?? 'c', m['name']?.toString() ?? 'Char')..applyJson(Map.from(m))));
      final lList = (snap['layers'] as List?) ?? const [];
      if (lList.isNotEmpty) {
        _layers
          ..clear()
          ..addAll(lList.where((m) => m is Map).map((m) => StageLayerItem.fromJson(Map.from(m as Map))));
      }
      
      }
    });
  }

  Future<String?> _pickFile(String mime) async {
    try {
      final res = await _channel.invokeMethod('pickFile', {'mime': mime});
      return res is Map ? res['path'] as String? : res as String?;
    } catch (_) {
      return null;
    }
  }

  Future<void> _openCharacterBuilder({bool createNew = true, IndianCharacterModelType? defaultType}) async {
    final type = defaultType ?? (_chars.isEmpty ? IndianCharacterModelType.cutoutPuppet2D : _c.modelType);
    final base = createNew
        ? StudioCharacter('char_${DateTime.now().millisecondsSinceEpoch}', 'Character ${_savedChars.length + _chars.length + 1}', modelType: type)
        : (StudioCharacter(_c.id, _c.name, modelType: _c.modelType)..applyJson(_c.toJson()));
    final result = await Navigator.of(context).push<StudioCharacter>(
      MaterialPageRoute(builder: (_) => CharacterBuilderScreen(character: base, onPickImage: () => _pickFile('image/*'))),
    );
    if (result == null) return;
    final dir = await _folderDir(StudioLibraryFolder.assembledRigs);
    final file = File('${dir.path}/${result.name.replaceAll(' ', '_')}_${result.id}.json');
    await file.writeAsString(jsonEncode(result.toJson()));
    _pushUndo();
    setState(() {
      _savedChars.removeWhere((s) => s.id == result.id);
      _savedChars.insert(0, StudioCharacter(result.id, result.name, modelType: result.modelType)..applyJson(result.toJson()));
      _stageEmptyMode = false;
      if (createNew || _chars.isEmpty) {
        final copy = StudioCharacter('stage_${DateTime.now().microsecondsSinceEpoch}', result.name, modelType: result.modelType)..applyJson(result.toJson());
        _chars.add(copy);
        _selectedChar = _chars.length - 1;
        if (!_layers.any((l) => l.type == StageLayerType.character)) {
          _layers.insert(2, StageLayerItem(id: 'l_char', title: 'Characters', type: StageLayerType.character));
        }
        _charClips.add(TimelineClip(id: 'ch_${copy.id}', title: copy.name, startSec: _curSec, durationSec: 15, charId: copy.id));
      } else {
        _chars[_selectedChar.clamp(0, _chars.length - 1)]
          ..name = result.name
          ..applyJson(result.toJson());
      }
      _lastSaved = file.path;
    });
    await _refreshFolderFiles();
  }

  void _stepPath(StudioCharacter c, int frame) {
    if (!c.visible || c.locked || !c.pathLoop || _editPathMode) return;
    final mode = c.effectivePathMode;
    final step = 1.6 * c.speed;
    final dir = c.flipLR ? -1.0 : 1.0;
    switch (mode) {
      case PathMoveMode.none:
        break;
      case PathMoveMode.horizontal:
        c.x += step * dir;
        if (c.x > 165) c.x = -165;
        if (c.x < -165) c.x = 165;
      case PathMoveMode.vertical:
        c.y -= step * dir;
        if (c.y < -115) c.y = 115;
        if (c.y > 115) c.y = -115;
      case PathMoveMode.up:
        c.y -= step;
        if (c.y < -115) c.y = 115;
      case PathMoveMode.down:
        c.y += step;
        if (c.y > 115) c.y = -115;
      case PathMoveMode.diagonal:
        c.x += step * 0.85 * dir;
        c.y -= step * 0.45 * dir;
        if (c.x > 165 || c.y < -115) {
          c.x = -150;
          c.y = 95;
        }
      case PathMoveMode.circle:
        final a = frame * 0.045 * c.speed * dir;
        c.x = math.cos(a) * c.pathRadius;
        c.y = math.sin(a) * (c.pathRadius * 0.55);
      case PathMoveMode.waypoints:
        if (c.pathPoints.length >= 2) {
          final n = c.pathPoints.length;
          final p = (frame * 0.015 * c.speed) % n;
          final i0 = p.floor() % n;
          final i1 = (i0 + 1) % n;
          final f = p - p.floor();
          c.x = c.pathPoints[i0].dx + (c.pathPoints[i1].dx - c.pathPoints[i0].dx) * f;
          c.y = c.pathPoints[i0].dy + (c.pathPoints[i1].dy - c.pathPoints[i0].dy) * f;
        }
    }
  }

  void _togglePlay() {
    if (_playing) {
      _timer?.cancel();
      setState(() => _playing = false);
      return;
    }
    setState(() => _playing = true);
    _timer = Timer.periodic(const Duration(milliseconds: 33), (_) {
      setState(() {
        _frame++;
        for (final c in _chars) {
          _stepPath(c, _frame);
        }
      });
    });
  }
    @override
  Widget build(BuildContext context) {
    final c = _c;
    final t = _playing ? _frame * 0.18 * c.speed : 0.0;
    final talkOpen = _playing && (_frame % 10 < 5);
    final blink = c.forceBlink || (c.autoBlink && (_frame % c.blinkIntervalFrames.clamp(20, 300) < 6));
    final activeBg = _bgClips.isEmpty ? null : _bgClips.first;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Toon Studio'),
        actions: [
          FilledButton.tonalIcon(
            onPressed: _openAnimationsSheet,
            icon: const Icon(Icons.animation, size: 16),
            label: const Text('Animations', style: TextStyle(fontSize: 11)),
          ),
          IconButton(icon: const Icon(Icons.person_add_alt_1), onPressed: () => _openCharacterBuilder(createNew: true)),
          IconButton(icon: const Icon(Icons.undo), onPressed: _undoStack.isEmpty ? null : _undo),
        ],
      ),
      body: Column(children: [
        Expanded(
          flex: 5,
          child: RepaintBoundary(
            key: _stageKey,
            child: ClipPath(
              clipper: _StudioPathMaskClipper(mode: _maskMode, progress: _maskSize),
              child: Container(
                color: _scene.greenBg ? const Color(0xFF00B140) : const Color(0xFF141B29),
                child: Transform.translate(
                  offset: _camPan,
                  child: Transform.scale(
                    scale: _camZoom,
                    child: Stack(alignment: Alignment.center, children: [
                      for (int i = 0; i < _layers.length; i++) _buildLayer(i, _layers[i], activeBg, t, blink, talkOpen),
                      if (_showPathOverlay && _chars.isNotEmpty)
                        IgnorePointer(child: CustomPaint(size: Size.infinite, painter: _PathOverlayPainter(c.pathPoints, highlight: _editPathMode))),
                      Positioned(
                        right: 8,
                        top: 8,
                        child: Row(children: [
                          FilterChip(
                            label: const Text('Path', style: TextStyle(fontSize: 10)),
                            selected: _showPathOverlay,
                            onSelected: (v) => setState(() {
                              _showPathOverlay = v;
                              _editPathMode = v;
                            }),
                          ),
                          const SizedBox(width: 4),
                          FilterChip(
                            label: const Text('Mask', style: TextStyle(fontSize: 10)),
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
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final tool in TouchAdjustTool.values)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: ChoiceChip(label: Text(tool.name), selected: _touchTool == tool, onSelected: (_) => setState(() => _touchTool = tool)),
              ),
            ActionChip(label: const Text('Animations'), onPressed: _openAnimationsSheet),
          ]),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final tab in StudioTab.values)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: ChoiceChip(label: Text(tab.name), selected: _tab == tab, onSelected: (_) => setState(() => _tab = tab)),
              ),
          ]),
        ),
        Expanded(flex: 4, child: SingleChildScrollView(padding: const EdgeInsets.all(10), child: _buildTabPanel())),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(children: [
            Expanded(child: FilledButton.icon(onPressed: _togglePlay, icon: Icon(_playing ? Icons.pause : Icons.play_arrow), label: Text(_playing ? 'Pause' : 'Play'))),
            const SizedBox(width: 8),
            IconButton(icon: const Icon(Icons.stop), onPressed: () { _timer?.cancel(); setState(() { _playing = false; _frame = 0; }); }),
          ]),
        ),
      ]),
    );
  }
    Widget _buildLayer(int idx, StageLayerItem lyr, TimelineClip? activeBg, double t, bool blink, bool talkOpen) {
    if (!lyr.visible) return const SizedBox.shrink();
    final bgPath = activeBg?.path ?? _scene.bgPath;

    return switch (lyr.type) {
      StageLayerType.behindBg => Transform.translate(
          offset: Offset(lyr.dx, lyr.dy),
          child: Transform.scale(scale: lyr.scale, child: Container(color: Colors.indigo.shade900.withOpacity(lyr.opacity.clamp(0, 1)))),
        ),
      StageLayerType.bg => GestureDetector(
          onTap: () => setState(() => _selectedLayerIdx = idx),
          onPanUpdate: (d) {
            if (lyr.locked) return;
            setState(() {
              if (_touchTool == TouchAdjustTool.scale) {
                lyr.scale = (lyr.scale + (d.delta.dx + d.delta.dy) * 0.008).clamp(0.4, 3.0);
              } else {
                lyr.dx = (lyr.dx + d.delta.dx).clamp(-220, 220);
                lyr.dy = (lyr.dy + d.delta.dy).clamp(-140, 140);
              }
            });
          },
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: _scene.bgBlur + lyr.blur, sigmaY: _scene.bgBlur + lyr.blur),
            child: Transform.translate(
              offset: Offset(_scene.bgDx + lyr.dx, _scene.bgDy + lyr.dy),
              child: Transform.scale(
                scale: _scene.bgScale * lyr.scale,
                child: !_scene.greenBg && bgPath != null
                    ? Image.file(File(bgPath), fit: BoxFit.cover, width: double.infinity, height: double.infinity)
                    : const SizedBox.expand(),
              ),
            ),
          ),
        ),
      StageLayerType.character => _stageEmptyMode
          ? const SizedBox.shrink()
          : Stack(alignment: Alignment.center, children: [
              for (int i = 0; i < _chars.length; i++)
                if (_chars[i].visible)
                  GestureDetector(
                    onTap: () {
                      setState(() => _selectedChar = i);
                      _openAnimationsSheet();
                    },
                    onPanUpdate: (d) {
                      if (_chars[i].locked) return;
                      setState(() {
                        final ch = _chars[i];
                        if (_touchTool == TouchAdjustTool.scale) {
                          final delta = (d.delta.dx + d.delta.dy) * 0.01;
                          ch.scaleX = (ch.scaleX + delta).clamp(0.25, 3.0);
                          ch.scaleY = (ch.scaleY + delta).clamp(0.25, 3.0);
                        } else if (_touchTool == TouchAdjustTool.stretch) {
                          ch.scaleX = (ch.scaleX + d.delta.dx * 0.012).clamp(0.25, 3.0);
                          ch.scaleY = (ch.scaleY - d.delta.dy * 0.012).clamp(0.25, 3.0);
                        } else if (_touchTool == TouchAdjustTool.rotate) {
                          ch.rotation += d.delta.dx * 0.8;
                        } else {
                          ch.x = (ch.x + d.delta.dx).clamp(-220, 220);
                          ch.y = (ch.y + d.delta.dy).clamp(-140, 140);
                        }
                      });
                    },
                    child: _drawCharStatic(_chars[i], blink, talkOpen, t: t),
                  ),
            ]),
      StageLayerType.object => GestureDetector(
          onTap: () => setState(() => _selectedLayerIdx = idx),
          onPanUpdate: (d) {
            if (lyr.locked) return;
            setState(() {
              if (_touchTool == TouchAdjustTool.scale) {
                lyr.scale = (lyr.scale + (d.delta.dx + d.delta.dy) * 0.01).clamp(0.25, 3.0);
              } else {
                lyr.dx = (lyr.dx + d.delta.dx).clamp(-220, 220);
                lyr.dy = (lyr.dy + d.delta.dy).clamp(-140, 140);
              }
            });
          },
          child: Opacity(
            opacity: lyr.opacity.clamp(0.05, 1.0),
            child: Transform.translate(
              offset: Offset(lyr.dx, lyr.dy),
              child: Transform.scale(
                scale: lyr.scale,
                child: lyr.path != null
                    ? Image.file(File(lyr.path!), width: 120, height: 120, fit: BoxFit.contain)
                    : Container(padding: const EdgeInsets.all(8), color: Colors.teal.withOpacity(0.7), child: Text(lyr.title)),
              ),
            ),
          ),
        ),
      StageLayerType.looper => IgnorePointer(
          child: Transform.translate(
            offset: Offset(lyr.dx + math.sin(_frame * 0.05) * 90, lyr.dy - 60),
            child: Text(lyr.preset == 'birds' ? '🕊️ 🕊️' : '🍃 🍃', style: const TextStyle(fontSize: 18)),
          ),
        ),
      StageLayerType.overlay => IgnorePointer(
          child: Opacity(opacity: lyr.opacity.clamp(0, 0.85), child: CustomPaint(size: Size.infinite, painter: _OverlayEffectPainter(frame: _frame, preset: lyr.preset))),
        ),
      StageLayerType.vfx => IgnorePointer(
          child: Container(color: Colors.amberAccent.withOpacity((lyr.opacity * 0.25).clamp(0, 0.4))),
        ),
      StageLayerType.transition => IgnorePointer(
          child: Container(color: Colors.black.withOpacity(((math.sin(_frame * 0.04) + 1) * 0.5 * lyr.opacity).clamp(0, 0.9))),
        ),
    };
    }
    Widget _buildTabPanel() {
    final c = _c;
    const rimColors = [
      ('Cyan', Colors.cyanAccent),
      ('Red', Colors.redAccent),
      ('Yellow', Colors.amberAccent),
      ('White', Colors.white),
    ];

    return switch (_tab) {
      StudioTab.parts => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FilledButton.icon(onPressed: () => _openCharacterBuilder(createNew: true), icon: const Icon(Icons.person_add), label: const Text('New Character (3V / 5V)')),
          const SizedBox(height: 8),
          Wrap(spacing: 5, children: [
            for (final k in _allPartKeys) ChoiceChip(label: Text(k), selected: _selectedPartKey == k, onSelected: (_) => setState(() => _selectedPartKey = k)),
          ]),
          const SizedBox(height: 6),
          FilledButton.tonalIcon(
            onPressed: () async {
              final p = await _pickFile('image/*');
              if (p != null && _chars.isNotEmpty) {
                setState(() {
                  final slot = switch (_selectedPartKey) {
                    'body' => c.body,
                    'hairFront' => c.hairFront,
                    'hairBack' => c.hairBack,
                    'propR' => c.propR,
                    'propL' => c.propL,
                    'vehicle' => c.vehicle,
                    _ => c.head,
                  };
                  slot.path = p;
                  slot.visible = true;
                });
              }
            },
            icon: const Icon(Icons.upload),
            label: Text('PNG: $_selectedPartKey'),
          ),
        ]),
      StudioTab.characters => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (_chars.isNotEmpty) ...[
            Wrap(spacing: 6, children: [
              for (final m in IndianCharacterModelType.values)
                ChoiceChip(label: Text('${m.label} (${m.allowedPoses.length}V)'), selected: c.modelType == m, onSelected: (_) => setState(() => c.setModelTypeSafe(m))),
            ]),
            const SizedBox(height: 6),
            Wrap(spacing: 6, children: [
              for (final p in c.allowedPoses)
                ChoiceChip(label: Text(p.label), selected: c.viewPose == p, onSelected: (_) => setState(() => c.viewPose = p)),
            ]),
            SwitchListTile(dense: true, title: const Text('Flip L/R'), value: c.flipLR, onChanged: (v) => setState(() => c.flipLR = v)),
            _slider('Tears', c.tearLevel, 0, 1, (v) => c.tearLevel = v),
            _slider('Tears Scale', c.tearScale, 0.5, 2.5, (v) => c.tearScale = v),
            _slider('Tears X', c.tearDx, -40, 40, (v) => c.tearDx = v),
            _slider('Tears Y', c.tearDy, -40, 40, (v) => c.tearDy = v),
            _slider('Sweat', c.sweatLevel, 0, 1, (v) => c.sweatLevel = v),
            _slider('Sweat Scale', c.sweatScale, 0.5, 2.5, (v) => c.sweatScale = v),
            _slider('Sweat X', c.sweatDx, -40, 40, (v) => c.sweatDx = v),
            _slider('Sweat Y', c.sweatDy, -40, 40, (v) => c.sweatDy = v),
          ],
          const Divider(),
          const Text('Saved Characters', style: TextStyle(fontWeight: FontWeight.bold)),
          for (final sc in _savedChars)
            ListTile(
              dense: true,
              title: Text(sc.name),
              trailing: FilledButton.tonal(onPressed: () => setState(() { _stageEmptyMode = false; _chars.add(StudioCharacter('s_${DateTime.now().microsecondsSinceEpoch}', sc.name, modelType: sc.modelType)..applyJson(sc.toJson())); _selectedChar = _chars.length - 1; }), child: const Text('Add')),
            ),
        ]),
      StudioTab.library => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FilledButton.icon(onPressed: _openAnimationsSheet, icon: const Icon(Icons.animation), label: const Text('Open All Animations Picker')),
          const SizedBox(height: 8),
          Wrap(spacing: 5, runSpacing: 4, children: [
            for (final f in StudioLibraryFolder.values)
              ChoiceChip(label: Text(f.label), selected: _activeFolder == f, onSelected: (_) async { setState(() => _activeFolder = f); await _refreshFolderFiles(); }),
          ]),
          if (_loadingFolder) const LinearProgressIndicator(),
          for (final ent in _folderFiles.take(10))
            ListTile(
              dense: true,
              title: Text(ent.path.split('/').last, style: const TextStyle(fontSize: 11)),
              onTap: () => _toast('Selected: ${ent.path.split('/').last}'),
            ),
        ]),
      StudioTab.layers => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 6, children: [
            ActionChip(label: const Text('+ Prop'), onPressed: () async { final p = await _pickFile('image/*'); setState(() { _stageEmptyMode = false; _layers.add(StageLayerItem(id: 'p_${DateTime.now().microsecondsSinceEpoch}', title: 'Prop', type: StageLayerType.object, path: p)); }); }),
            ActionChip(label: const Text('+ Birds'), onPressed: () => setState(() => _layers.add(StageLayerItem(id: 'b_${DateTime.now().microsecondsSinceEpoch}', title: 'Birds Loop', type: StageLayerType.looper, preset: 'birds')))),
            ActionChip(label: const Text('+ Rain'), onPressed: () => setState(() => _layers.add(StageLayerItem(id: 'r_${DateTime.now().microsecondsSinceEpoch}', title: 'Rain', type: StageLayerType.overlay, preset: 'rain', opacity: 0.5)))),
            ActionChip(label: const Text('+ Transition'), onPressed: () => setState(() => _layers.add(StageLayerItem(id: 't_${DateTime.now().microsecondsSinceEpoch}', title: 'Fade', type: StageLayerType.transition, preset: 'fade', opacity: 0.6)))),
          ]),
          for (int i = _layers.length - 1; i >= 0; i--)
            ListTile(
              dense: true,
              selected: _selectedLayerIdx == i,
              title: Text('${i + 1}. ${_layers[i].title} (${_layers[i].type.name})'),
              onTap: () => setState(() => _selectedLayerIdx = i),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(icon: const Icon(Icons.arrow_upward, size: 16), onPressed: i == _layers.length - 1 ? null : () => setState(() { final item = _layers.removeAt(i); _layers.insert(i + 1, item); })),
                IconButton(icon: const Icon(Icons.arrow_downward, size: 16), onPressed: i == 0 ? null : () => setState(() { final item = _layers.removeAt(i); _layers.insert(i - 1, item); })),
                IconButton(icon: Icon(_layers[i].visible ? Icons.visibility : Icons.visibility_off, size: 16), onPressed: () => setState(() => _layers[i].visible = !_layers[i].visible)),
              ]),
            ),
        ]),
      StudioTab.scenes => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FilledButton.icon(onPressed: () async { final p = await _pickFile('image/*'); if (p != null) setState(() { _scene.bgPath = p; _scene.greenBg = false; }); }, icon: const Icon(Icons.image), label: const Text('Pick Background')),
          SwitchListTile(dense: true, title: const Text('Green Screen BG'), value: _scene.greenBg, onChanged: (v) => setState(() => _scene.greenBg = v)),
          _slider('BG Scale', _scene.bgScale, 0.5, 3.0, (v) => _scene.bgScale = v),
          _slider('BG X', _scene.bgDx, -240, 240, (v) => _scene.bgDx = v),
          _slider('BG Y', _scene.bgDy, -160, 160, (v) => _scene.bgDy = v),
          _slider('BG Blur', _scene.bgBlur, 0, 24, (v) => _scene.bgBlur = v),
        ]),
      StudioTab.properties => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SwitchListTile(dense: true, title: const Text('Shadow'), value: c.shadowEnabled, onChanged: (v) => setState(() => c.shadowEnabled = v)),
          _slider('Shadow X', c.shadowDx, -80, 80, (v) => c.shadowDx = v),
          _slider('Shadow Y', c.shadowDy, -80, 80, (v) => c.shadowDy = v),
          _slider('Shadow Opacity', c.shadowOpacity, 0, 1, (v) => c.shadowOpacity = v),
          SwitchListTile(dense: true, title: const Text('Rim Lighting'), value: c.rimLightingEnabled, onChanged: (v) => setState(() => c.rimLightingEnabled = v)),
          Wrap(spacing: 6, children: [
            for (final rc in rimColors)
              ChoiceChip(label: Text(rc.$1), selected: c.rimColor == rc.$2, onSelected: (_) => setState(() => c.rimColor = rc.$2)),
          ]),
          _slider('Rim X', c.rimDx, -50, 50, (v) => c.rimDx = v),
          _slider('Rim Y', c.rimDy, -50, 50, (v) => c.rimDy = v),
          _slider('Rim Opacity', c.rimOpacity, 0, 1, (v) => c.rimOpacity = v),
        ]),
      StudioTab.audio => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FilledButton.icon(onPressed: () async { final p = await _pickFile('audio/*'); if (p != null) setState(() => _audioPath = p); }, icon: const Icon(Icons.audiotrack), label: Text(_audioPath == null ? 'Pick MP3 Audio' : _audioPath!.split('/').last)),
          _slider('Volume', _volume, 0, 1, (v) => _volume = v),
        ]),
      StudioTab.timeline => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Frame: $_frame (${_curSec.toStringAsFixed(1)}s)'),
          _slider('Scrub', _frame.toDouble(), 0, 1800, (v) => _frame = v.round()),
        ]),
      StudioTab.exportTab => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 6, children: [for (final m in [1, 5, 10, 20]) ChoiceChip(label: Text('${m}m'), selected: _exportMinutes == m, onSelected: (_) => setState(() => _exportMinutes = m))]),
          const SizedBox(height: 8),
          FilledButton.icon(onPressed: () => _toast('Export pipeline ready ($_exportMinutes min)'), icon: const Icon(Icons.movie), label: const Text('Export 4K Video')),
          if (_lastSaved.isNotEmpty) Text('Saved: $_lastSaved', style: const TextStyle(fontSize: 11)),
        ]),
    };
  }

  Widget _slider(String label, double val, double min, double max, void Function(double) onSet) => Row(children: [
        SizedBox(width: 96, child: Text('$label: ${val.toStringAsFixed(2)}', style: const TextStyle(fontSize: 11))),
        Expanded(child: Slider(value: val.clamp(min, max), min: min, max: max, onChanged: (v) => setState(() => onSet(v)))),
      ]);
    static Widget _drawCharStatic(StudioCharacter c, bool blink, bool talkOpen, {double t = 0}) {
    final pulse = math.sin(t * 2.4);
    double bob = pulse * 1.5, armLA = 0, armRA = 0, legLA = 0, legRA = 0, headTilt = 0, bodyRot = 0;

    switch (c.action) {
      case ActionPreset.walk || ActionPreset.walkTwo || ActionPreset.carDrive || ActionPreset.carDriveTwo:
        bob = pulse * 5;
        armLA = -pulse * 0.45;
        armRA = pulse * 0.45;
        legLA = pulse * 0.45;
        legRA = -pulse * 0.45;
      case ActionPreset.talkBothHand || ActionPreset.talkBothHandOnly || ActionPreset.playingHand:
        armLA = -0.8 + pulse * 0.35;
        armRA = -0.8 - pulse * 0.35;
      case ActionPreset.talkLeftHand || ActionPreset.talkLeftHandOnly:
        armLA = -0.9 + pulse * 0.35;
      case ActionPreset.talkRightHand:
        armRA = -0.9 + pulse * 0.35;
      case ActionPreset.talkAngry || ActionPreset.talkAngryHandOnly:
        headTilt = 0.08;
        armRA = -1.1 + pulse * 0.4;
      case ActionPreset.leftHandEating:
        armLA = -1.25 + pulse.abs() * 0.25;
      case ActionPreset.rightHandEating:
        armRA = -1.25 + pulse.abs() * 0.25;
      case ActionPreset.headFlip:
        headTilt = pulse * 0.6;
      case ActionPreset.slip:
        bodyRot = -0.85;
        bob = 20;
      case ActionPreset.sleepTwo:
        bodyRot = -1.35;
        bob = 28;
      case ActionPreset.fearFullBody || ActionPreset.scaredFaceOne || ActionPreset.scaredFaceTwo || ActionPreset.scaredFaceThree:
        bob = pulse * 7;
      default:
        break;
    }

    final eyeSlot = blink && c.eyesClosed.path != null ? c.eyesClosed : c.eyes;
    final mouthSlot = c.activeMouth(talkOpen);
    final browSlot = c.activeBrow();

    Widget slotBox(PartSlot s, double w, double h, Color fb, String label) {
      if (!s.visible) return const SizedBox.shrink();
      final child = s.path != null
          ? Image.file(File(s.path!), width: w * s.scaleX, height: h * s.scaleY, fit: BoxFit.contain)
          : (label.isEmpty
              ? const SizedBox.shrink()
              : Container(
                  width: w * s.scaleX,
                  height: h * s.scaleY,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: fb.withOpacity(0.85), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.black)),
                  child: Text(label, style: const TextStyle(fontSize: 8, fontWeight: FontWeight.bold)),
                ));
      return Opacity(opacity: s.opacity.clamp(0.05, 1.0), child: Transform.translate(offset: Offset(s.dx, s.dy), child: Transform.rotate(angle: s.rotation, child: child)));
    }

    return Opacity(
      opacity: c.opacity.clamp(0.05, 1.0),
      child: Transform.translate(
        offset: Offset(c.x, c.y + bob),
        child: Transform.rotate(
          angle: c.rotation * math.pi / 180 + bodyRot,
          child: Transform.scale(
            scaleX: (c.flipLR ? -1 : 1) * c.scaleX,
            scaleY: c.scaleY,
            child: DecoratedBox(
              decoration: BoxDecoration(boxShadow: [
                if (c.shadowEnabled)
                  BoxShadow(color: c.shadowColor.withOpacity(c.shadowOpacity.clamp(0, 1)), blurRadius: 16, offset: Offset(c.shadowDx, c.shadowDy)),
                if (c.rimLightingEnabled)
                  BoxShadow(color: c.rimColor.withOpacity(c.rimOpacity.clamp(0, 1)), blurRadius: 18, spreadRadius: 3, offset: Offset(c.rimDx, c.rimDy)),
              ]),
              child: Stack(alignment: Alignment.center, children: [
                if (c.vehicle.visible) slotBox(c.vehicle, 180, 90, Colors.teal, 'CAR'),
                slotBox(c.hairBack, 92, 92, Colors.brown.shade900, ''),
                Transform.rotate(angle: legLA, child: slotBox(c.leftUpperLeg, 26, 56, Colors.blueGrey, 'L-LEG')),
                Transform.rotate(angle: legRA, child: slotBox(c.rightUpperLeg, 26, 56, Colors.blueGrey, 'R-LEG')),
                Transform.rotate(angle: armLA, child: slotBox(c.leftUpperHand, 26, 52, Colors.indigo, 'L-ARM')),
                slotBox(c.body, 84, 90, Colors.deepPurple, 'BODY'),
                Transform.rotate(
                  angle: headTilt,
                  child: Stack(alignment: Alignment.center, children: [
                    slotBox(c.head, 82, 76, Colors.amber.shade300, 'HEAD'),
                    if (!c.isBackFacing && c.tearLevel > 0.05)
                      Transform.translate(offset: Offset(c.tearDx, c.tearDy - 62), child: Transform.scale(scale: c.tearScale, child: Text('💧 💧', style: TextStyle(fontSize: 9 + c.tearLevel * 6)))),
                    if (!c.isBackFacing && c.sweatLevel > 0.05)
                      Transform.translate(offset: Offset(c.sweatDx + 28, c.sweatDy - 86), child: Transform.scale(scale: c.sweatScale, child: Text('💦', style: TextStyle(fontSize: 11 + c.sweatLevel * 6)))),
                    if (!c.isBackFacing) slotBox(eyeSlot, 54, 22, Colors.transparent, ''),
                    if (!c.isBackFacing) slotBox(browSlot, 58, 16, Colors.transparent, ''),
                    if (!c.isBackFacing) slotBox(mouthSlot, 40, 20, Colors.transparent, ''),
                    slotBox(c.hairFront, 84, 54, Colors.brown.shade700, 'HAIR'),
                  ]),
                ),
                if (c.propR.visible) slotBox(c.propR, 64, 64, Colors.amber, 'PROP-R'),
                if (c.propL.visible) slotBox(c.propL, 64, 64, Colors.cyan, 'PROP-L'),
                Transform.rotate(angle: armRA, child: slotBox(c.rightUpperHand, 26, 52, Colors.indigo, 'R-ARM')),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
class CharacterBuilderScreen extends StatefulWidget {
  final StudioCharacter character;
  final Future<String?> Function() onPickImage;
  const CharacterBuilderScreen({super.key, required this.character, required this.onPickImage});
  @override
  State<CharacterBuilderScreen> createState() => _CharacterBuilderScreenState();
}

class _CharacterBuilderScreenState extends State<CharacterBuilderScreen> {
     late StudioCharacter _draft;
  late TextEditingController _nameCtrl;
  final _history = [];
  String _partKey = 'head';
  bool _showBones = true;

  @override
  void initState() {
    super.initState();
    _draft = StudioCharacter(widget.character.id, widget.character.name, modelType: widget.character.modelType)..applyJson(widget.character.toJson());
    _nameCtrl = TextEditingController(text: _draft.name);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _pushHist() {
    _history.add(_draft.toJson());
    if (_history.length > 30) _history.removeAt(0);
  }

  PartSlot _slot(String k) {
    if (k.startsWith('mouth_')) return _draft.mouths[(int.tryParse(k.split('_').last) ?? 0).clamp(0, 7)];
    if (k.startsWith('brow_')) return _draft.brows[(int.tryParse(k.split('_').last) ?? 0).clamp(0, 7)];
    return switch (k) {
      'body' => _draft.body,
      'hairFront' => _draft.hairFront,
      'hairBack' => _draft.hairBack,
      'rightUpperHand' => _draft.rightUpperHand,
      'leftUpperHand' => _draft.leftUpperHand,
      'rightUpperLeg' => _draft.rightUpperLeg,
      'leftUpperLeg' => _draft.leftUpperLeg,
      'vehicle' => _draft.vehicle,
      'propR' => _draft.propR,
      'propL' => _draft.propL,
      _ => _draft.head,
    };
  }

  @override
  Widget build(BuildContext context) {
    final s = _slot(_partKey);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Character Builder (9:16)'),
        actions: [
          IconButton(icon: const Icon(Icons.undo), onPressed: _history.isEmpty ? null : () => setState(() => _draft.applyJson(_history.removeLast()))),
          FilledButton.icon(
            onPressed: () {
              _draft.name = _nameCtrl.text.trim().isEmpty ? 'Cartoon Char' : _nameCtrl.text.trim();
              Navigator.pop(context, _draft);
            },
            icon: const Icon(Icons.check, size: 16),
            label: const Text('Save'),
          ),
        ],
      ),
      body: Column(children: [
        Padding(padding: const EdgeInsets.all(8), child: TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Character Name', isDense: true))),
        Wrap(spacing: 6, children: [
          for (final t in IndianCharacterModelType.values)
            ChoiceChip(label: Text('${t.label} (${t.allowedPoses.length}V)'), selected: _draft.modelType == t, onSelected: (_) => setState(() => _draft.setModelTypeSafe(t))),
        ]),
        Wrap(spacing: 6, children: [
          for (final p in _draft.allowedPoses)
            ChoiceChip(label: Text(p.label), selected: _draft.viewPose == p, onSelected: (_) => setState(() => _draft.viewPose = p)),
        ]),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 9 / 16,
              child: Container(
                color: const Color(0xFF131A26),
                child: Stack(alignment: Alignment.center, children: [
                  GestureDetector(
                    onPanStart: (_) => _pushHist(),
                    onPanUpdate: (d) => setState(() {
                      s.dx = (s.dx + d.delta.dx).clamp(-180, 180);
                      s.dy = (s.dy + d.delta.dy).clamp(-160, 160);
                    }),
                    child: _StudioWorkspaceState._drawCharStatic(_draft, false, false),
                  ),
                  if (_showBones) IgnorePointer(child: CustomPaint(size: Size.infinite, painter: _RigBonesPainter(c: _draft, selectedKey: _partKey))),
                ]),
              ),
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final k in _StudioWorkspaceState._allPartKeys)
              Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: ChoiceChip(label: Text(k), selected: _partKey == k, onSelected: (_) => setState(() => _partKey = k))),
            for (int i = 0; i < 8; i++)
              Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: ChoiceChip(label: Text('mouth_$i'), selected: _partKey == 'mouth_$i', onSelected: (_) => setState(() => _partKey = 'mouth_$i'))),
            for (int i = 0; i < 8; i++)
              Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: ChoiceChip(label: Text('brow_$i'), selected: _partKey == 'brow_$i', onSelected: (_) => setState(() => _partKey = 'brow_$i'))),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(children: [
            FilledButton.tonalIcon(
              onPressed: () async {
                final p = await widget.onPickImage();
                if (p != null) {
                  _pushHist();
                  setState(() {
                    s.path = p;
                    s.visible = true;
                  });
                }
              },
              icon: const Icon(Icons.upload),
              label: Text('PNG: $_partKey'),
            ),
            const SizedBox(width: 8),
            FilterChip(label: const Text('Bones'), selected: _showBones, onSelected: (v) => setState(() => _showBones = v)),
          ]),
        ),
      ]),
    );
  }
}
class _StudioPathMaskClipper extends CustomClipper<Path> {
  final StudioMaskMode mode;
  final double progress;
  const _StudioPathMaskClipper({required this.mode, required this.progress});

  @override
  Path getClip(Size size) {
    final r = Offset.zero & size;
    return switch (mode) {
      StudioMaskMode.none => Path()..addRect(r),
      StudioMaskMode.circle => Path()..addOval(Rect.fromCircle(center: size.center(Offset.zero), radius: math.min(size.width, size.height) * 0.52 * progress)),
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
  const _RigBonesPainter({required this.c, required this.selectedKey});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2 + c.x, size.height / 2 + c.y);
    final joints = <String, Offset>{
      'head': center + Offset(c.head.dx, c.head.dy * 0.55),
      'body': center + Offset(c.body.dx, c.body.dy * 0.45),
      'leftUpperHand': center + Offset(c.leftUpperHand.dx * 1.2, c.leftUpperHand.dy * 0.7),
      'rightUpperHand': center + Offset(c.rightUpperHand.dx * 1.2, c.rightUpperHand.dy * 0.7),
    };
    final p = Paint()..color = Colors.cyanAccent..strokeWidth = 2.0;
    canvas.drawLine(joints['body']!, joints['head']!, p);
    canvas.drawLine(joints['body']!, joints['leftUpperHand']!, p);
    canvas.drawLine(joints['body']!, joints['rightUpperHand']!, p);
    for (final e in joints.entries) {
      canvas.drawCircle(e.value, e.key == selectedKey ? 7 : 5, Paint()..color = e.key == selectedKey ? Colors.amberAccent : Colors.white);
    }
  }

  @override
  bool shouldRepaint(covariant _RigBonesPainter oldDelegate) => true;
}

class _PathOverlayPainter extends CustomPainter {
  final List<Offset> points;
  final bool highlight;
  const _PathOverlayPainter(this.points, {this.highlight = false});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final c = Offset(size.width / 2, size.height / 2);
    final p = Paint()..color = highlight ? Colors.cyanAccent : Colors.amberAccent..strokeWidth = 2.4..style = PaintingStyle.stroke;
    final path = Path()..moveTo(c.dx + points.first.dx, c.dy + points.first.dy);
    for (int i = 1; i < points.length; i++) path.lineTo(c.dx + points[i].dx, c.dy + points[i].dy);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant _PathOverlayPainter oldDelegate) => true;
}

class _OverlayEffectPainter extends CustomPainter {
  final int frame;
  final String preset;
  const _OverlayEffectPainter({required this.frame, required this.preset});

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
