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
  animations,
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
  animals('Animals', '06_Animals'),
  humans('Humans', '07_Humans'),
  vehicles('Vehicles', '08_Vehicles'),
  assembledRigs('Assembled Rigs', '09_Assembled_Rigs'),
  exports('Exports', '10_Exports');

  final String label, folderName;
  const StudioLibraryFolder(this.label, this.folderName);
}

enum TouchAdjustTool { none, move, scale, stretch }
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
enum ActionCategory { all, movement, talk, lips, hands, emotion, sleep, vehicle }

enum ActionPreset {
  idle('idle', ActionCategory.movement),
  stand('stand', ActionCategory.movement),
  sit('sit', ActionCategory.movement),
  walk('walk', ActionCategory.movement),
  walkTwo('walk two', ActionCategory.movement),
  run('run', ActionCategory.movement),
  animalwalk('animalwalk', ActionCategory.movement),
  birdFlap('bird flap', ActionCategory.movement),
  headFlip('Head flip', ActionCategory.movement),
  slip('slip', ActionCategory.movement),
  lookingAround('looking around', ActionCategory.movement),
  lookingSmallPropLeft('looking at small prop left', ActionCategory.movement),
  lookingSmallPropRight('looking at small prop right', ActionCategory.movement),
  doubt('doubt', ActionCategory.movement),
  talkLips('Talk lips', ActionCategory.talk),
  talkBothHand('talk both hand', ActionCategory.talk),
  talkLeftHand('talk left hand', ActionCategory.talk),
  talkRightHand('talk right hand', ActionCategory.talk),
  talkAngry('talk angry', ActionCategory.talk),
  talkAngryHandOnly('Talk angry hand only', ActionCategory.talk),
  talkBothHandOnly('talk both hand only', ActionCategory.talk),
  talkLeftHandOnly('talk left hand only', ActionCategory.talk),
  lipAEI('Lip a-e-i', ActionCategory.lips),
  lipAngry('lip angry', ActionCategory.lips),
  lipBMP('lip b-m-p', ActionCategory.lips),
  lipCDGK('lip c-d-g-k-n-s-t-x-y-z', ActionCategory.lips),
  lipChShJ('lip ch-sh-j', ActionCategory.lips),
  lipEE('lip ee', ActionCategory.lips),
  lipFV('lip f-v', ActionCategory.lips),
  lipHappy('lip happy', ActionCategory.lips),
  lipIdle('lip idle', ActionCategory.lips),
  lipL('lip l', ActionCategory.lips),
  lipO('lip o', ActionCategory.lips),
  lipQW('lip qw', ActionCategory.lips),
  lipR('lip r', ActionCategory.lips),
  lipSad('lip sad', ActionCategory.lips),
  lipScared('lip scared', ActionCategory.lips),
  lipShocked('lip shocked', ActionCategory.lips),
  lipTH('lip th', ActionCategory.lips),
  lipU('lip u', ActionCategory.lips),
  playingHand('playing hand', ActionCategory.hands),
  leftHandEating('left hand eating', ActionCategory.hands),
  rightHandEating('right hand eating', ActionCategory.hands),
  propOnHeadHands('prop on head hands', ActionCategory.hands),
  eat('eat', ActionCategory.hands),
  drinkTea('drink tea', ActionCategory.hands),
  phoneCall('phone call', ActionCategory.hands),
  digHoe('dig hoe', ActionCategory.hands),
  cutGrass('cut grass', ActionCategory.hands),
  drawWell('draw well', ActionCategory.hands),
  carryBasket('carry basket', ActionCategory.hands),
  pushCart('push cart', ActionCategory.hands),
  breathingHeavy('breathing heavy', ActionCategory.emotion),
  scaredFaceOne('scared face one', ActionCategory.emotion),
  scaredFaceTwo('scared face two', ActionCategory.emotion),
  scaredFaceThree('scared face three', ActionCategory.emotion),
  fearFullBody('fear full body', ActionCategory.emotion),
  sleep('sleep', ActionCategory.sleep),
  sleepTwo('sleep two', ActionCategory.sleep),
  oxCart('ox cart', ActionCategory.vehicle),
  cycle('cycle', ActionCategory.vehicle),
  bikeRide('bike ride', ActionCategory.vehicle),
  carDrive('car drive', ActionCategory.vehicle),
  carDriveTwo('car drive two', ActionCategory.vehicle);

  final String title;
  final ActionCategory category;
  const ActionPreset(this.title, this.category);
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
  const CameraKeyframe({
    required this.frame,
    required this.zoom,
    required this.panX,
    required this.panY,
    this.shake = 0,
  });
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
        'pathPoints': pathPoints.map((p) => {'dx': p.dx, 'dy': p.dy}).toList(),
      };

  factory StageLayerItem.fromJson(Map<String, dynamic> m) {
    final rawPts = m['pathPoints'] as List?;
    final pts = rawPts == null
        ? [const Offset(-70, 0), const Offset(70, 0)]
        : rawPts
            .whereType()
            .map((p) => Offset(
                  (p['dx'] as num?)?.toDouble() ?? 0,
                  (p['dy'] as num?)?.toDouble() ?? 0,
                ))
            .toList();
    return StageLayerItem(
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
      locked: (m['locked'] as bool?) ?? false,
      pathEnabled: (m['pathEnabled'] as bool?) ?? false,
      pathGhost: (m['pathGhost'] as bool?) ?? true,
      pathMode: PathMoveMode.values.firstWhere(
        (e) => e.name == m['pathMode'],
        orElse: () => PathMoveMode.none,
      ),
      pathPoints: pts.isEmpty ? [const Offset(-70, 0), const Offset(70, 0)] : pts,
    );
  }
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

class SceneItem {
  String title;
  String? bgPath;
  bool greenBg;
  double bgScale, bgDx, bgDy, bgBlur;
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
  Widget build(BuildContext context) => MaterialApp(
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
      shadowEnabled = false,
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
      sweatLevel = 0.0,
      tearScale = 1.0,
      tearDx = 0.0,
      tearDy = 0.0,
      sweatScale = 1.0,
      sweatDx = 0.0,
      sweatDy = 0.0,
      brightness = 0.0,
      contrast = 1.0,
      saturation = 1.0,
      shadowDx = 0.0,
      shadowDy = 14.0,
      shadowBlur = 16.0,
      shadowOpacity = 0.55,
      rimDx = 0.0,
      rimDy = -2.0,
      rimBlur = 14.0,
      rimOpacity = 0.55;

  Color shadowColor = Colors.black;
  Color rimColor = Colors.amberAccent;

  final List<Offset> pathPoints = [
    const Offset(-110, 20),
    const Offset(0, -25),
    const Offset(110, 20),
  ];
  Emotion emotion = Emotion.neutral;
  ActionPreset action = ActionPreset.idle;

  final PartSlot hairBack = PartSlot(dy: -74, scaleX: 1.15, scaleY: 1.15);
  final PartSlot head = PartSlot(dy: -68);
  final PartSlot hairFront = PartSlot(dy: -84);
  final PartSlot beard = PartSlot(dy: -46, visible: false);
  final PartSlot eyes = PartSlot(dy: -78);
  final PartSlot eyesClosed = PartSlot(dy: -78);
  final PartSlot body = PartSlot(dy: 10);

  final PartSlot rightUpperHand = PartSlot(dx: 34, dy: 12);
  final PartSlot rightLowerHand = PartSlot(dx: 0, dy: 34);
  final PartSlot leftUpperHand = PartSlot(dx: -34, dy: 12);
  final PartSlot leftLowerHand = PartSlot(dx: 0, dy: 34);

  final PartSlot rightUpperLeg = PartSlot(dx: 24, dy: 52);
  final PartSlot rightLowerLeg = PartSlot(dx: 0, dy: 34);
  final PartSlot leftUpperLeg = PartSlot(dx: -20, dy: 52);
  final PartSlot leftLowerLeg = PartSlot(dx: 0, dy: 34);

  final PartSlot vehicle = PartSlot(dx: 0, dy: 64, scaleX: 1.2, scaleY: 1.2, visible: false);
  final PartSlot propR = PartSlot(dx: 56, dy: 28, visible: false);
  final PartSlot propL = PartSlot(dx: -56, dy: 28, visible: false);
  final PartSlot propMouth = PartSlot(dx: 40, dy: -40, visible: false);

  final List<PartSlot> mouths = List.generate(8, (_) => PartSlot(dy: -50));
  final List<PartSlot> brows = List.generate(8, (_) => PartSlot(dy: -92));
  final Map<String, String?> poseHeadPaths = {}, poseBodyPaths = {}, poseHairBackPaths = {};

  StudioCharacter(this.id, this.name, {this.modelType = IndianCharacterModelType.cutoutPuppet2D});

  List<StudioViewPose> get allowedPoses => modelType.allowedPoses;
  bool get isBackFacing =>
      viewPose == StudioViewPose.back || viewPose == StudioViewPose.threeQuarterBack;

  void setModelTypeSafe(IndianCharacterModelType type) {
    modelType = type;
    if (!allowedPoses.contains(viewPose)) {
      viewPose = StudioViewPose.front;
    }
  }

  PathMoveMode get effectivePathMode => !autoPoseDirection
      ? pathMode
      : switch (viewPose) {
          StudioViewPose.front || StudioViewPose.side => PathMoveMode.horizontal,
          StudioViewPose.threeQuarterFront || StudioViewPose.threeQuarterBack => PathMoveMode.diagonal,
          StudioViewPose.back => PathMoveMode.vertical,
        };

  PartSlot activeMouth(bool talkOpen) {
    if (action == ActionPreset.lipAEI || action == ActionPreset.lipO || action == ActionPreset.lipU) {
      return mouths[1];
    }
    if (action == ActionPreset.lipHappy) return mouths[4];
    if (action == ActionPreset.lipSad) return mouths[5];
    if (action == ActionPreset.lipScared || action == ActionPreset.lipShocked) return mouths[6];
    if (action == ActionPreset.lipAngry || action == ActionPreset.talkAngry) return mouths[2];
    if (emotion == Emotion.silent) return mouths[3];
    if (emotion == Emotion.talk && lipSync) return mouths[talkOpen ? 1 : 0];
    return mouths[emotion.index.clamp(0, 7)];
  }

  PartSlot activeBrow() {
    if (action == ActionPreset.talkAngry || action == ActionPreset.lipAngry) return brows[2];
    if (action == ActionPreset.scaredFaceOne || action == ActionPreset.lipScared) return brows[6];
    return brows[emotion.index.clamp(0, 7)];
  }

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
        'pathLoop': pathLoop,
        'visible': visible,
        'locked': locked,
        'lockScaleXY': lockScaleXY,
        'shadowEnabled': shadowEnabled,
        'rimLightingEnabled': rimLightingEnabled,
        'shadowDx': shadowDx,
        'shadowDy': shadowDy,
        'shadowBlur': shadowBlur,
        'shadowOpacity': shadowOpacity,
        'shadowColor': shadowColor.value,
        'rimDx': rimDx,
        'rimDy': rimDy,
        'rimBlur': rimBlur,
        'rimOpacity': rimOpacity,
        'rimColor': rimColor.value,
        'blinkIntervalFrames': blinkIntervalFrames,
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
        'tearLevel': tearLevel,
        'sweatLevel': sweatLevel,
        'tearScale': tearScale,
        'tearDx': tearDx,
        'tearDy': tearDy,
        'sweatScale': sweatScale,
        'sweatDx': sweatDx,
        'sweatDy': sweatDy,
        'brightness': brightness,
        'contrast': contrast,
        'saturation': saturation,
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
    setModelTypeSafe(modelType);
    final modeName = m['pathMode'] as String?;
    if (modeName != null) {
      pathMode = PathMoveMode.values.firstWhere(
        (e) => e.name == modeName,
        orElse: () => PathMoveMode.none,
      );
    }
    autoPoseDirection = (m['autoPoseDirection'] as bool?) ?? autoPoseDirection;
    pathGhostEnabled = (m['pathGhostEnabled'] as bool?) ?? pathGhostEnabled;
    flipLR = (m['flipLR'] as bool?) ?? flipLR;
    lipSync = (m['lipSync'] as bool?) ?? lipSync;
    autoBlink = (m['autoBlink'] as bool?) ?? autoBlink;
    forceBlink = (m['forceBlink'] as bool?) ?? forceBlink;
    pathLoop = (m['pathLoop'] as bool?) ?? pathLoop;
    visible = (m['visible'] as bool?) ?? visible;
    locked = (m['locked'] as bool?) ?? locked;
    lockScaleXY = (m['lockScaleXY'] as bool?) ?? lockScaleXY;
    shadowEnabled = (m['shadowEnabled'] as bool?) ?? shadowEnabled;
    rimLightingEnabled = (m['rimLightingEnabled'] as bool?) ?? rimLightingEnabled;
    shadowDx = (m['shadowDx'] as num?)?.toDouble() ?? shadowDx;
    shadowDy = (m['shadowDy'] as num?)?.toDouble() ?? shadowDy;
    shadowBlur = (m['shadowBlur'] as num?)?.toDouble() ?? shadowBlur;
    shadowOpacity = (m['shadowOpacity'] as num?)?.toDouble() ?? shadowOpacity;
    if (m['shadowColor'] is int) shadowColor = Color(m['shadowColor'] as int);
    rimDx = (m['rimDx'] as num?)?.toDouble() ?? rimDx;
    rimDy = (m['rimDy'] as num?)?.toDouble() ?? rimDy;
    rimBlur = (m['rimBlur'] as num?)?.toDouble() ?? rimBlur;
    rimOpacity = (m['rimOpacity'] as num?)?.toDouble() ?? rimOpacity;
    if (m['rimColor'] is int) rimColor = Color(m['rimColor'] as int);
    blinkIntervalFrames = (m['blinkIntervalFrames'] as num?)?.toInt() ?? blinkIntervalFrames;
    pathRadius = (m['pathRadius'] as num?)?.toDouble() ?? pathRadius;
    final pts = m['pathPoints'] as List?;
    if (pts != null && pts.isNotEmpty) {
      pathPoints
        ..clear()
        ..addAll(pts.whereType().map((item) => Offset(
              (item['dx'] as num?)?.toDouble() ?? 0,
              (item['dy'] as num?)?.toDouble() ?? 0,
            )));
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
    tearLevel = (m['tearLevel'] as num?)?.toDouble() ?? tearLevel;
    sweatLevel = (m['sweatLevel'] as num?)?.toDouble() ?? sweatLevel;
    tearScale = (m['tearScale'] as num?)?.toDouble() ?? tearScale;
    tearDx = (m['tearDx'] as num?)?.toDouble() ?? tearDx;
    tearDy = (m['tearDy'] as num?)?.toDouble() ?? tearDy;
    sweatScale = (m['sweatScale'] as num?)?.toDouble() ?? sweatScale;
    sweatDx = (m['sweatDx'] as num?)?.toDouble() ?? sweatDx;
    sweatDy = (m['sweatDy'] as num?)?.toDouble() ?? sweatDy;
    brightness = (m['brightness'] as num?)?.toDouble() ?? brightness;
    contrast = (m['contrast'] as num?)?.toDouble() ?? contrast;
    saturation = (m['saturation'] as num?)?.toDouble() ?? saturation;

    hairBack.applyJson(m['hairBack'] as Map<String, dynamic>?);
    head.applyJson(m['head'] as Map<String, dynamic>?);
    hairFront.applyJson(m['hairFront'] as Map<String, dynamic>?);
    beard.applyJson(m['beard'] as Map<String, dynamic>?);
    eyes.applyJson(m['eyes'] as Map<String, dynamic>?);
    eyesClosed.applyJson(m['eyesClosed'] as Map<String, dynamic>?);
    body.applyJson(m['body'] as Map<String, dynamic>?);

    rightUpperHand.applyJson((m['rightUpperHand'] ?? m['armR']) as Map<String, dynamic>?);
    rightLowerHand.applyJson(m['rightLowerHand'] as Map<String, dynamic>?);
    leftUpperHand.applyJson((m['leftUpperHand'] ?? m['armL']) as Map<String, dynamic>?);
    leftLowerHand.applyJson(m['leftLowerHand'] as Map<String, dynamic>?);

    rightUpperLeg.applyJson((m['rightUpperLeg'] ?? m['legR']) as Map<String, dynamic>?);
    rightLowerLeg.applyJson(m['rightLowerLeg'] as Map<String, dynamic>?);
    leftUpperLeg.applyJson((m['leftUpperLeg'] ?? m['legL']) as Map<String, dynamic>?);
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
class StudioWorkspace extends StatefulWidget {
  const StudioWorkspace({super.key});
  @override
  State<StudioWorkspace> createState() => _StudioWorkspaceState();
}
class StudioTrack {
  final String id;
  String label, kind;
  Color color;
  bool visible, locked;
  final List<TimelineClip> clips;
  StudioTrack({
    required this.id, required this.label, required this.kind, required this.color,
    this.visible = true, this.locked = false, List<TimelineClip>? clips,
  }) : clips = clips ?? [];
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
  final TextEditingController _animSearchCtrl = TextEditingController();

  StudioTab _tab = StudioTab.parts;
  ActionCategory _actionCat = ActionCategory.all;
  StudioLibraryFolder _activeFolder = StudioLibraryFolder.assembledRigs;
  TouchAdjustTool _touchTool = TouchAdjustTool.move;

  bool _stageEmptyMode = true,
      _maskEnabled = false,
      _animateMask = false,
      _camAnimEnabled = true,
      _playing = false,
      _rendering = false,
      _showPathOverlay = false,
      _editPathMode = false,
      _loadingFolder = false;

  String? _selectedClipId, _playingAudioPath, _audioPath;
  String _animSearch = '',
      _activeTrack = 'char',
      _audioName = 'None',
      _lastSaved = '',
      _selectedPartKey = 'head';
  StudioMaskMode _maskMode = StudioMaskMode.none;
  double? _stageAspectRatio = 16 / 9;
  double _stageScale = 1.0,
      _maskSize = 0.92,
      _camShake = 0.0,
      _camZoom = 1.0,
      _volume = 0.85;
  Offset _camPan = Offset.zero;
  final int _fps = 30;
  int _frame = 0, _exportMinutes = 1, _selectedChar = 0, _selectedScene = 0, _selectedLayerIdx = 0;
  Timer? _timer;
  final List<String> _undoStack = [];
  Map<String, dynamic> _namedRigs = {}, _customAnimations = {};
  List<FileSystemEntity> _folderFiles = [];
  final List<CameraKeyframe> _camKeys = [
    const CameraKeyframe(frame: 0, zoom: 1.0, panX: 0, panY: 0, shake: 0),
  ];
  final List<CustomKeyPose> _keyPoses = [];
  final List<StudioCharacter> _savedChars = [];
  final List<StudioCharacter> _chars = [];
  final List<SceneItem> _scenes = [SceneItem('Scene 1')];

  final List<StageLayerItem> _layers = [
    StageLayerItem(
      id: 'l_bg',
      title: 'Background',
      type: StageLayerType.bg,
      pathEnabled: false,
      pathMode: PathMoveMode.horizontal,
    ),
    StageLayerItem(
      id: 'l_loop',
      title: 'Birds Loop',
      type: StageLayerType.looper,
      preset: 'birds',
      pathEnabled: false,
      pathMode: PathMoveMode.horizontal,
    ),
    StageLayerItem(
      id: 'l_ov',
      title: 'Rain Overlay',
      type: StageLayerType.overlay,
      preset: 'rain',
      opacity: 0.45,
    ),
    StageLayerItem(
      id: 'l_vfx',
      title: 'Glow VFX',
      type: StageLayerType.vfx,
      preset: 'glow',
      opacity: 0.12,
    ),
    StageLayerItem(
      id: 'l_tr',
      title: 'Fade Transition',
      type: StageLayerType.transition,
      preset: 'fade',
      opacity: 0.0,
    ),
  ];

  

final List<StudioTrack> _tracks = [
  StudioTrack(id: 't_bg', label: 'V1 BG', kind: 'bg', color: Colors.teal, clips: [
    TimelineClip(id: 'bg1', title: 'Scene 1', startSec: 0, durationSec: 12),
  ]),
  StudioTrack(id: 't_prop', label: 'V2 Prop', kind: 'prop', color: Colors.green),
  StudioTrack(id: 't_char', label: 'V3 Char', kind: 'char', color: Colors.orange),
  StudioTrack(id: 't_aud', label: 'A1 Aud', kind: 'audio', color: Colors.blueAccent, clips: [
    TimelineClip(id: 'au1', title: 'None', startSec: 0, durationSec: 12),
  ]),
];

int _activeTrackIdx = 2;
String? _dragTrackId, _dragClipId;
String _dragMode = 'move';
double? _dragStartGlobalY, _dragStartDurationSec;
int _dragOriginRowIdx = 0;

List<TimelineClip> get _bgClips => _tracks.firstWhere((t) => t.kind == 'bg', orElse: () => _tracks.first).clips;
List<TimelineClip> get _propClips => _tracks.firstWhere((t) => t.kind == 'prop', orElse: () => _tracks.first).clips;
List<TimelineClip> get _charClips => _tracks.firstWhere((t) => t.kind == 'char', orElse: () => _tracks.first).clips;
List<TimelineClip> get _audioClips => _tracks.firstWhere((t) => t.kind == 'audio', orElse: () => _tracks.first).clips;

void _addNewTrack({String kind = 'char'}) {
  _pushUndo();
  final n = _tracks.length + 1;
  final palette = [Colors.orange, Colors.purpleAccent, Colors.cyanAccent, Colors.pinkAccent, Colors.amber];
  setState(() {
    _tracks.add(StudioTrack(
      id: 'trk_${DateTime.now().microsecondsSinceEpoch}_$n',
      label: '${kind == 'audio' ? 'A' : 'V'}$n ${kind.toUpperCase()}',
      kind: kind,
      color: palette[(n - 1) % palette.length],
    ));
    _activeTrackIdx = _tracks.length - 1;
  });
}

void _addTracksBatch(int count) {
  for (int i = 0; i < count; i++) _addNewTrack(kind: (i % 4 == 3) ? 'audio' : 'char');
}
  

  StudioCharacter get _c => _chars.isEmpty
      ? StudioCharacter('empty', 'Empty')
      : _chars[_selectedChar.clamp(0, _chars.length - 1)];
  SceneItem get _scene => _scenes[_selectedScene.clamp(0, _scenes.length - 1)];
  StageLayerItem get _activeLayer => _layers[_selectedLayerIdx.clamp(0, _layers.length - 1)];
  double get _curSec => _frame / _fps;

  @override
  void initState() {
    super.initState();
    _loadCustomAnimations();
    _refreshFolderFiles();
    _loadSavedRigsFromDisk();
  }

  void _toast(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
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
      final files = dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.toLowerCase().endsWith('.json'))
          .toList()
        ..sort((a, b) => b.path.compareTo(a.path));
      final loaded = <StudioCharacter>[];
      for (final f in files) {
        final raw = jsonDecode(await f.readAsString());
        if (raw is Map<String, dynamic> && raw.containsKey('head')) {
          final ch = StudioCharacter(
            raw['id']?.toString() ?? f.uri.pathSegments.last,
            raw['name']?.toString() ?? f.uri.pathSegments.last.replaceAll('.json', ''),
          )..applyJson(raw);
          loaded.add(ch);
        }
      }
      if (mounted) setState(() => _savedChars..clear()..addAll(loaded));
    } catch (_) {}
  }

  Future<void> _openCharacterBuilder({
    bool createNew = true,
    IndianCharacterModelType? defaultType,
  }) async {
    final type = defaultType ??
        (_chars.isEmpty ? IndianCharacterModelType.cutoutPuppet2D : _c.modelType);
    final base = createNew
        ? StudioCharacter(
            'char_${DateTime.now().millisecondsSinceEpoch}',
            'Character ${_savedChars.length + _chars.length + 1}',
            modelType: type,
          )
        : (StudioCharacter(_c.id, _c.name, modelType: _c.modelType)..applyJson(_c.toJson()));
    final result = await Navigator.of(context).push<StudioCharacter>(
      MaterialPageRoute(
        builder: (_) => CharacterBuilderScreen(
          character: base,
          onPickImage: () => _pickFile('image/*'),
        ),
      ),
    );
    if (result == null) return;
    final dir = await _folderDir(StudioLibraryFolder.assembledRigs);
    final file = File('${dir.path}/${result.name.replaceAll(' ', '_')}_${result.id}.json');
    await file.writeAsString(jsonEncode(result.toJson()));
    _pushUndo();
    setState(() {
      _savedChars.removeWhere((s) => s.id == result.id);
      _savedChars.insert(
        0,
        StudioCharacter(result.id, result.name, modelType: result.modelType)
          ..applyJson(result.toJson()),
      );
      _stageEmptyMode = false;
      if (createNew || _chars.isEmpty) {
        final copy = StudioCharacter(
          'stage_${DateTime.now().microsecondsSinceEpoch}',
          result.name,
          modelType: result.modelType,
        )..applyJson(result.toJson());
        copy.x = ((_chars.length % 3) - 1) * 55.0;
        copy.y = 0;
        copy.visible = true;
        copy.locked = false;
        _chars.add(copy);
        _selectedChar = _chars.length - 1;
        if (!_layers.any((l) => l.type == StageLayerType.character)) {
          _layers.add(StageLayerItem(
            id: 'l_char_${DateTime.now().microsecondsSinceEpoch}',
            title: 'Characters',
            type: StageLayerType.character,
          ));
        }
        final cid = 'ch_${copy.id}';
        _charClips.add(TimelineClip(
          id: cid,
          title: copy.name,
          startSec: _curSec,
          durationSec: 15,
          charId: copy.id,
          poseOverride: copy.viewPose,
          actionOverride: copy.action,
        ));
        _selectedClipId = cid;
      } else {
        _chars[_selectedChar.clamp(0, _chars.length - 1)]
          ..name = result.name
          ..applyJson(result.toJson());
      }
      _lastSaved = file.path;
    });
    await _refreshFolderFiles();
    _toast('Saved & added to Video Studio');
  }
    Future<File> _customAnimFile() async =>
      File('${(await _folderDir(StudioLibraryFolder.animations)).path}/custom_animations.json');

  Future<void> _loadCustomAnimations() async {
    try {
      final f = await _customAnimFile();
      if (!await f.exists()) return;
      final raw = jsonDecode(await f.readAsString());
      if (raw is Map && mounted) {
        setState(() => _customAnimations = Map<String, dynamic>.from(raw));
      }
    } catch (_) {}
  }

  Future<void> _saveCustomAnimationDialog() async {
    final ctrl = TextEditingController(text: '${_c.action.name}_custom');
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Save Custom Animation'),
        content: TextField(controller: ctrl),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              _customAnimations[name] = {
                'action': _c.action.name,
                'pathMode': _c.pathMode.name,
                'autoPoseDirection': _c.autoPoseDirection,
                'pathLoop': _c.pathLoop,
                'pathRadius': _c.pathRadius,
                'speed': _c.speed,
                'flipLR': _c.flipLR,
                'emotion': _c.emotion.name,
                'pathPoints': _c.pathPoints.map((p) => {'dx': p.dx, 'dy': p.dy}).toList(),
              };
              final f = await _customAnimFile();
              await f.writeAsString(jsonEncode(_customAnimations));
              if (mounted) {
                Navigator.pop(context);
                setState(() {});
                await _refreshFolderFiles();
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _applyCustomAnimation(String name) {
    final raw = _customAnimations[name];
    if (raw is! Map) return;
    final m = Map<String, dynamic>.from(raw);
    _pushUndo();
    setState(() {
      _c.action = ActionPreset.values.firstWhere(
        (e) => e.name == m['action'],
        orElse: () => _c.action,
      );
      _c.pathMode = PathMoveMode.values.firstWhere(
        (e) => e.name == m['pathMode'],
        orElse: () => _c.pathMode,
      );
      _c.autoPoseDirection = (m['autoPoseDirection'] as bool?) ?? false;
      _c.pathLoop = (m['pathLoop'] as bool?) ?? true;
      _c.pathRadius = (m['pathRadius'] as num?)?.toDouble() ?? _c.pathRadius;
      _c.speed = (m['speed'] as num?)?.toDouble() ?? _c.speed;
      _c.flipLR = (m['flipLR'] as bool?) ?? _c.flipLR;
      _c.emotion = Emotion.values.firstWhere(
        (e) => e.name == m['emotion'],
        orElse: () => _c.emotion,
      );
    });
  }

  void _captureCharKeyframe() {
    _pushUndo();
    _keyPoses.removeWhere((k) => k.frame == _frame);
    _keyPoses.add(CustomKeyPose(frame: _frame, poseData: {
      'action': _c.action.name,
      'x': _c.x,
      'y': _c.y,
      'scaleX': _c.scaleX,
      'scaleY': _c.scaleY,
      'rotation': _c.rotation,
    }));
    _keyPoses.sort((a, b) => a.frame.compareTo(b.frame));
    setState(() {});
  }

  void _addCameraKeyframe() {
    _camKeys.removeWhere((k) => k.frame == _frame);
    _camKeys.add(CameraKeyframe(
      frame: _frame,
      zoom: _camZoom,
      panX: _camPan.dx,
      panY: _camPan.dy,
      shake: _camShake,
    ));
    _camKeys.sort((a, b) => a.frame.compareTo(b.frame));
    setState(() {});
  }

  CameraKeyframe _effectiveCameraAtFrame(int frame) {
    if (!_camAnimEnabled || _camKeys.isEmpty) {
      return CameraKeyframe(
        frame: frame,
        zoom: _camZoom,
        panX: _camPan.dx,
        panY: _camPan.dy,
        shake: _camShake,
      );
    }
    if (_camKeys.length == 1 || frame <= _camKeys.first.frame) return _camKeys.first;
    if (frame >= _camKeys.last.frame) return _camKeys.last;
    for (int i = 0; i < _camKeys.length - 1; i++) {
      final a = _camKeys[i], b = _camKeys[i + 1];
      if (frame >= a.frame && frame <= b.frame) {
        final t = ((frame - a.frame) / math.max(1, b.frame - a.frame)).clamp(0.0, 1.0);
        return CameraKeyframe(
          frame: frame,
          zoom: ui.lerpDouble(a.zoom, b.zoom, t) ?? a.zoom,
          panX: ui.lerpDouble(a.panX, b.panX, t) ?? a.panX,
          panY: ui.lerpDouble(a.panY, b.panY, t) ?? a.panY,
          shake: ui.lerpDouble(a.shake, b.shake, t) ?? a.shake,
        );
      }
    }
    return _camKeys.last;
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

  Future<void> _importIntoActiveFolder() async {
    final mime = switch (_activeFolder) {
      StudioLibraryFolder.audio => 'audio/*',
      StudioLibraryFolder.exports ||
      StudioLibraryFolder.animations ||
      StudioLibraryFolder.assembledRigs =>
        '*/*',
      _ => 'image/*',
    };
    final picked = await _pickFile(mime);
    if (picked == null) return;
    final src = File(picked);
    if (!await src.exists()) return;
    final dir = await _folderDir(_activeFolder);
    await src.copy('${dir.path}/${picked.split('/').last}');
    await _refreshFolderFiles();
    await _loadSavedRigsFromDisk();
  }

  void _addSavedCharacterToStage(StudioCharacter source) {
    _pushUndo();
    final copy = StudioCharacter(
      'stage_${DateTime.now().microsecondsSinceEpoch}',
      source.name,
      modelType: source.modelType,
    )..applyJson(source.toJson());
    copy.x = ((_chars.length % 3) - 1) * 55.0;
    copy.y = 0;
    copy.visible = true;
    copy.locked = false;
    setState(() {
      _stageEmptyMode = false;
      _chars.add(copy);
      _selectedChar = _chars.length - 1;
      if (!_layers.any((l) => l.type == StageLayerType.character)) {
        _layers.add(StageLayerItem(
          id: 'l_char_${DateTime.now().microsecondsSinceEpoch}',
          title: 'Characters',
          type: StageLayerType.character,
        ));
      }
      final cid = 'ch_${copy.id}';
      _charClips.add(TimelineClip(
        id: cid,
        title: copy.name,
        startSec: _charClips.isEmpty ? 0.0 : _charClips.last.startSec,
        durationSec: 15,
        charId: copy.id,
        poseOverride: copy.viewPose,
        actionOverride: copy.action,
      ));
      _selectedClipId = cid;
    });
  }

  void _deleteCharacterById(String id) {
    final idx = _chars.indexWhere((c) => c.id == id);
    if (idx == -1) return;
    _pushUndo();
    setState(() {
      _chars.removeAt(idx);
      _charClips.removeWhere((cl) => cl.charId == id);
      _selectedChar = _chars.isEmpty ? 0 : idx.clamp(0, _chars.length - 1);
    });
  }

  void _deleteSelectedCharacter() {
    if (_chars.isNotEmpty) {
      _deleteCharacterById(_chars[_selectedChar.clamp(0, _chars.length - 1)].id);
    }
  }

  void _clearStageToEmpty() {
    _pushUndo();
    setState(() {
      _stageEmptyMode = true;
      _chars.clear();
      _charClips.clear();
      _selectedChar = 0;
    });
  }

  Future<void> _useFolderEntity(FileSystemEntity entity) async {
    if (entity is! File) return;
    if (entity.path.toLowerCase().endsWith('.json')) {
      try {
        final data = jsonDecode(await entity.readAsString());
        if (data is Map<String, dynamic> && data.containsKey('head')) {
          _addSavedCharacterToStage(
            StudioCharacter(
              'rig_${DateTime.now().microsecondsSinceEpoch}',
              entity.path.split('/').last.replaceAll('.json', ''),
            )..applyJson(data),
          );
        }
      } catch (e) {
        _toast('JSON error: $e');
      }
      return;
    }
    _pushUndo();
    setState(() {
      _stageEmptyMode = false;
      if (_activeFolder == StudioLibraryFolder.backgrounds) {
        _scene.bgPath = entity.path;
        _scene.greenBg = false;
        final cl = _activeClip('bg');
        if (cl != null) {
          cl.path = entity.path;
          cl.greenBg = false;
          cl.title = entity.path.split('/').last;
        }
        return;
      }
      if (_activeFolder == StudioLibraryFolder.audio) {
        _audioPath = entity.path;
        _audioName = entity.path.split('/').last;
        final cl = _activeClip('audio');
        if (cl != null) {
          cl.path = entity.path;
          cl.title = _audioName;
        }
        return;
      }
      if (_chars.isEmpty) _chars.add(StudioCharacter('c1', 'Character 1'));
      if (_activeFolder == StudioLibraryFolder.props) {
        _c.propR.path = entity.path;
        _c.propR.visible = true;
      } else if (_activeFolder == StudioLibraryFolder.vehicles) {
        _c.vehicle.path = entity.path;
        _c.vehicle.visible = true;
      } else {
        _slotByKey(_c, _selectedPartKey).path = entity.path;
        _slotByKey(_c, _selectedPartKey).visible = true;
      }
    });
  }

  void _pushUndo() {
    _undoStack.add(jsonEncode({
      'frame': _frame,
      'selectedChar': _selectedChar,
      'selectedLayerIdx': _selectedLayerIdx,
      'chars': _chars.map((e) => e.toJson()).toList(),
      'layers': _layers.map((e) => e.toJson()).toList(),
      'bgPath': _scene.bgPath,
      'greenBg': _scene.greenBg,
      'bgClips': _bgClips.map((e) => e.toJson()).toList(),
      'charClips': _charClips.map((e) => e.toJson()).toList(),
      'audioClips': _audioClips.map((e) => e.toJson()).toList(),
    }));
    if (_undoStack.length > 50) _undoStack.removeAt(0);
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    final snap = jsonDecode(_undoStack.removeLast()) as Map<String, dynamic>;
    setState(() {
      _frame = (snap['frame'] as num?)?.toInt() ?? _frame;
      _scene.bgPath = snap['bgPath'] as String? ?? _scene.bgPath;
      _scene.greenBg = (snap['greenBg'] as bool?) ?? _scene.greenBg;
      final lRaw = snap['layers'] as List?;
      if (lRaw != null && lRaw.isNotEmpty) {
        _layers
          ..clear()
          ..addAll(lRaw
              .whereType()
              .map((e) => StageLayerItem.fromJson(Map<String, dynamic>.from(e))));
        _selectedLayerIdx =
            ((snap['selectedLayerIdx'] as num?)?.toInt() ?? 0).clamp(0, _layers.length - 1);
      }
      List<TimelineClip> rc(String k, List<TimelineClip> fb) =>
          (snap[k] as List?)
              ?.whereType()
              .map((e) => TimelineClip.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          fb;
      _bgClips..clear()..addAll(rc('bgClips', _bgClips));
      _charClips..clear()..addAll(rc('charClips', _charClips));
      _audioClips..clear()..addAll(rc('audioClips', _audioClips));
        List<TimelineClip> _clipsForTrack(String tr) {
    if (_activeTrackIdx >= 0 && _activeTrackIdx < _tracks.length && _tracks[_activeTrackIdx].kind == tr) {
      return _tracks[_activeTrackIdx].clips;
    }
    return _tracks.firstWhere((t) => t.kind == tr, orElse: () => _tracks.first).clips;
        }
      
        _chars
          ..clear()
          ..addAll(List.generate(list.length, (i) {
            final m = Map<String, dynamic>.from(list[i] as Map);
            return StudioCharacter(
              (m['id'] as String?) ?? 'c${i + 1}',
              (m['name'] as String?) ?? 'Hero ${i + 1}',
            )..applyJson(m);
          }));
        _selectedChar =
            ((snap['selectedChar'] as num?)?.toInt() ?? 0).clamp(0, math.max(0, _chars.length - 1));
      }
    });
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
      _stageEmptyMode = false;
      _layers.add(StageLayerItem(
        id: 'lyr_${DateTime.now().microsecondsSinceEpoch}',
        title: title,
        type: type,
        preset: preset,
        path: path,
        opacity: type == StageLayerType.overlay ? 0.5 : 1.0,
        pathEnabled: type == StageLayerType.object || type == StageLayerType.looper,
        pathMode: PathMoveMode.horizontal,
      ));
      _selectedLayerIdx = _layers.length - 1;
    });
  }
    List<TimelineClip> _clipsForTrack(String tr) =>
      tr == 'bg' ? _bgClips : (tr == 'audio' ? _audioClips : _charClips);

  TimelineClip? _findClipAtSec(List<TimelineClip> clips, double sec) {
    for (final cl in clips) {
      if (sec >= cl.startSec && sec <= cl.endSec) return cl;
    }
    return null;
  }

  TimelineClip? _activeClip(String tr) {
    final clips = _clipsForTrack(tr);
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
    if (idx == -1) return;
    _pushUndo();
    final t = clips[idx];
    setState(() {
      t.durationSec = _curSec - t.startSec;
      final r = TimelineClip(
        id: '${_activeTrack}_${DateTime.now().microsecondsSinceEpoch}',
        title: '${t.title} (Cut)',
        startSec: _curSec,
        durationSec: t.endSec - _curSec,
        path: t.path,
        greenBg: t.greenBg,
        charId: t.charId,
        poseOverride: t.poseOverride,
        actionOverride: t.actionOverride,
      );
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
    final cl = _activeClip(_activeTrack);
    if (cl == null) return;
    _pushUndo();
    setState(() {
      clips.removeWhere((c) => c.id == cl.id);
      if (clips.isEmpty) {
        clips.add(TimelineClip(
          id: '${_activeTrack}_empty',
          title: 'Empty',
          startSec: 0,
          durationSec: 10,
          greenBg: true,
        ));
      }
      _selectedClipId = clips.first.id;
    });
  }

  Future<void> _replaceSelectedClip() async {
    final cl = _activeClip(_activeTrack);
    if (cl == null) return;
    if (_activeTrack == 'bg') {
      final p = await _pickFile('image/*');
      if (p != null) {
        _pushUndo();
        setState(() {
          cl.path = p;
          cl.greenBg = false;
          cl.title = p.split('/').last;
          _scene.bgPath = p;
          _scene.greenBg = false;
        });
      }
    } else if (_activeTrack == 'audio') {
      final p = await _pickFile('audio/*');
      if (p != null) {
        _pushUndo();
        final n = p.split('/').last;
        setState(() {
          cl.path = p;
          cl.title = n;
          _audioPath = p;
          _audioName = n;
        });
      }
    } else if (_chars.isNotEmpty) {
      _pushUndo();
      setState(() {
        cl.charId = _c.id;
        cl.title = '${_c.name} [${_c.viewPose.label}]';
        cl.poseOverride = _c.viewPose;
        cl.actionOverride = _c.action;
      });
    }
  }

  Future<void> _addNextClip() async {
    final clips = _clipsForTrack(_activeTrack);
    double s = 0;
    for (final cl in clips) {
      if (cl.endSec > s) s = cl.endSec;
    }
    final mime = _activeTrack == 'bg' ? 'image/*' : (_activeTrack == 'audio' ? 'audio/*' : null);
    final p = mime == null ? null : await _pickFile(mime);
    if (mime != null && p == null) return;
    _pushUndo();
    setState(() {
      _stageEmptyMode = false;
      final nc = TimelineClip(
        id: '${_activeTrack}_${DateTime.now().microsecondsSinceEpoch}',
        title: p != null
            ? p.split('/').last
            : (_chars.isEmpty ? 'Char' : '${_c.name} [${_c.viewPose.label}]'),
        startSec: s,
        durationSec: _activeTrack == 'audio' ? 12 : 10,
        path: p,
        charId: _activeTrack == 'char' && _chars.isNotEmpty ? _c.id : null,
        poseOverride: _activeTrack == 'char' && _chars.isNotEmpty ? _c.viewPose : null,
        actionOverride: _activeTrack == 'char' && _chars.isNotEmpty ? _c.action : null,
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
    if (key.startsWith('mouth_')) {
      return c.mouths[(int.tryParse(key.split('_').last) ?? 0).clamp(0, 7)];
    }
    if (key.startsWith('brow_')) {
      return c.brows[(int.tryParse(key.split('_').last) ?? 0).clamp(0, 7)];
    }
    return switch (key) {
      'hairBack' => c.hairBack,
      'hairFront' => c.hairFront,
      'beard' => c.beard,
      'eyes' => c.eyes,
      'eyesClosed' => c.eyesClosed,
      'body' => c.body,
      'rightUpperHand' || 'armR' => c.rightUpperHand,
      'rightLowerHand' => c.rightLowerHand,
      'leftUpperHand' || 'armL' => c.leftUpperHand,
      'leftLowerHand' => c.leftLowerHand,
      'rightUpperLeg' || 'legR' => c.rightUpperLeg,
      'rightLowerLeg' => c.rightLowerLeg,
      'leftUpperLeg' || 'legL' => c.leftUpperLeg,
      'leftLowerLeg' => c.leftLowerLeg,
      'vehicle' => c.vehicle,
      'propR' => c.propR,
      'propL' => c.propL,
      'propMouth' => c.propMouth,
      _ => c.head,
    };
  }

  Future<void> _attachPart(String key) async {
    final p = await _pickFile('image/*');
    if (p == null) return;
    _pushUndo();
    setState(() {
      _selectedPartKey = key;
      final s = _slotByKey(_c, key);
      s.path = p;
      s.visible = true;
    });
  }

  Future<File> _rigSaveFile() async => File(
        '${(await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory()).path}/my_toon_studio_rig.json',
      );

  Future<void> _saveRigJson() async {
    final f = await _rigSaveFile();
    await f.writeAsString(jsonEncode({
      'scene': _scene.title,
      'characters': _chars.map((e) => e.toJson()).toList(),
      'layers': _layers.map((e) => e.toJson()).toList(),
      'namedRigs': _namedRigs,
    }));
    setState(() => _lastSaved = f.path);
    _toast('Saved');
  }

  Future<void> _saveAssembledRigToFolder() async {
    if (_chars.isEmpty) return;
    final dir = await _folderDir(StudioLibraryFolder.assembledRigs);
    final f = File('${dir.path}/${_c.name.replaceAll(' ', '_')}_${DateTime.now().millisecondsSinceEpoch}.json');
    await f.writeAsString(jsonEncode(_c.toJson()));
    await _snapshotPng();
    await _refreshFolderFiles();
    await _loadSavedRigsFromDisk();
    setState(() => _lastSaved = f.path);
  }

  Future<void> _saveNamedRigDialog() async {
    if (_chars.isEmpty) return;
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
              final n = ctrl.text.trim();
              if (n.isEmpty) return;
              _namedRigs[n] = _c.toJson();
              await _saveRigJson();
              if (mounted) {
                Navigator.pop(context);
                setState(() {});
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  double _actionStep(ActionPreset a) => switch (a) {
        ActionPreset.run => 2.8,
        ActionPreset.walk ||
        ActionPreset.walkTwo ||
        ActionPreset.pushCart ||
        ActionPreset.animalwalk =>
          1.35,
        ActionPreset.cycle => 2.2,
        ActionPreset.bikeRide => 2.9,
        ActionPreset.carDrive || ActionPreset.carDriveTwo => 3.6,
        ActionPreset.oxCart => 1.1,
        ActionPreset.birdFlap => 1.8,
        _ => 0.0,
      };

  void _stepPathAnimation(StudioCharacter c, int frame) {
    if (!c.visible || c.locked || !c.pathLoop || _editPathMode) return;
    final mode = c.effectivePathMode;
    final step = (_actionStep(c.action) > 0 ? _actionStep(c.action) : 1.2) * c.speed;
    if (mode == PathMoveMode.none) return;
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

  void _stepLayerPath(StageLayerItem lyr, int frame) {
    if (!lyr.visible || lyr.locked || !lyr.pathEnabled || _editPathMode) return;
    const step = 1.2;
    switch (lyr.pathMode) {
      case PathMoveMode.none:
        break;
      case PathMoveMode.horizontal:
        lyr.dx += step;
        if (lyr.dx > 160) lyr.dx = -160;
      case PathMoveMode.vertical:
        lyr.dy -= step;
        if (lyr.dy < -110) lyr.dy = 110;
      case PathMoveMode.up:
        lyr.dy -= step;
        if (lyr.dy < -110) lyr.dy = 110;
      case PathMoveMode.down:
        lyr.dy += step;
        if (lyr.dy > 110) lyr.dy = -110;
      case PathMoveMode.diagonal:
        lyr.dx += step * 0.8;
        lyr.dy -= step * 0.4;
        if (lyr.dx > 160 || lyr.dy < -110) {
          lyr.dx = -140;
          lyr.dy = 90;
        }
      case PathMoveMode.circle:
        final a = frame * 0.04;
        lyr.dx = math.cos(a) * 55;
        lyr.dy = math.sin(a) * 32;
      case PathMoveMode.waypoints:
        if (lyr.pathPoints.length >= 2) {
          final n = lyr.pathPoints.length;
          final p = (frame * 0.015) % n;
          final i0 = p.floor() % n;
          final i1 = (i0 + 1) % n;
          final f = p - p.floor();
          lyr.dx = lyr.pathPoints[i0].dx + (lyr.pathPoints[i1].dx - lyr.pathPoints[i0].dx) * f;
          lyr.dy = lyr.pathPoints[i0].dy + (lyr.pathPoints[i1].dy - lyr.pathPoints[i0].dy) * f;
        }
    }
  }

  Future<void> _syncAudioForSec(double sec) async {
    final path = _findClipAtSec(_audioClips, sec)?.path ?? _audioPath;
    if (path == null || path == _playingAudioPath) return;
    _playingAudioPath = path;
    try {
      await _channel.invokeMethod('playAudio', {'path': path, 'volume': _volume});
    } catch (_) {}
  }

  void _startTimerLoop() {
    _timer?.cancel();
    _timer = Timer.periodic(Duration(milliseconds: (1000 / _fps).round().clamp(16, 100)), (_) async {
      setState(() {
        _frame++;
        for (final lyr in _layers) {
          _stepLayerPath(lyr, _frame);
        }
        if (_findClipAtSec(_charClips, _curSec) != null) {
          for (final c in _chars) {
            _stepPathAnimation(c, _frame);
          }
        }
      });
      await _syncAudioForSec(_curSec);
    });
  }

  Future<void> _togglePlay() async {
    if (_playing) {
      _timer?.cancel();
      _playingAudioPath = null;
      try {
        await _channel.invokeMethod('pauseAudio');
      } catch (_) {}
      setState(() => _playing = false);
      return;
    }
    await _syncAudioForSec(_curSec);
    setState(() => _playing = true);
    _startTimerLoop();
  }

  Future<void> _stopPlayback() async {
    _timer?.cancel();
    _playingAudioPath = null;
    try {
      await _channel.invokeMethod('pauseAudio');
    } catch (_) {}
    setState(() {
      _playing = false;
      _frame = 0;
    });
  }

  void _stepFrame(int deltaFrames) =>
      setState(() => _frame = (_frame + deltaFrames).clamp(0, _exportMinutes * 60 * _fps));

  Future<void> _snapshotPng() async {
    try {
      final b = _stageKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (b == null) return;
      final img = await b.toImage(pixelRatio: 2.0);
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return;
      final name = 'my_toon_${DateTime.now().millisecondsSinceEpoch}.png';
      final f = File('${(await getTemporaryDirectory()).path}/$name')
        ..writeAsBytesSync(bytes.buffer.asUint8List());
      final saved = await _channel.invokeMethod<String>(
        'savePngToGallery',
        {'path': f.path, 'name': name},
      );
      setState(() => _lastSaved = saved ?? 'Pictures/MyToonStudio/$name');
      _toast('PNG saved');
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
        setState(() {
          _frame++;
          for (final lyr in _layers) {
            _stepLayerPath(lyr, _frame);
          }
          for (final c in _chars) {
            _stepPathAnimation(c, _frame);
          }
        });
        await WidgetsBinding.instance.endOfFrame;
        final img = await b.toImage(pixelRatio: 1.2);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        if (bytes != null) {
          final f = File('${dir.path}/frame_${i.toString().padLeft(4, '0')}.png')
            ..writeAsBytesSync(bytes.buffer.asUint8List());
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
      _toast('MP4 exported');
    } catch (e) {
      _toast('MP4 error: $e');
    } finally {
      setState(() {
        _rendering = false;
        _playing = false;
      });
    }
  }

  String _fmtSec(int sec) =>
      '${(sec ~/ 60).toString().padLeft(2, '0')}:${(sec % 60).toString().padLeft(2, '0')}';

  @override
  void dispose() {
    _timer?.cancel();
    _animSearchCtrl.dispose();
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
    final blink =
        c.forceBlink || (c.autoBlink && (_frame % c.blinkIntervalFrames.clamp(20, 300) < 6));
    final totalSec = (_exportMinutes * 60).toDouble();
    final curSec = _curSec.clamp(0.0, totalSec);
    final activeBg = _findClipAtSec(_bgClips, curSec);
    final activeCharClip = _stageEmptyMode ? null : _findClipAtSec(_charClips, curSec);
    final cam = _effectiveCameraAtFrame(_frame);
    final shakeX = cam.shake > 0 ? math.sin(_frame * 1.9) * cam.shake * 8 : 0.0;
    final shakeY = cam.shake > 0 ? math.cos(_frame * 2.3) * cam.shake * 6 : 0.0;
    final maskProgress = _animateMask
        ? (0.35 + 0.65 * ((math.sin(_frame * 0.06) + 1) * 0.5)) * _maskSize
        : _maskSize;

    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          CustomPaint(size: const Size(26, 26), painter: _ToonStudioLogoPainter()),
          const SizedBox(width: 8),
          const Flexible(child: Text('Video Studio', overflow: TextOverflow.ellipsis)),
        ]),
        actions: [
          FilledButton.tonalIcon(
            onPressed: () => _openCharacterBuilder(createNew: true),
            icon: const Icon(Icons.person_add_alt_1, size: 16),
            label: const Text('New Char (9:16)', style: TextStyle(fontSize: 11)),
          ),
          IconButton(
            onPressed: _chars.isEmpty ? null : () => _openCharacterBuilder(createNew: false),
            icon: const Icon(Icons.edit),
          ),
          IconButton(onPressed: _undoStack.isEmpty ? null : _undo, icon: const Icon(Icons.undo)),
          IconButton(onPressed: _saveRigJson, icon: const Icon(Icons.save)),
        ],
      ),
      body: Column(children: [
        SizedBox(
          height: 32,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            children: [
              for (int i = 0; i < _chars.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    label: Text('V${i + 1}: ${_chars[i].name}', style: const TextStyle(fontSize: 10)),
                    selected: _selectedChar == i,
                    onSelected: (_) => setState(() {
                      _selectedChar = i;
                      final m = _charClips.where((cl) => cl.charId == _chars[i].id).toList();
                      if (m.isNotEmpty) _selectedClipId = m.first.id;
                    }),
                  ),
                ),
              for (final sc in _savedChars)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: ActionChip(
                    visualDensity: VisualDensity.compact,
                    avatar: const Icon(Icons.add, size: 13),
                    label: Text('Add ${sc.name}', style: const TextStyle(fontSize: 10)),
                    onPressed: () => _addSavedCharacterToStage(sc),
                  ),
                ),
              ActionChip(
                visualDensity: VisualDensity.compact,
                label: const Text('Del Char', style: TextStyle(fontSize: 10)),
                onPressed: _chars.isEmpty ? null : _deleteSelectedCharacter,
              ),
              ActionChip(
                visualDensity: VisualDensity.compact,
                label: const Text('Clear Stage', style: TextStyle(fontSize: 10)),
                onPressed: _clearStageToEmpty,
              ),
            ],
          ),
        ),
        SizedBox(
          height: 32,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            children: [
              for (final p in [
                ('16:9', 16 / 9),
                ('9:16', 9 / 16),
                ('4:3', 4 / 3),
                ('1:1', 1.0),
                ('Free', null),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(p.$1, style: const TextStyle(fontSize: 10)),
                    selected: _stageAspectRatio == p.$2,
                    onSelected: (_) => setState(() => _stageAspectRatio = p.$2),
                  ),
                ),
              SizedBox(
                width: 110,
                child: Slider(
                  value: _stageScale.clamp(0.45, 1.0),
                  min: 0.45,
                  max: 1.0,
                  onChanged: (v) => setState(() => _stageScale = v),
                ),
              ),
              Center(
                child: Text('${(_stageScale * 100).round()}%', style: const TextStyle(fontSize: 10)),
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
                    label: Text(tab.name == 'animations' ? 'Animations' : tab.name),
                    selected: _tab == tab,
                    onSelected: (_) => setState(() => _tab = tab),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Center(
            child: FractionallySizedBox(
              widthFactor: _stageScale.clamp(0.45, 1.0),
              child: _stageAspectRatio == null
                  ? SizedBox(
                      height: 195 * _stageScale,
                      child: _buildStageBox(
                        activeBg, activeCharClip, cam, shakeX, shakeY,
                        maskProgress, c, t, blink, talkOpen, curSec, totalSec,
                      ),
                    )
                  : AspectRatio(
                      aspectRatio: _stageAspectRatio!,
                      child: _buildStageBox(
                        activeBg, activeCharClip, cam, shakeX, shakeY,
                        maskProgress, c, t, blink, talkOpen, curSec, totalSec,
                      ),
                    ),
            ),
          ),
        ),
        _buildStageTransformStrip(),
        _buildClipToolbar(),
        _buildDraggableTimeline(totalSec, curSec),
        Expanded(
          flex: 4,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: _buildTabPanel(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: Row(children: [
            IconButton(
              onPressed: _rendering ? null : () => _stepFrame(-_fps),
              icon: const Icon(Icons.skip_previous),
            ),
            Expanded(
              child: FilledButton.icon(
                onPressed: _rendering ? null : _togglePlay,
                icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                label: Text(_rendering ? 'Exporting MP4...' : (_playing ? 'Pause' : 'Play')),
              ),
            ),
            const SizedBox(width: 6),
            OutlinedButton.icon(
              onPressed: _rendering ? null : _stopPlayback,
              icon: const Icon(Icons.stop, size: 18),
              label: const Text('Stop'),
            ),
            IconButton(
              onPressed: _rendering ? null : () => _stepFrame(_fps),
              icon: const Icon(Icons.skip_next),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _buildStageBox(
    TimelineClip? activeBg,
    TimelineClip? activeCharClip,
    CameraKeyframe cam,
    double shakeX,
    double shakeY,
    double maskProgress,
    StudioCharacter c,
    double t,
    bool blink,
    bool talkOpen,
    double curSec,
    double totalSec,
  ) {
    final activeLyr = _activeLayer;
    final showLayerGhost = _showPathOverlay &&
        activeLyr.pathEnabled &&
        activeLyr.pathGhost &&
        activeLyr.type != StageLayerType.character;

    return RepaintBoundary(
      key: _stageKey,
      child: ClipPath(
        clipper: _StudioPathMaskClipper(mode: _maskMode, progress: maskProgress.clamp(0.1, 1.0)),
        child: Container(
          clipBehavior: Clip.hardEdge,
          decoration: BoxDecoration(
            color: (activeBg?.greenBg ?? _scene.greenBg)
                ? const Color(0xFF00B140)
                : const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Transform.translate(
            offset: Offset(cam.panX + shakeX, cam.panY + shakeY),
            child: Transform.scale(
              scale: cam.zoom,
              child: Stack(alignment: Alignment.center, children: [
                for (int li = 0; li < _layers.length; li++)
                  _buildStageLayer(li, _layers[li], activeBg, activeCharClip, t, blink, talkOpen),
                if (showLayerGhost)
                  IgnorePointer(
                    child: Opacity(
                      opacity: 0.32,
                      child: Transform.translate(
                        offset: Offset(activeLyr.dx + 42, activeLyr.dy - 14),
                        child: Transform.scale(
                          scale: activeLyr.scale * 0.92,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.cyanAccent, width: 1.5),
                              borderRadius: BorderRadius.circular(8),
                              color: Colors.cyan.withOpacity(0.15),
                            ),
                            child: Text(
                              'Ghost: ${activeLyr.title}',
                              style: const TextStyle(fontSize: 10, color: Colors.cyanAccent),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (_stageEmptyMode && activeCharClip == null)
                  const IgnorePointer(
                    child: Text(
                      'Empty Stage — "New Char (9:16)" বা Saved Char থেকে Add করুন',
                      style: TextStyle(fontSize: 11, color: Colors.white54),
                    ),
                  ),
                if (_showPathOverlay && c.pathPoints.length >= 2)
                  GestureDetector(
                    onPanUpdate: (d) {
                      if (!_editPathMode) return;
                      setState(() {
                        for (int i = 0; i < c.pathPoints.length; i++) {
                          c.pathPoints[i] = Offset(
                            (c.pathPoints[i].dx + d.delta.dx).clamp(-180, 180),
                            (c.pathPoints[i].dy + d.delta.dy).clamp(-110, 110),
                          );
                        }
                      });
                    },
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _PathOverlayPainter(c.pathPoints, highlight: _editPathMode),
                    ),
                  ),
                if (!_rendering)
                  Positioned(
                    left: 8,
                    top: 6,
                    child: Text(
                      '${c.name} | ${c.modelType == IndianCharacterModelType.cutoutPuppet2D ? "Puppet 3V" : "Cartoon 5V"} | ${c.viewPose.label} | ${_fmtSec(curSec.floor())}/${_fmtSec(totalSec.floor())}',
                      style: const TextStyle(
                        fontSize: 10,
                        shadows: [Shadow(blurRadius: 4, color: Colors.black)],
                      ),
                    ),
                  ),
                if (!_rendering)
                  Positioned(
                    right: 8,
                    top: 4,
                    child: Row(children: [
                      FilterChip(
                        visualDensity: VisualDensity.compact,
                        label: const Text('Path', style: TextStyle(fontSize: 9)),
                        selected: _showPathOverlay,
                        onSelected: (v) => setState(() {
                          _showPathOverlay = v;
                          _editPathMode = v;
                          activeLyr.pathEnabled = v;
                          if (v && activeLyr.pathMode == PathMoveMode.none) {
                            activeLyr.pathMode = PathMoveMode.horizontal;
                          }
                          if (v && c.pathMode == PathMoveMode.none) {
                            c.pathMode = PathMoveMode.waypoints;
                          }
                        }),
                      ),
                      const SizedBox(width: 4),
                      FilterChip(
                        visualDensity: VisualDensity.compact,
                        label: const Text('Mask', style: TextStyle(fontSize: 9)),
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
    );
  }

  Widget _buildStageTransformStrip() => SizedBox(
        height: 33,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          children: [
            ActionChip(
              visualDensity: VisualDensity.compact,
              avatar: const Icon(Icons.build, size: 13),
              label: const Text('Builder (9:16)', style: TextStyle(fontSize: 10)),
              onPressed: () => _openCharacterBuilder(createNew: true),
            ),
            const SizedBox(width: 4),
            ChoiceChip(
              visualDensity: VisualDensity.compact,
              label: const Text('Move', style: TextStyle(fontSize: 10)),
              selected: _touchTool == TouchAdjustTool.move,
              onSelected: (_) => setState(() => _touchTool = TouchAdjustTool.move),
            ),
            const SizedBox(width: 4),
            ChoiceChip(
              visualDensity: VisualDensity.compact,
              label: const Text('Scale All', style: TextStyle(fontSize: 10)),
              selected: _touchTool == TouchAdjustTool.scale,
              onSelected: (_) => setState(() => _touchTool = TouchAdjustTool.scale),
            ),
            const SizedBox(width: 4),
            ChoiceChip(
              visualDensity: VisualDensity.compact,
              label: const Text('Stretch All', style: TextStyle(fontSize: 10)),
              selected: _touchTool == TouchAdjustTool.stretch,
              onSelected: (_) => setState(() => _touchTool = TouchAdjustTool.stretch),
            ),
            const SizedBox(width: 4),
            ActionChip(
              visualDensity: VisualDensity.compact,
              label: const Text('Reset Scale', style: TextStyle(fontSize: 10)),
              onPressed: () {
                _pushUndo();
                setState(() {
                  _c.scaleX = 1;
                  _c.scaleY = 1;
                  _c.rotation = 0;
                  _touchTool = TouchAdjustTool.move;
                });
              },
            ),
            const SizedBox(width: 4),
            FilterChip(
              visualDensity: VisualDensity.compact,
              label: const Text('Edit Path', style: TextStyle(fontSize: 10)),
              selected: _editPathMode,
              onSelected: (v) => setState(() {
                _editPathMode = v;
                _showPathOverlay = v || _showPathOverlay;
              }),
            ),
          ],
        ),
      );
    Widget _buildStageLayer(
    int li,
    StageLayerItem lyr,
    TimelineClip? activeBg,
    TimelineClip? activeCharClip,
    double t,
    bool blink,
    bool talkOpen,
  ) {
    if (!lyr.visible) return const SizedBox.shrink();
    final bgPath = activeBg?.path ?? _scene.bgPath;
    final greenBg = activeBg?.greenBg ?? _scene.greenBg;
    return switch (lyr.type) {
      StageLayerType.bg => activeBg == null
          ? const SizedBox.shrink()
          : GestureDetector(
              onTap: () => setState(() => _selectedLayerIdx = li),
              onPanStart: (_) {
                if (lyr.locked) return;
                _pushUndo();
                setState(() => _selectedLayerIdx = li);
              },
              onPanUpdate: (d) {
                if (lyr.locked) return;
                setState(() {
                  if (_touchTool == TouchAdjustTool.scale) {
                    lyr.scale = (lyr.scale + (d.delta.dx + d.delta.dy) * 0.008).clamp(0.4, 3.0);
                    return;
                  }
                  lyr.dx = (lyr.dx + d.delta.dx).clamp(-220, 220);
                  lyr.dy = (lyr.dy + d.delta.dy).clamp(-140, 140);
                });
              },
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(
                  sigmaX: _scene.bgBlur + lyr.blur,
                  sigmaY: _scene.bgBlur + lyr.blur,
                ),
                child: Transform.translate(
                  offset: Offset(_scene.bgDx + lyr.dx, _scene.bgDy + lyr.dy),
                  child: Transform.scale(
                    scale: _scene.bgScale * lyr.scale,
                    child: !greenBg && bgPath != null
                        ? Image.file(
                            File(bgPath),
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: double.infinity,
                          )
                        : const SizedBox.expand(),
                  ),
                ),
              ),
            ),
      StageLayerType.character => activeCharClip == null
          ? const SizedBox.shrink()
          : Stack(alignment: Alignment.center, children: [
              for (int i = 0; i < _chars.length; i++)
                if (_chars[i].visible) _draggableCharLayer(i, _chars[i], t, blink, talkOpen),
            ]),
      StageLayerType.object => GestureDetector(
          onTap: () => setState(() => _selectedLayerIdx = li),
          onPanStart: (_) {
            if (lyr.locked) return;
            _pushUndo();
            setState(() => _selectedLayerIdx = li);
          },
          onPanUpdate: (d) {
            if (lyr.locked) return;
            setState(() {
              if (_touchTool == TouchAdjustTool.scale) {
                lyr.scale = (lyr.scale + (d.delta.dx + d.delta.dy) * 0.01).clamp(0.25, 3.0);
                return;
              }
              lyr.dx = (lyr.dx + d.delta.dx).clamp(-220, 220);
              lyr.dy = (lyr.dy + d.delta.dy).clamp(-140, 140);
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
                    : Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.green.shade800.withOpacity(0.75),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(lyr.title, style: const TextStyle(fontSize: 11)),
                      ),
              ),
            ),
          ),
        ),
      StageLayerType.looper => GestureDetector(
          onTap: () => setState(() => _selectedLayerIdx = li),
          onPanUpdate: (d) {
            if (lyr.locked) return;
            setState(() {
              lyr.dx = (lyr.dx + d.delta.dx).clamp(-220, 220);
              lyr.dy = (lyr.dy + d.delta.dy).clamp(-140, 140);
            });
          },
          child: Opacity(
            opacity: lyr.opacity.clamp(0.05, 1.0),
            child: Transform.translate(
              offset: Offset(
                lyr.dx + math.sin(_frame * 0.05) * 90,
                lyr.dy - 55 + math.cos(_frame * 0.1) * 10,
              ),
              child: Transform.scale(
                scale: lyr.scale,
                child: Text(
                  lyr.preset == 'birds' ? '🕊️ 🕊️' : '🍃 🍃',
                  style: const TextStyle(fontSize: 18),
                ),
              ),
            ),
          ),
        ),
      StageLayerType.overlay => IgnorePointer(
          child: Opacity(
            opacity: lyr.opacity.clamp(0.0, 0.85),
            child: CustomPaint(
              size: Size.infinite,
              painter: _OverlayEffectPainter(frame: _frame, preset: lyr.preset),
            ),
          ),
        ),
      StageLayerType.vfx => IgnorePointer(
          child: Container(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                colors: [
                  Colors.transparent,
                  (lyr.preset == 'vignette' ? Colors.black : Colors.amberAccent)
                      .withOpacity(lyr.opacity.clamp(0.0, 0.5)),
                ],
                radius: 0.95,
              ),
            ),
          ),
        ),
      StageLayerType.transition => IgnorePointer(
          child: Container(
            color: Colors.black
                .withOpacity(((math.sin(_frame * 0.04) + 1) * 0.5 * lyr.opacity).clamp(0.0, 0.9)),
          ),
        ),
    };
  }

  Widget _draggableCharLayer(
    int idx,
    StudioCharacter ch,
    double t,
    bool blink,
    bool talkOpen,
  ) {
    final isSelected = _selectedChar == idx;
    return GestureDetector(
      onTap: () => setState(() {
        _selectedChar = idx;
        _tab = StudioTab.animations;
      }),
      onPanStart: (_) {
        if (ch.locked) return;
        _pushUndo();
        setState(() => _selectedChar = idx);
      },
      onPanUpdate: (d) {
        if (ch.locked) return;
        setState(() {
          if (isSelected && _touchTool == TouchAdjustTool.scale) {
            final delta = (d.delta.dx + d.delta.dy) * 0.01;
            ch.scaleX = (ch.scaleX + delta).clamp(0.25, 3.0);
            ch.scaleY = (ch.scaleY + delta).clamp(0.25, 3.0);
            return;
          }
          if (isSelected && _touchTool == TouchAdjustTool.stretch) {
            ch.scaleX = (ch.scaleX + d.delta.dx * 0.012).clamp(0.25, 3.0);
            ch.scaleY = (ch.scaleY - d.delta.dy * 0.012).clamp(0.25, 3.0);
            return;
          }
          ch.x = (ch.x + d.delta.dx).clamp(-220, 220);
          ch.y = (ch.y + d.delta.dy).clamp(-140, 140);
          if (ch.effectivePathMode == PathMoveMode.waypoints && ch.pathPoints.isNotEmpty) {
            ch.pathPoints[ch.pathPoints.length - 1] = Offset(ch.x, ch.y);
          }
        });
      },
      child: Stack(alignment: Alignment.center, children: [
        if (isSelected && _showPathOverlay && ch.pathGhostEnabled)
          IgnorePointer(
            child: Opacity(
              opacity: 0.32,
                Widget _buildDraggableTimeline(double totalSec, double curSec) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(color: const Color(0xFF111827), borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white12)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Text('Tracks: ${_tracks.length}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.amberAccent)),
            const Spacer(),
            ActionChip(visualDensity: VisualDensity.compact, label: const Text('+ Track', style: TextStyle(fontSize: 9)), onPressed: () => _addNewTrack()),
            const SizedBox(width: 4),
            ActionChip(visualDensity: VisualDensity.compact, label: const Text('+10', style: TextStyle(fontSize: 9)), onPressed: () => _addTracksBatch(10)),
            const SizedBox(width: 4),
            ActionChip(visualDensity: VisualDensity.compact, label: const Text('+15', style: TextStyle(fontSize: 9)), onPressed: () => _addTracksBatch(15)),
          ]),
          const SizedBox(height: 4),
          SizedBox(
            height: 138,
            child: LayoutBuilder(builder: (context, box) {
              const labelW = 96.0, rowH = 28.0, gapH = 3.0, stepH = rowH + gapH;
              final trackW = math.max(120.0, box.maxWidth - labelW);
              final maxSec = math.max(20.0, totalSec);
              final playheadX = ((curSec / maxSec).clamp(0.0, 1.0)) * trackW;
              return Stack(children: [
                ListView.builder(
                  itemCount: _tracks.length,
                  itemBuilder: (context, r) {
                    final trk = _tracks[r];
                    final isActive = r == _activeTrackIdx;
                    return Padding(
                      padding: EdgeInsets.only(bottom: r == _tracks.length - 1 ? 0 : gapH),
                      child: SizedBox(height: rowH, child: Row(children: [
                        SizedBox(width: labelW, child: Row(children: [
                          InkWell(onTap: () => setState(() => trk.visible = !trk.visible), child: Icon(trk.visible ? Icons.visibility : Icons.visibility_off, size: 12, color: Colors.white70)),
                          const SizedBox(width: 3),
                          InkWell(onTap: () => setState(() => trk.locked = !trk.locked), child: Icon(trk.locked ? Icons.lock : Icons.lock_open, size: 12, color: trk.locked ? Colors.amberAccent : Colors.white54)),
                          const SizedBox(width: 4),
                          Expanded(child: GestureDetector(
                            onTap: () => setState(() { _activeTrackIdx = r; _activeTrack = trk.kind; }),
                            child: Text(trk.label, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 9, fontWeight: isActive ? FontWeight.bold : FontWeight.normal, color: isActive ? Colors.amberAccent : Colors.white70)),
                          )),
                        ])),
                        Expanded(child: Stack(children: [
                          Container(decoration: BoxDecoration(color: Colors.white.withOpacity(isActive ? 0.05 : 0.02), borderRadius: BorderRadius.circular(4))),
                          for (final cl in trk.clips)
                            Positioned(
                              left: ((cl.startSec / maxSec).clamp(0.0, 0.95)) * trackW,
                              width: ((cl.durationSec / maxSec) * trackW).clamp(44.0, trackW),
                              top: 0, bottom: 0,
                              child: _dynamicClipBlock(trk: trk, rowIndex: r, stepH: stepH, cl: cl, maxSec: maxSec, trackW: trackW),
                            ),
                        ])),
                      ])),
                    );
                  },
                ),
                Positioned(left: labelW + playheadX, top: 0, bottom: 0, child: IgnorePointer(child: Container(width: 2, color: Colors.redAccent))),
              ]);
            }),
          ),
        ]),
      );

  Widget _dynamicClipBlock({required StudioTrack trk, required int rowIndex, required double stepH, required TimelineClip cl, required double maxSec, required double trackW}) {
    final isSel = _selectedClipId == cl.id;
    final boxW = ((cl.durationSec / maxSec) * trackW).clamp(44.0, trackW);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() { _activeTrackIdx = rowIndex; _activeTrack = trk.kind; _selectedClipId = cl.id; }),
      onPanStart: (d) {
        if (trk.locked) return;
        _pushUndo();
        _activeTrackIdx = rowIndex; _activeTrack = trk.kind; _selectedClipId = cl.id;
        _dragTrackId = trk.id; _dragClipId = cl.id; _dragOriginRowIdx = rowIndex;
        _dragStartGlobalY = d.globalPosition.dy; _dragStartDurationSec = cl.durationSec;
        _dragMode = d.localPosition.dx <= 14 ? 'resizeL' : (d.localPosition.dx >= boxW - 14 ? 'resizeR' : 'move');
      },
      onPanUpdate: (d) {
        final srcTrack = _tracks.firstWhere((t) => t.id == (_dragTrackId ?? trk.id), orElse: () => trk);
        if (srcTrack.locked) return;
        final idx = srcTrack.clips.indexWhere((x) => x.id == cl.id);
        if (idx == -1) return;
        final item = srcTrack.clips[idx];
        setState(() {
          final deltaSec = (d.delta.dx / trackW) * maxSec;
          if (_dragMode == 'resizeR') {
            item.durationSec = (item.durationSec + deltaSec).clamp(0.5, maxSec - item.startSec);
          } else if (_dragMode == 'resizeL') {
            final newStart = (item.startSec + deltaSec).clamp(0.0, item.endSec - 0.5);
            item.durationSec = (item.endSec - newStart).clamp(0.5, maxSec);
            item.startSec = newStart;
          } else {
            item.startSec = (item.startSec + deltaSec).clamp(0.0, maxSec - item.durationSec);
            if (_dragStartGlobalY != null) {
              final targetRow = (_dragOriginRowIdx + ((d.globalPosition.dy - _dragStartGlobalY!) / stepH).round()).clamp(0, _tracks.length - 1);
              final targetTrack = _tracks[targetRow];
              if (targetTrack.id != srcTrack.id && !targetTrack.locked) {
                srcTrack.clips.removeAt(idx);
                targetTrack.clips.add(item);
                _dragTrackId = targetTrack.id; _activeTrackIdx = targetRow; _activeTrack = targetTrack.kind;
              }
            }
          }
        });
      },
      onPanEnd: (_) { _dragTrackId = null; _dragClipId = null; _dragStartGlobalY = null; _dragStartDurationSec = null; _dragMode = 'move'; },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 1),
        decoration: BoxDecoration(color: trk.color.withOpacity(isSel ? 0.62 : 0.34), border: Border.all(color: isSel ? Colors.amberAccent : trk.color, width: isSel ? 1.6 : 1.0), borderRadius: BorderRadius.circular(5)),
        child: Row(children: [
          Container(width: 12, color: Colors.white.withOpacity(0.18), child: const Icon(Icons.drag_indicator, size: 10, color: Colors.white70)),
          Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text(cl.title, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9)))),
          Container(width: 12, color: Colors.white.withOpacity(0.18), child: const Icon(Icons.drag_indicator, size: 10, color: Colors.white70)),
        ]),
      ),
    );
  }
              
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.content_cut, size: 18),
            onPressed: _splitSelectedTrack,
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.swap_horiz, size: 18),
            onPressed: _replaceSelectedClip,
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.delete_outline, size: 18),
            onPressed: _deleteSelectedClip,
          ),
        ]),
      );

  Widget _buildDraggableTimeline(double totalSec, double curSec) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: const Color(0xFF111827),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white12),
        ),
        child: LayoutBuilder(builder: (context, box) {
          final trackW = math.max(120.0, box.maxWidth - 52);
          final maxSec = math.max(20.0, totalSec);
          final playheadX = ((curSec / maxSec).clamp(0.0, 1.0)) * trackW;
          return GestureDetector(
            onHorizontalDragUpdate: (d) => setState(() => _frame =
                (((playheadX + d.delta.dx).clamp(0.0, trackW) / trackW) * maxSec * _fps).round()),
            child: Stack(children: [
              Column(children: [
                _multiClipTrackRow('BG', 'bg', Colors.teal, _bgClips, maxSec, trackW),
                const SizedBox(height: 3),
                _multiClipTrackRow('Char', 'char', Colors.orange, _charClips, maxSec, trackW),
                const SizedBox(height: 3),
                _multiClipTrackRow('Audio', 'audio', Colors.blueAccent, _audioClips, maxSec, trackW),
              ]),
              Positioned(
                left: 52 + playheadX,
                top: 0,
                bottom: 0,
                child: Container(width: 2, color: Colors.redAccent),
              ),
            ]),
          );
        }),
      );

  Widget _multiClipTrackRow(
    String label,
    String trackKey,
    Color color,
    List<TimelineClip> clips,
    double maxSec,
    double trackW,
  ) =>
      Row(children: [
        GestureDetector(
          onTap: () => setState(() => _activeTrack = trackKey),
          child: SizedBox(
            width: 52,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: _activeTrack == trackKey ? FontWeight.bold : FontWeight.normal,
                color: _activeTrack == trackKey ? Colors.amberAccent : Colors.white70,
              ),
            ),
          ),
        ),
        Expanded(
          child: SizedBox(
            height: 22,
            child: Stack(children: [
              for (final cl in clips)
                Positioned(
                  left: ((cl.startSec / maxSec).clamp(0.0, 0.92)) * trackW,
                  width: ((cl.durationSec / maxSec) * trackW).clamp(32.0, trackW),
                  top: 0,
                  bottom: 0,
                  child: GestureDetector(
                    onTap: () => setState(() {
                      _activeTrack = trackKey;
                      _selectedClipId = cl.id;
                    }),
                    onHorizontalDragStart: (_) {
                      _pushUndo();
                      _activeTrack = trackKey;
                      _selectedClipId = cl.id;
                    },
                    onHorizontalDragUpdate: (d) => setState(() => cl.startSec =
                        (cl.startSec + (d.delta.dx / trackW) * maxSec).clamp(0.0, maxSec - 1)),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(
                        color: color.withOpacity(_selectedClipId == cl.id ? 0.55 : 0.30),
                        border: Border.all(
                          color: _selectedClipId == cl.id ? Colors.amberAccent : color,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      alignment: Alignment.centerLeft,
                      child: Text(cl.title, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9)),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ]);
    Widget _buildTabPanel() {
    final c = _c;
    final slot = _chars.isEmpty ? PartSlot() : _slotByKey(c, _selectedPartKey);
    final filteredAnims = (_actionCat == ActionCategory.all
            ? ActionPreset.values
            : ActionPreset.values.where((x) => x.category == _actionCat))
        .where((a) =>
            _animSearch.trim().isEmpty ||
            a.title.toLowerCase().contains(_animSearch.trim().toLowerCase()))
        .toList();

    return switch (_tab) {
      StudioTab.parts => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FilledButton.icon(
            onPressed: () => _openCharacterBuilder(createNew: true),
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Create New Character (9:16 Frame)'),
          ),
          const SizedBox(height: 6),
          if (_savedChars.isNotEmpty)
            Wrap(
              spacing: 5,
              runSpacing: 4,
              children: _savedChars
                  .map((sc) => ActionChip(
                        avatar: const Icon(Icons.add, size: 14),
                        label: Text('Add ${sc.name}'),
                        onPressed: () => _addSavedCharacterToStage(sc),
                      ))
                  .toList(),
            ),
          if (_chars.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 4, children: [
              for (final k in _allPartKeys)
                ChoiceChip(
                  label: Text(k),
                  selected: _selectedPartKey == k,
                  onSelected: (_) => setState(() => _selectedPartKey = k),
                ),
              for (int i = 0; i < 8; i++)
                ChoiceChip(
                  label: Text('Mouth ${i + 1}'),
                  selected: _selectedPartKey == 'mouth_$i',
                  onSelected: (_) => setState(() => _selectedPartKey = 'mouth_$i'),
                ),
              for (int i = 0; i < 8; i++)
                ChoiceChip(
                  label: Text('Brow ${i + 1}'),
                  selected: _selectedPartKey == 'brow_$i',
                  onSelected: (_) => setState(() => _selectedPartKey = 'brow_$i'),
                ),
            ]),
            const SizedBox(height: 6),
            FilledButton.icon(
              onPressed: () => _attachPart(_selectedPartKey),
              icon: const Icon(Icons.add_photo_alternate),
              label: Text('PNG: $_selectedPartKey'),
            ),
            _slider('Part X', slot.dx, -160, 160, (v) => slot.dx = v),
            _slider('Part Y', slot.dy, -160, 160, (v) => slot.dy = v),
            _slider('Part Scale X', slot.scaleX, 0.25, 3.0, (v) => slot.scaleX = v),
            _slider('Part Scale Y', slot.scaleY, 0.25, 3.0, (v) => slot.scaleY = v),
            _slider('Part Opacity', slot.opacity, 0.05, 1.0, (v) => slot.opacity = v),
            const Divider(),
            const Text('Props (Hand / Mouth)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            Wrap(spacing: 6, children: [
              ActionChip(label: const Text('PNG Right Prop'), onPressed: () => _attachPart('propR')),
              ActionChip(label: const Text('PNG Left Prop'), onPressed: () => _attachPart('propL')),
              ActionChip(label: const Text('PNG Mouth Prop'), onPressed: () => _attachPart('propMouth')),
            ]),
            _slider('PropR X', c.propR.dx, -160, 160, (v) => c.propR.dx = v),
            _slider('PropR Y', c.propR.dy, -160, 160, (v) => c.propR.dy = v),
            _slider('PropR Scale', c.propR.scaleX, 0.2, 3.0, (v) {
              c.propR.scaleX = v;
              c.propR.scaleY = v;
            }),
            _slider('PropL X', c.propL.dx, -160, 160, (v) => c.propL.dx = v),
            _slider('PropL Y', c.propL.dy, -160, 160, (v) => c.propL.dy = v),
            _slider('PropL Scale', c.propL.scaleX, 0.2, 3.0, (v) {
              c.propL.scaleX = v;
              c.propL.scaleY = v;
            }),
          ],
        ]),
      StudioTab.animations => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            _chars.isEmpty ? 'Animations Hub' : 'Animations for: ${c.name}',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          TextField(
            controller: _animSearchCtrl,
            decoration: const InputDecoration(
              isDense: true,
              prefixIcon: Icon(Icons.search, size: 18),
              hintText: 'Search animation or lip-sync...',
            ),
            onChanged: (v) => setState(() => _animSearch = v),
          ),
          const SizedBox(height: 6),
          Wrap(spacing: 5, runSpacing: 4, children: [
            for (final cat in ActionCategory.values)
              ChoiceChip(
                label: Text(cat.name),
                selected: _actionCat == cat,
                onSelected: (_) => setState(() => _actionCat = cat),
              ),
          ]),
          const SizedBox(height: 6),
          Wrap(spacing: 5, runSpacing: 4, children: [
            for (final a in filteredAnims)
              ChoiceChip(
                label: Text(a.title, style: const TextStyle(fontSize: 11)),
                selected: _chars.isNotEmpty && c.action == a,
                onSelected: (_) {
                  if (_chars.isEmpty) return;
                  _pushUndo();
                  setState(() {
                    c.action = a;
                    for (final cl in _charClips) {
                      if (cl.charId == c.id) cl.actionOverride = a;
                    }
                  });
                },
              ),
          ]),
          if (_customAnimations.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 5,
              runSpacing: 4,
              children: _customAnimations.keys
                  .map((k) => ActionChip(
                        label: Text('Custom: $k'),
                        onPressed: () => _applyCustomAnimation(k),
                      ))
                  .toList(),
            ),
          ],
        ]),
      StudioTab.characters => Column(children: [
          ExpansionTile(
            initiallyExpanded: true,
            title: const Text('Saved Characters (Add to Video)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
            children: [
              if (_savedChars.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(8),
                  child: Text('No saved character yet. Tap "New Char (9:16)" above.'),
                )
              else
                for (final sc in _savedChars)
                  ListTile(
                    dense: true,
                    title: Text(sc.name),
                    subtitle: Text('${sc.modelType.label} • ${sc.viewPose.label}'),
                    trailing: FilledButton.tonal(
                      onPressed: () => _addSavedCharacterToStage(sc),
                      child: const Text('Add'),
                    ),
                  ),
            ],
          ),
          if (_chars.isNotEmpty)
            ExpansionTile(
              initiallyExpanded: true,
              title: Text(
                'Model & Views (${c.allowedPoses.length} Views)',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
              children: [
                Wrap(spacing: 6, children: [
                  for (final m in IndianCharacterModelType.values)
                    ChoiceChip(
                      label: Text('${m.label} (${m.allowedPoses.length}V)'),
                      selected: c.modelType == m,
                      onSelected: (_) {
                        _pushUndo();
                        setState(() => c.setModelTypeSafe(m));
                      },
                    ),
                ]),
                const SizedBox(height: 4),
                Wrap(spacing: 5, runSpacing: 4, children: [
                  for (final p in c.allowedPoses)
                    ChoiceChip(
                      label: Text(p.label),
                      selected: c.viewPose == p,
                      onSelected: (_) {
                        _pushUndo();
                        setState(() {
                          c.viewPose = p;
                          if (p == StudioViewPose.side) c.flipLR = false;
                        });
                      },
                    ),
                ]),
                SwitchListTile(
                  dense: true,
                  title: const Text('Auto Direction Path by View'),
                  value: c.autoPoseDirection,
                  onChanged: (v) {
                    _pushUndo();
                    setState(() => c.autoPoseDirection = v);
                  },
                ),
                SwitchListTile(
                  dense: true,
                  title: const Text('Flip L/R'),
                  value: c.flipLR,
                  onChanged: (v) {
                    _pushUndo();
                    setState(() => c.flipLR = v);
                  },
                ),
                SwitchListTile(
                  dense: true,
                  title: const Text('Auto Lip-Sync'),
                  value: c.lipSync,
                  onChanged: (v) {
                    _pushUndo();
                    setState(() => c.lipSync = v);
                  },
                ),
                SwitchListTile(
                  dense: true,
                  title: const Text('Auto Eye Blink'),
                  value: c.autoBlink,
                  onChanged: (v) {
                    _pushUndo();
                    setState(() => c.autoBlink = v);
                  },
                ),
                SwitchListTile(
                  dense: true,
                  title: const Text('Path Ghost Shadow'),
                  value: c.pathGhostEnabled,
                  onChanged: (v) {
                    _pushUndo();
                    setState(() => c.pathGhostEnabled = v);
                  },
                ),
                _slider('Tears (কান্না)', c.tearLevel, 0.0, 1.0, (v) => c.tearLevel = v),
                _slider('Tears Scale', c.tearScale, 0.5, 2.5, (v) => c.tearScale = v),
                _slider('Tears X', c.tearDx, -60, 60, (v) => c.tearDx = v),
                _slider('Tears Y', c.tearDy, -60, 60, (v) => c.tearDy = v),
                _slider('Sweat (ঘাম)', c.sweatLevel, 0.0, 1.0, (v) => c.sweatLevel = v),
                _slider('Sweat Scale', c.sweatScale, 0.5, 2.5, (v) => c.sweatScale = v),
                _slider('Sweat X', c.sweatDx, -60, 60, (v) => c.sweatDx = v),
                _slider('Sweat Y', c.sweatDy, -60, 60, (v) => c.sweatDy = v),
                Wrap(spacing: 4, runSpacing: 4, children: [
                  for (final e in Emotion.values)
                    ChoiceChip(
                      label: Text(e.name),
                      selected: c.emotion == e,
                      onSelected: (_) {
                        _pushUndo();
                        setState(() => c.emotion = e);
                      },
                    ),
                ]),
              ],
            ),
        ]),
      StudioTab.library => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 5, runSpacing: 4, children: [
            for (final f in StudioLibraryFolder.values)
              ChoiceChip(
                label: Text(f.label),
                selected: _activeFolder == f,
                onSelected: (_) async {
                  setState(() => _activeFolder = f);
                  await _refreshFolderFiles();
                },
              ),
          ]),
          const SizedBox(height: 6),
          Wrap(spacing: 6, children: [
            FilledButton.icon(
              onPressed: _saveCustomAnimationDialog,
              icon: const Icon(Icons.movie_edit, size: 16),
              label: const Text('Save Anim'),
            ),
            OutlinedButton.icon(
              onPressed: _importIntoActiveFolder,
              icon: const Icon(Icons.upload_file, size: 16),
              label: const Text('Add File'),
            ),
          ]),
          if (_loadingFolder)
            const LinearProgressIndicator()
          else if (_folderFiles.isEmpty)
            Text('Empty (${_activeFolder.folderName})', style: const TextStyle(fontSize: 11))
          else
            SizedBox(
              height: 110,
              child: ListView.builder(
                itemCount: _folderFiles.length,
                itemBuilder: (_, i) => ListTile(
                  dense: true,
                  title: Text(_folderFiles[i].path.split('/').last, style: const TextStyle(fontSize: 11)),
                  onTap: () => _useFolderEntity(_folderFiles[i]),
                ),
              ),
            ),
          if (_chars.isNotEmpty)
            ExpansionTile(
              initiallyExpanded: true,
              title: const Text('Path Control', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
              children: [
                Wrap(spacing: 5, runSpacing: 4, children: [
                  for (final m in PathMoveMode.values)
                    ChoiceChip(
                      label: Text(m.label),
                      selected: c.pathMode == m,
                      onSelected: (_) {
                        _pushUndo();
                        setState(() {
                          c.autoPoseDirection = false;
                          c.pathMode = m;
                          _showPathOverlay = m != PathMoveMode.none;
                        });
                      },
                    ),
                ]),
                _slider('Circle R', c.pathRadius, 15, 130, (v) => c.pathRadius = v),
                Wrap(spacing: 6, children: [
                  ActionChip(
                    label: const Text('+ Waypoint'),
                    onPressed: () {
                      _pushUndo();
                      setState(() {
                        c.pathPoints.add(Offset(c.x, c.y));
                        _showPathOverlay = true;
                      });
                    },
                  ),
                  ActionChip(
                    label: const Text('Reset Path'),
                    onPressed: () {
                      _pushUndo();
                      setState(() {
                        c.x = 0;
                        c.y = 0;
                        c.pathPoints
                          ..clear()
                          ..addAll([
                            const Offset(-110, 20),
                            const Offset(0, -25),
                            const Offset(110, 20),
                          ]);
                      });
                    },
                  ),
                  FilterChip(
                    label: const Text('Loop Path'),
                    selected: c.pathLoop,
                    onSelected: (v) {
                      _pushUndo();
                      setState(() => c.pathLoop = v);
                    },
                  ),
                ]),
              ],
            ),
        ]),
      StudioTab.layers => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Order All Stage Layers (Before / Behind):', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
          Row(children: [
            IconButton(onPressed: () => _moveLayer(-1), icon: const Icon(Icons.arrow_upward)),
            IconButton(onPressed: () => _moveLayer(1), icon: const Icon(Icons.arrow_downward)),
            Expanded(child: Text('Active: ${_activeLayer.title} (${_activeLayer.type.label})', style: const TextStyle(fontSize: 12))),
          ]),
          SwitchListTile(
            dense: true,
            title: const Text('Layer Path ON'),
            value: _activeLayer.pathEnabled,
            onChanged: (v) {
              _pushUndo();
              setState(() {
                _activeLayer.pathEnabled = v;
                _showPathOverlay = v;
              });
            },
          ),
          SwitchListTile(
            dense: true,
            title: const Text('Layer Ghost Shadow'),
            value: _activeLayer.pathGhost,
            onChanged: (v) {
              _pushUndo();
              setState(() => _activeLayer.pathGhost = v);
            },
          ),
          Wrap(spacing: 4, runSpacing: 4, children: [
            for (final m in PathMoveMode.values)
              ChoiceChip(
                label: Text(m.label),
                selected: _activeLayer.pathMode == m,
                onSelected: (_) {
                  _pushUndo();
                  setState(() => _activeLayer.pathMode = m);
                },
              ),
          ]),
          _slider('Layer X', _activeLayer.dx, -220, 220, (v) => _activeLayer.dx = v),
          _slider('Layer Y', _activeLayer.dy, -140, 140, (v) => _activeLayer.dy = v),
          _slider('Layer Scale', _activeLayer.scale, 0.25, 3.0, (v) => _activeLayer.scale = v),
          _slider('Layer Opacity', _activeLayer.opacity, 0.0, 1.0, (v) => _activeLayer.opacity = v),
          _slider('Layer Blur', _activeLayer.blur, 0.0, 18.0, (v) => _activeLayer.blur = v),
          Wrap(spacing: 5, runSpacing: 4, children: [
            ActionChip(label: const Text('+ Object PNG'), onPressed: () => _addStageLayer(StageLayerType.object, 'prop', 'Object')),
            ActionChip(label: const Text('+ Birds'), onPressed: () => _addStageLayer(StageLayerType.looper, 'birds', 'Birds Loop')),
            ActionChip(label: const Text('+ Rain'), onPressed: () => _addStageLayer(StageLayerType.overlay, 'rain', 'Rain Overlay')),
            ActionChip(label: const Text('+ Vignette'), onPressed: () => _addStageLayer(StageLayerType.vfx, 'vignette', 'Vignette VFX')),
            ActionChip(label: const Text('+ Transition'), onPressed: () => _addStageLayer(StageLayerType.transition, 'fade', 'Fade Transition')),
          ]),
          for (int i = _layers.length - 1; i >= 0; i--)
            ListTile(
              dense: true,
              selected: _selectedLayerIdx == i,
              title: Text('${i + 1}. ${_layers[i].title}', style: const TextStyle(fontSize: 12)),
              subtitle: Text(_layers[i].type.label, style: const TextStyle(fontSize: 10)),
              onTap: () => setState(() => _selectedLayerIdx = i),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  icon: Icon(_layers[i].locked ? Icons.lock : Icons.lock_open, size: 17),
                  onPressed: () => setState(() => _layers[i].locked = !_layers[i].locked),
                ),
                IconButton(
                  icon: Icon(_layers[i].visible ? Icons.visibility : Icons.visibility_off, size: 17),
                  onPressed: () {
                    _pushUndo();
                    setState(() => _layers[i].visible = !_layers[i].visible);
                  },
                ),
              ]),
            ),
        ]),
      StudioTab.scenes => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 5, children: [
            for (final m in StudioMaskMode.values)
              ChoiceChip(
                label: Text(m.name),
                selected: _maskMode == m,
                onSelected: (_) => setState(() {
                  _maskMode = m;
                  _maskEnabled = m != StudioMaskMode.none;
                }),
              ),
          ]),
          SwitchListTile(
            dense: true,
            title: const Text('Green BG'),
            value: _scene.greenBg,
            onChanged: (v) {
              _pushUndo();
              setState(() {
                _scene.greenBg = v;
                                final cl = _activeClip('bg');
                if (cl != null) cl.greenBg = v;
              });
            },
          ),
          _slider('BG Scale', _scene.bgScale, 0.4, 3.0, (v) => _scene.bgScale = v),
          _slider('BG X', _scene.bgDx, -220, 220, (v) => _scene.bgDx = v),
          _slider('BG Y', _scene.bgDy, -140, 140, (v) => _scene.bgDy = v),
          _slider('BG Blur', _scene.bgBlur, 0.0, 20.0, (v) => _scene.bgBlur = v),
          FilledButton.icon(
            onPressed: () async {
              final p = await _pickFile('image/*');
              if (p != null) {
                _pushUndo();
                setState(() {
                  _scene.bgPath = p;
                  _scene.greenBg = false;
                  final cl = _activeClip('bg');
                  if (cl != null) {
                    cl.path = p;
                    cl.greenBg = false;
                    cl.title = p.split('/').last;
                  }
                });
              }
            },
            icon: const Icon(Icons.image),
            label: const Text('Attach BG PNG'),
          ),
        ]),
      StudioTab.properties => _chars.isEmpty
          ? const Text('Add a character first')
          : Column(children: [
              ExpansionTile(
                initiallyExpanded: true,
                title: Text('Whole Character: ${c.name}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                children: [
                  _slider('Pos X', c.x, -220, 220, (v) => c.x = v),
                  _slider('Pos Y', c.y, -140, 140, (v) => c.y = v),
                  SwitchListTile(
                    dense: true,
                    title: const Text('Lock Scale X/Y'),
                    value: c.lockScaleXY,
                    onChanged: (v) => setState(() => c.lockScaleXY = v),
                  ),
                  _slider('Scale X', c.scaleX, 0.25, 3.0, (v) {
                    c.scaleX = v;
                    if (c.lockScaleXY) c.scaleY = v;
                  }),
                  _slider('Scale Y', c.scaleY, 0.25, 3.0, (v) {
                    c.scaleY = v;
                    if (c.lockScaleXY) c.scaleX = v;
                  }),
                  _slider('Rotation', c.rotation, -180, 180, (v) => c.rotation = v),
                  _slider('Speed', c.speed, 0.3, 3.0, (v) => c.speed = v),
                ],
              ),
              ExpansionTile(
                initiallyExpanded: true,
                title: const Text('Effects, Shadow & Rim Lighting', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                children: [
                  _slider('Opacity', c.opacity, 0.1, 1.0, (v) => c.opacity = v),
                  _slider('Char Blur', c.charBlur, 0, 14, (v) => c.charBlur = v),
                  _slider('Brightness', c.brightness, -0.5, 0.5, (v) => c.brightness = v),
                  _slider('Contrast', c.contrast, 0.5, 1.8, (v) => c.contrast = v),
                  _slider('Saturation', c.saturation, 0.0, 2.0, (v) => c.saturation = v),
                  SwitchListTile(
                    dense: true,
                    title: const Text('Shadow'),
                    value: c.shadowEnabled,
                    onChanged: (v) => setState(() => c.shadowEnabled = v),
                  ),
                  if (c.shadowEnabled) ...[
                    _slider('Shadow X', c.shadowDx, -80, 80, (v) => c.shadowDx = v),
                    _slider('Shadow Y', c.shadowDy, -80, 80, (v) => c.shadowDy = v),
                    _slider('Shadow Blur', c.shadowBlur, 0, 40, (v) => c.shadowBlur = v),
                    _slider('Shadow Opacity', c.shadowOpacity, 0.05, 1.0, (v) => c.shadowOpacity = v),
                  ],
                  SwitchListTile(
                    dense: true,
                    title: const Text('Rim Lighting'),
                    value: c.rimLightingEnabled,
                    onChanged: (v) => setState(() => c.rimLightingEnabled = v),
                  ),
                  if (c.rimLightingEnabled) ...[
                    Wrap(spacing: 6, children: [
                      for (final col in [
                        ('White', Colors.white),
                        ('Amber', Colors.amberAccent),
                        ('Red', Colors.redAccent),
                        ('Cyan', Colors.cyanAccent),
                        ('Yellow', Colors.yellowAccent),
                      ])
                        ChoiceChip(
                          label: Text(col.$1),
                          selected: c.rimColor == col.$2,
                          onSelected: (_) => setState(() => c.rimColor = col.$2),
                        ),
                    ]),
                    _slider('Rim X', c.rimDx, -40, 40, (v) => c.rimDx = v),
                    _slider('Rim Y', c.rimDy, -40, 40, (v) => c.rimDy = v),
                    _slider('Rim Blur', c.rimBlur, 0, 35, (v) => c.rimBlur = v),
                    _slider('Rim Opacity', c.rimOpacity, 0.05, 1.0, (v) => c.rimOpacity = v),
                  ],
                ],
              ),
              ExpansionTile(
                title: const Text('Camera', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                children: [
                  Wrap(spacing: 6, children: [
                    FilterChip(
                      label: const Text('Cam Anim'),
                      selected: _camAnimEnabled,
                      onSelected: (v) => setState(() => _camAnimEnabled = v),
                    ),
                    ActionChip(
                      label: Text('Add Cam Key (${_camKeys.length})'),
                      onPressed: _addCameraKeyframe,
                    ),
                  ]),
                  _slider('Cam Shake', _camShake, 0, 2.5, (v) => _camShake = v),
                  _slider('Cam Zoom', _camZoom, 0.7, 2.5, (v) => _camZoom = v),
                ],
              ),
            ]),
      StudioTab.audio => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FilledButton.icon(
            onPressed: () async {
              final p = await _pickFile('audio/*');
              if (p != null) {
                _pushUndo();
                final n = p.split('/').last;
                setState(() {
                  _audioPath = p;
                  _audioName = n;
                  final cl = _activeClip('audio');
                  if (cl != null) {
                    cl.path = p;
                    cl.title = n;
                  }
                });
              }
            },
            icon: const Icon(Icons.audiotrack),
            label: Text('Pick Audio ($_audioName)'),
          ),
          _slider('Volume', _volume, 0, 1, (v) async {
            _volume = v;
            try {
              await _channel.invokeMethod('setVolume', {'volume': v});
            } catch (_) {}
          }),
        ]),
      StudioTab.timeline => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Frame: $_frame / ${_exportMinutes * 60 * _fps}'),
          _slider('Scrub frame', _frame.toDouble(), 0, 1800, (v) => _frame = v.round()),
          Wrap(spacing: 6, children: [
            FilledButton.icon(onPressed: _captureCharKeyframe, icon: const Icon(Icons.key, size: 16), label: const Text('Key')),
            FilledButton.icon(onPressed: _addNextClip, icon: const Icon(Icons.add), label: const Text('Add')),
            OutlinedButton.icon(onPressed: _splitSelectedTrack, icon: const Icon(Icons.content_cut), label: const Text('Split')),
            OutlinedButton.icon(onPressed: _deleteSelectedClip, icon: const Icon(Icons.delete_outline), label: const Text('Delete')),
          ]),
        ]),
      StudioTab.exportTab => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 6, children: [
            for (final m in [1, 5, 10, 20])
              ChoiceChip(
                label: Text('${m}m'),
                selected: _exportMinutes == m,
                onSelected: (_) => setState(() => _exportMinutes = m),
              ),
          ]),
          Wrap(spacing: 6, children: [
            FilledButton.icon(
              onPressed: _rendering ? null : _exportMp4,
              icon: const Icon(Icons.movie),
              label: Text(_rendering ? 'Exporting...' : 'MP4'),
            ),
            OutlinedButton.icon(onPressed: _snapshotPng, icon: const Icon(Icons.image), label: const Text('PNG')),
            OutlinedButton.icon(
              onPressed: _saveAssembledRigToFolder,
              icon: const Icon(Icons.folder_special),
              label: const Text('Save Assembled'),
            ),
            OutlinedButton.icon(
              onPressed: _saveNamedRigDialog,
              icon: const Icon(Icons.bookmark_add),
              label: const Text('Save Named'),
            ),
          ]),
          if (_lastSaved.isNotEmpty) Text('Saved: $_lastSaved', style: const TextStyle(fontSize: 11)),
        ]),
    };
    }
    Widget _slider(String label, double val, double min, double max, void Function(double) onSet) =>
      Row(children: [
        SizedBox(
          width: 96,
          child: Text('$label: ${val.toStringAsFixed(1)}', style: const TextStyle(fontSize: 11)),
        ),
        Expanded(
          child: Slider(
            value: val.clamp(min, max),
            min: min,
            max: max,
            onChangeStart: (_) => _pushUndo(),
            onChanged: (v) => setState(() => onSet(v)),
          ),
        ),
      ]);

  Widget _drawChar(StudioCharacter c, int idx, double t, bool blink, bool talkOpen) =>
      _drawCharStatic(c, blink, talkOpen, t: t);

  static Widget _drawCharStatic(StudioCharacter c, bool blink, bool talkOpen, {double t = 0}) {
    final pulse = math.sin(t * 2.4);
    double bob = pulse * 1.5,
        armLA = 0,
        armRA = 0,
        lowerArmLA = 0,
        lowerArmRA = 0,
        legLA = 0,
        legRA = 0,
        lowerLegLA = 0,
        lowerLegRA = 0,
        headTilt = 0,
        bodyRot = 0;

    switch (c.action) {
      case ActionPreset.walk ||
            ActionPreset.walkTwo ||
            ActionPreset.run ||
            ActionPreset.pushCart ||
            ActionPreset.carDrive ||
            ActionPreset.carDriveTwo:
        bob = pulse * 5;
        armLA = -pulse * 0.48;
        armRA = pulse * 0.48;
        lowerArmLA = -pulse.abs() * 0.35;
        lowerArmRA = -pulse.abs() * 0.35;
        legLA = pulse * 0.45;
        legRA = -pulse * 0.45;
        lowerLegLA = (pulse > 0 ? pulse : 0) * 0.4;
        lowerLegRA = (-pulse > 0 ? -pulse : 0) * 0.4;
      case ActionPreset.birdFlap || ActionPreset.headFlip:
        bob = math.sin(t * 3.5) * 10;
        armLA = -0.5 - pulse * 0.6;
        armRA = 0.5 + pulse * 0.6;
      case ActionPreset.eat ||
            ActionPreset.drinkTea ||
            ActionPreset.leftHandEating ||
            ActionPreset.rightHandEating ||
            ActionPreset.playingHand:
        headTilt = (pulse * 0.08).abs();
        armRA = -1.15 - (pulse.abs() * 0.35);
        lowerArmRA = -0.55;
      case ActionPreset.phoneCall || ActionPreset.propOnHeadHands:
        armRA = -1.35;
        lowerArmRA = -0.65;
        headTilt = 0.06;
      case ActionPreset.digHoe ||
            ActionPreset.cutGrass ||
            ActionPreset.talkAngryHandOnly ||
            ActionPreset.talkBothHandOnly:
        armLA = -0.6 + pulse * 0.55;
        armRA = -0.45 + pulse * 0.55;
        bodyRot = pulse * 0.08;
      case ActionPreset.sleep || ActionPreset.sleepTwo || ActionPreset.slip:
        bodyRot = -1.25;
        bob = 28;
      default:
        break;
    }

    final mouth = c.activeMouth(talkOpen);
    final brow = c.activeBrow();
    final eyeSlot = blink && c.eyesClosed.path != null ? c.eyesClosed : c.eyes;
    final sideOffset = c.viewPose == StudioViewPose.side
        ? 12.0
        : ((c.viewPose == StudioViewPose.threeQuarterFront ||
                c.viewPose == StudioViewPose.threeQuarterBack)
            ? 6.0
            : 0.0);
    final isCartoon = c.modelType == IndianCharacterModelType.cartoonCharacter2D;

    final b = c.brightness * 255.0, ct = c.contrast, sa = c.saturation;
    final r = 0.2126 * (1 - sa), g = 0.7152 * (1 - sa), bl = 0.0722 * (1 - sa);
    final colorMatrix = <double>[
      (r + sa) * ct, g * ct, bl * ct, 0, b,
      r * ct, (g + sa) * ct, bl * ct, 0, b,
      r * ct, g * ct, (bl + sa) * ct, 0, b,
      0, 0, 0, 1, 0,
    ];

    Widget limbChain(
      PartSlot upper,
      PartSlot lower,
      double uAngle,
      double lAngle,
      Color col,
      String uLabel,
      String lLabel,
    ) {
      return Transform.translate(
        offset: Offset(upper.dx, upper.dy),
        child: Transform.rotate(
          angle: uAngle,
          alignment: Alignment.topCenter,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _slotLayerStatic(
              PartSlot(
                path: upper.path,
                scaleX: upper.scaleX,
                scaleY: upper.scaleY,
                rotation: upper.rotation,
                opacity: upper.opacity,
                blur: upper.blur,
                visible: upper.visible,
              ),
              26,
              36,
              col,
              uLabel,
              0,
            ),
            Transform.translate(
              offset: Offset(lower.dx, lower.dy - 26),
              child: Transform.rotate(
                angle: lAngle,
                alignment: Alignment.topCenter,
                child: _slotLayerStatic(
                  PartSlot(
                    path: lower.path,
                    scaleX: lower.scaleX,
                    scaleY: lower.scaleY,
                    rotation: lower.rotation,
                    opacity: lower.opacity,
                    blur: lower.blur,
                    visible: lower.visible,
                  ),
                  24,
                  34,
                  col.withOpacity(0.85),
                  lLabel,
                  0,
                ),
              ),
            ),
          ]),
        ),
      );
    }

    final rigStack = Stack(alignment: Alignment.center, children: [
      if (c.vehicle.visible) _slotLayerStatic(c.vehicle, 180, 90, Colors.teal, 'VEHICLE', 0),
      _slotLayerStatic(c.hairBack, 92, 92, Colors.brown.shade900, '', 0),
      limbChain(
        c.leftUpperLeg, c.leftLowerLeg, legLA, lowerLegLA,
        isCartoon ? Colors.orange.shade700 : Colors.blueGrey.shade700, 'L-ULEG', 'L-LLEG',
      ),
      limbChain(
        c.rightUpperLeg, c.rightLowerLeg, legRA, lowerLegRA,
        isCartoon ? Colors.orange.shade800 : Colors.blueGrey.shade800, 'R-ULEG', 'R-LLEG',
      ),
      limbChain(
        c.leftUpperHand, c.leftLowerHand, armLA, lowerArmLA,
        isCartoon ? Colors.deepOrange : Colors.indigo.shade700, 'L-UARM', 'L-LARM',
      ),
      _slotLayerStatic(
        c.body, 84, 90,
        isCartoon ? Colors.amber.shade700 : Colors.deepPurple, 'BODY', 0,
      ),
      Transform.rotate(
        angle: headTilt,
        child: Stack(alignment: Alignment.center, children: [
          _slotLayerStatic(c.head, 82, 76, Colors.amber.shade300, 'HEAD', 0),
          if (!c.isBackFacing && c.gender != 'Female')
            Transform.translate(
              offset: Offset(sideOffset, 0),
              child: _slotLayerStatic(c.beard, 66, 44, Colors.brown.shade800, 'BEARD', 0),
            ),
          if (!c.isBackFacing)
            (eyeSlot.path != null
                ? Transform.translate(
                    offset: Offset(sideOffset, 0),
                    child: _slotLayerStatic(eyeSlot, 54, 24, Colors.transparent, '', 0),
                  )
                : Transform.translate(
                    offset: Offset(c.eyes.dx + sideOffset, c.eyes.dy),
                    child: Text(
                      blink ? '--' : '• •',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  )),
          if (!c.isBackFacing && c.tearLevel > 0.05)
            Transform.translate(
              offset: Offset(c.eyes.dx + sideOffset + c.tearDx, c.eyes.dy + 12 + c.tearDy),
              child: Transform.scale(
                scale: c.tearScale,
                child: Opacity(
                  opacity: c.tearLevel.clamp(0.1, 1.0),
                  child: const Text('💧 💧', style: TextStyle(fontSize: 12)),
                ),
              ),
            ),
          if (!c.isBackFacing && c.sweatLevel > 0.05)
            Transform.translate(
              offset: Offset(c.head.dx + 28 + c.sweatDx, c.head.dy - 14 + c.sweatDy),
              child: Transform.scale(
                scale: c.sweatScale,
                child: Opacity(
                  opacity: c.sweatLevel.clamp(0.1, 1.0),
                  child: const Text('💦', style: TextStyle(fontSize: 14)),
                ),
              ),
            ),
          if (!c.isBackFacing && brow.path != null)
            Transform.translate(
              offset: Offset(sideOffset, 0),
              child: _slotLayerStatic(brow, 58, 16, Colors.transparent, '', 0),
            ),
          if (!c.isBackFacing && mouth.path != null)
            Transform.translate(
              offset: Offset(sideOffset, 0),
              child: _slotLayerStatic(mouth, 40, 20, Colors.transparent, '', 0),
            ),
          _slotLayerStatic(
            c.hairFront, 84, 58,
            c.isBackFacing ? Colors.brown.shade900 : Colors.brown.shade700, 'HAIR', 0,
          ),
        ]),
      ),
      if (c.propMouth.visible) _slotLayerStatic(c.propMouth, 56, 32, Colors.amber, 'NOTE', 0),
      if (c.propR.visible) _slotLayerStatic(c.propR, 80, 80, Colors.amber, 'PROP-R', 0),
      if (c.propL.visible) _slotLayerStatic(c.propL, 80, 80, Colors.cyan, 'PROP-L', 0),
      limbChain(
        c.rightUpperHand, c.rightLowerHand, armRA, lowerArmRA,
        isCartoon ? Colors.deepOrange : Colors.indigo.shade700, 'R-UARM', 'R-LARM',
      ),
    ]);

    final charTree = Opacity(
      opacity: c.opacity.clamp(0.05, 1.0),
      child: Transform.translate(
        offset: Offset(c.x, c.y + bob),
        child: Transform.rotate(
          angle: c.rotation * math.pi / 180 + bodyRot,
          child: Transform.scale(
            scaleX: (c.flipLR ? -1 : 1) * c.scaleX,
            scaleY: c.scaleY,
            child: Stack(alignment: Alignment.center, children: [
              if (c.shadowEnabled)
                Transform.translate(
                  offset: Offset(c.shadowDx, c.shadowDy),
                  child: ImageFiltered(
                    imageFilter: ui.ImageFilter.blur(sigmaX: c.shadowBlur, sigmaY: c.shadowBlur),
                    child: ColorFiltered(
                      colorFilter: ColorFilter.mode(
                        c.shadowColor.withOpacity(c.shadowOpacity.clamp(0.05, 1.0)),
                        BlendMode.srcIn,
                      ),
                      child: rigStack,
                    ),
                  ),
                ),
              if (c.rimLightingEnabled)
                Transform.translate(
                  offset: Offset(c.rimDx, c.rimDy),
                  child: ImageFiltered(
                    imageFilter: ui.ImageFilter.blur(sigmaX: c.rimBlur, sigmaY: c.rimBlur),
                    child: ColorFiltered(
                      colorFilter: ColorFilter.mode(
                        c.rimColor.withOpacity(c.rimOpacity.clamp(0.05, 1.0)),
                        BlendMode.srcIn,
                      ),
                      child: rigStack,
                    ),
                  ),
                ),
              rigStack,
            ]),
          ),
        ),
      ),
    );
    return ColorFiltered(colorFilter: ColorFilter.matrix(colorMatrix), child: charTree);
  }

  static Widget _slotLayerStatic(
    PartSlot s,
    double w,
    double h,
    Color fallback,
    String label,
    double angle,
  ) {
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
                child: Text(
                  label,
                  style: const TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: Colors.white),
                ),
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
  late Map<String, dynamic> _initialSnapshot;
  Map<String, dynamic>? _appliedSnapshot;
  final List<dynamic> _history = [];
  String _partKey = 'head';
  TouchAdjustTool _tool = TouchAdjustTool.move;
  bool _showBones = true, _linkMode = false, _previewTalk = false, _previewBlink = false;
  String? _linkSource;

  @override
  void initState() {
    super.initState();
    _draft = StudioCharacter(widget.character.id, widget.character.name, modelType: widget.character.modelType)
      ..applyJson(widget.character.toJson());
    _nameCtrl = TextEditingController(text: _draft.name);
    _initialSnapshot = _draft.toJson();
    _appliedSnapshot = Map<String, dynamic>.from(_initialSnapshot);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  PartSlot _slot(String k) {
    if (k.startsWith('mouth_')) return _draft.mouths[(int.tryParse(k.split('_').last) ?? 0).clamp(0, 7)];
    if (k.startsWith('brow_')) return _draft.brows[(int.tryParse(k.split('_').last) ?? 0).clamp(0, 7)];
    return switch (k) {
      'hairBack' => _draft.hairBack,
      'hairFront' => _draft.hairFront,
      'beard' => _draft.beard,
      'eyes' => _draft.eyes,
      'eyesClosed' => _draft.eyesClosed,
      'body' => _draft.body,
      'rightUpperHand' => _draft.rightUpperHand,
      'rightLowerHand' => _draft.rightLowerHand,
      'leftUpperHand' => _draft.leftUpperHand,
      'leftLowerHand' => _draft.leftLowerHand,
      'rightUpperLeg' => _draft.rightUpperLeg,
      'rightLowerLeg' => _draft.rightLowerLeg,
      'leftUpperLeg' => _draft.leftUpperLeg,
      'leftLowerLeg' => _draft.leftLowerLeg,
      'vehicle' => _draft.vehicle,
      'propR' => _draft.propR,
      'propL' => _draft.propL,
      'propMouth' => _draft.propMouth,
      _ => _draft.head,
    };
  }

  void _pushHist() {
    _history.add(_draft.toJson());
    if (_history.length > 30) _history.removeAt(0);
  }

  @override
  Widget build(BuildContext context) {
    final s = _slot(_partKey);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Character Builder (9:16)'),
        actions: [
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
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
          child: TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(isDense: true, labelText: 'Character Name', border: OutlineInputBorder()),
          ),
        ),
        SizedBox(
          height: 36,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [
            for (final t in IndianCharacterModelType.values)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text('${t.label} (${t.allowedPoses.length}V)', style: const TextStyle(fontSize: 11)),
                  selected: _draft.modelType == t,
                  onSelected: (_) => setState(() => _draft.setModelTypeSafe(t)),
                ),
              ),
          ]),
        ),
        SizedBox(
          height: 36,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [
            for (final p in _draft.allowedPoses)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(p.label, style: const TextStyle(fontSize: 11)),
                  selected: _draft.viewPose == p,
                  onSelected: (_) => setState(() => _draft.viewPose = p),
                ),
              ),
          ]),
        ),
        Expanded(
          flex: 6,
          child: Center(
            child: AspectRatio(
              aspectRatio: 9 / 16,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF131A26),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.amberAccent.withOpacity(0.45)),
                ),
                child: Stack(alignment: Alignment.center, children: [
                  GestureDetector(
                    onPanStart: (_) => _pushHist(),
                    onPanUpdate: (d) => setState(() {
                      if (_tool == TouchAdjustTool.scale) {
                        final dl = (d.delta.dx + d.delta.dy) * 0.01;
                        s.scaleX = (s.scaleX + dl).clamp(0.25, 3.0);
                        s.scaleY = (s.scaleY + dl).clamp(0.25, 3.0);
                      } else if (_tool == TouchAdjustTool.stretch) {
                        s.scaleX = (s.scaleX + d.delta.dx * 0.012).clamp(0.25, 3.0);
                        s.scaleY = (s.scaleY - d.delta.dy * 0.012).clamp(0.25, 3.0);
                      } else {
                        s.dx = (s.dx + d.delta.dx).clamp(-180, 180);
                        s.dy = (s.dy + d.delta.dy).clamp(-160, 160);
                      }
                    }),
                    child: _StudioWorkspaceState._drawCharStatic(_draft, _previewBlink, _previewTalk),
                  ),
                  if (_showBones)
                    GestureDetector(
                      onTapDown: (d) {
                        final key = d.localPosition.dy < 130
                            ? 'head'
                            : (d.localPosition.dx < 110
                                ? 'leftUpperHand'
                                : (d.localPosition.dx > 210 ? 'rightUpperHand' : 'body'));
                        if (_linkMode) {
                          if (_linkSource == null) {
                            setState(() {
                              _linkSource = key;
                              _partKey = key;
                            });
                          } else {
                            final a = _slot(_linkSource!), b = _slot(key);
                            _pushHist();
                            setState(() {
                              b.dx = a.dx;
                              b.dy = a.dy;
                              _linkSource = null;
                              _linkMode = false;
                              _partKey = key;
                            });
                          }
                        } else {
                          setState(() => _partKey = key);
                        }
                      },
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _RigBonesPainter(c: _draft, selectedKey: _partKey, linkSource: _linkSource),
                      ),
                    ),
                  Positioned(
                    right: 6,
                    top: 6,
                    child: Column(children: [
                                            FilterChip(
                        visualDensity: VisualDensity.compact,
                        label: const Text('Talk', style: TextStyle(fontSize: 9)),
                        selected: _previewTalk,
                        onSelected: (v) => setState(() => _previewTalk = v),
                      ),
                      FilterChip(
                        visualDensity: VisualDensity.compact,
                        label: const Text('Blink', style: TextStyle(fontSize: 9)),
                        selected: _previewBlink,
                        onSelected: (v) => setState(() => _previewBlink = v),
                      ),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
        SizedBox(
          height: 36,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
            ChoiceChip(label: const Text('Move'), selected: _tool == TouchAdjustTool.move, onSelected: (_) => setState(() => _tool = TouchAdjustTool.move)),
            const SizedBox(width: 4),
            ChoiceChip(label: const Text('Scale'), selected: _tool == TouchAdjustTool.scale, onSelected: (_) => setState(() => _tool = TouchAdjustTool.scale)),
            const SizedBox(width: 4),
            ChoiceChip(label: const Text('Stretch'), selected: _tool == TouchAdjustTool.stretch, onSelected: (_) => setState(() => _tool = TouchAdjustTool.stretch)),
            const SizedBox(width: 4),
            ActionChip(
              label: const Text('Reset'),
              onPressed: () {
                _pushHist();
                setState(() {
                  s.path = null;
                  s.dx = 0;
                  s.dy = 0;
                  s.scaleX = 1;
                  s.scaleY = 1;
                  s.rotation = 0;
                });
              },
            ),
            const SizedBox(width: 4),
            ActionChip(
              label: const Text('Undo'),
              onPressed: () {
                if (_history.isEmpty) return;
                setState(() => _draft.applyJson(_history.removeLast() as Map<String, dynamic>));
              },
            ),
            const SizedBox(width: 4),
            FilledButton.tonal(
              onPressed: () {
                _appliedSnapshot = _draft.toJson();
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Part changes applied')));
              },
              child: const Text('Apply'),
            ),
            const SizedBox(width: 4),
            FilterChip(label: const Text('Bones'), selected: _showBones, onSelected: (v) => setState(() => _showBones = v)),
            const SizedBox(width: 4),
            FilterChip(
              label: Text(_linkMode ? 'Link Target...' : 'Link Bone'),
              selected: _linkMode,
              onSelected: (v) => setState(() {
                _linkMode = v;
                _linkSource = null;
              }),
            ),
          ]),
        ),
        Expanded(
          flex: 4,
          child: ListView(padding: const EdgeInsets.all(10), children: [
            Wrap(spacing: 5, runSpacing: 4, children: [
              for (final k in _StudioWorkspaceState._allPartKeys)
                ChoiceChip(label: Text(k), selected: _partKey == k, onSelected: (_) => setState(() => _partKey = k)),
              for (int i = 0; i < 8; i++)
                ChoiceChip(label: Text('Mouth ${i + 1}'), selected: _partKey == 'mouth_$i', onSelected: (_) => setState(() => _partKey = 'mouth_$i')),
              for (int i = 0; i < 8; i++)
                ChoiceChip(label: Text('Brow ${i + 1}'), selected: _partKey == 'brow_$i', onSelected: (_) => setState(() => _partKey = 'brow_$i')),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              FilledButton.icon(
                onPressed: () async {
                  final p = await widget.onPickImage();
                  if (p == null) return;
                  _pushHist();
                  setState(() {
                    s.path = p;
                    s.visible = true;
                  });
                },
                icon: const Icon(Icons.upload),
                label: Text('PNG: $_partKey'),
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: const Text('Visible'),
                selected: s.visible,
                onSelected: (v) {
                  _pushHist();
                  setState(() => s.visible = v);
                },
              ),
            ]),
            _rowSlider('X', s.dx, -160, 160, (v) => s.dx = v),
            _rowSlider('Y', s.dy, -160, 160, (v) => s.dy = v),
            _rowSlider('Scale X', s.scaleX, 0.25, 3.0, (v) => s.scaleX = v),
            _rowSlider('Scale Y', s.scaleY, 0.25, 3.0, (v) => s.scaleY = v),
            _rowSlider('Rotate', s.rotation, -3.14, 3.14, (v) => s.rotation = v),
          ]),
        ),
      ]),
    );
  }

  Widget _rowSlider(String l, double v, double min, double max, void Function(double) fn) => Row(children: [
        SizedBox(width: 76, child: Text('$l: ${v.toStringAsFixed(1)}', style: const TextStyle(fontSize: 11))),
        Expanded(
          child: Slider(
            value: v.clamp(min, max),
            min: min,
            max: max,
            onChangeStart: (_) => _pushHist(),
            onChanged: (nv) => setState(() => fn(nv)),
          ),
        ),
      ]);
}
class _ToonStudioLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(7)), Paint()..color = Colors.deepPurple.shade500);
    final p = Path()
      ..moveTo(size.width * 0.42, size.height * 0.32)
      ..lineTo(size.width * 0.72, size.height * 0.5)
      ..lineTo(size.width * 0.42, size.height * 0.68)
      ..close();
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
      'leftUpperHand': center + Offset(c.leftUpperHand.dx * 1.3, c.leftUpperHand.dy * 0.7),
      'rightUpperHand': center + Offset(c.rightUpperHand.dx * 1.3, c.rightUpperHand.dy * 0.7),
      'leftUpperLeg': center + Offset(c.leftUpperLeg.dx * 1.2, c.leftUpperLeg.dy * 0.75),
      'rightUpperLeg': center + Offset(c.rightUpperLeg.dx * 1.2, c.rightUpperLeg.dy * 0.75),
    };
    final bp = Paint()..color = Colors.cyanAccent.withOpacity(0.85)..strokeWidth = 2.2..style = PaintingStyle.stroke;
    void link(String a, String b) {
      if (joints[a] != null && joints[b] != null) canvas.drawLine(joints[a]!, joints[b]!, bp);
    }
    link('body', 'head');
    link('body', 'leftUpperHand');
    link('body', 'rightUpperHand');
    link('body', 'leftUpperLeg');
    link('body', 'rightUpperLeg');
    for (final e in joints.entries) {
      final isSel = e.key == selectedKey || e.key == linkSource;
      canvas.drawCircle(e.value, isSel ? 7 : 5, Paint()..color = isSel ? Colors.amberAccent : Colors.white);
      canvas.drawCircle(e.value, isSel ? 9 : 6.5, Paint()..color = Colors.black..style = PaintingStyle.stroke..strokeWidth = 1.5);
    }
  }
  @override
  bool shouldRepaint(covariant _RigBonesPainter oldDelegate) => true;
}

class _PathOverlayPainter extends CustomPainter {
  final List<Offset> points;
  final bool highlight;
  _PathOverlayPainter(this.points, {this.highlight = false});
  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final c = Offset(size.width / 2, size.height / 2);
    final p = Paint()..color = (highlight ? Colors.cyanAccent : Colors.amberAccent).withOpacity(0.9)..strokeWidth = highlight ? 2.6 : 2.0..style = PaintingStyle.stroke;
    final path = Path()..moveTo(c.dx + points.first.dx, c.dy + points.first.dy);
    for (int i = 1; i < points.length; i++) path.lineTo(c.dx + points[i].dx, c.dy + points[i].dy);
    canvas.drawPath(path, p);
    final d = Paint()..color = Colors.redAccent;
    for (final pt in points) canvas.drawCircle(c + pt, highlight ? 5.5 : 4, d);
  }
  @override
  bool shouldRepaint(covariant _PathOverlayPainter oldDelegate) => oldDelegate.points != points || oldDelegate.highlight != highlight;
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

       
