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
  assembledRigs('Assembled Rigs', '06_Assembled_Rigs'),
  exports('Exports', '07_Exports');

  final String label, folderName;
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
enum ActionCategory { all, movement, talk, hands, lipSync, sleep, vehicle }
enum ActionPreset {
  idle(ActionCategory.movement, 'Idle'),
  walk(ActionCategory.movement, 'Walk'),
  walkTwo(ActionCategory.movement, 'Walk Two'),
  breathingHeavy(ActionCategory.movement, 'Breathing Heavy'),
  fearFullBody(ActionCategory.movement, 'Fear Full Body'),
  lookingAround(ActionCategory.movement, 'Looking Around'),
  doubt(ActionCategory.movement, 'Doubt'),
  headFlip(ActionCategory.movement, 'Head Flip'),
  slip(ActionCategory.movement, 'Slip'),
  sleepTwo(ActionCategory.sleep, 'Sleep Two'),
  talkLips(ActionCategory.talk, 'Talk Lips'),
  talkBothHand(ActionCategory.talk, 'Talk Both Hand'),
  talkLeftHand(ActionCategory.talk, 'Talk Left Hand'),
  talkRightHand(ActionCategory.talk, 'Talk Right Hand'),
  talkAngry(ActionCategory.talk, 'Talk Angry'),
  talkAngryHandOnly(ActionCategory.talk, 'Talk Angry Hand Only'),
  talkBothHandOnly(ActionCategory.talk, 'Talk Both Hand Only'),
  talkLeftHandOnly(ActionCategory.talk, 'Talk Left Hand Only'),
  playingHand(ActionCategory.hands, 'Playing Hand'),
  scaredFaceOne(ActionCategory.talk, 'Scared Face One'),
  scaredFaceTwo(ActionCategory.talk, 'Scared Face Two'),
  scaredFaceThree(ActionCategory.talk, 'Scared Face Three'),
  lookingSmallPropLeft(ActionCategory.hands, 'Looking at Small Prop Left'),
  lookingSmallPropRight(ActionCategory.hands, 'Looking at Small Prop Right'),
  propOnHeadHands(ActionCategory.hands, 'Prop on Head Hands'),
  leftHandEating(ActionCategory.hands, 'Left Hand Eating'),
  rightHandEating(ActionCategory.hands, 'Right Hand Eating'),
  carDrive(ActionCategory.vehicle, 'Car Drive'),
  carDriveTwo(ActionCategory.vehicle, 'Car Drive Two'),
  lipAEI(ActionCategory.lipSync, 'Lip A-E-I'),
  lipAngry(ActionCategory.lipSync, 'Lip Angry'),
  lipBMP(ActionCategory.lipSync, 'Lip B-M-P'),
  lipCDGK(ActionCategory.lipSync, 'Lip C-D-G-K-N-S-T-X-Y-Z'),
  lipChShJ(ActionCategory.lipSync, 'Lip Ch-Sh-J'),
  lipEE(ActionCategory.lipSync, 'Lip EE'),
  lipFV(ActionCategory.lipSync, 'Lip F-V'),
  lipHappy(ActionCategory.lipSync, 'Lip Happy'),
  lipIdle(ActionCategory.lipSync, 'Lip Idle'),
  lipL(ActionCategory.lipSync, 'Lip L'),
  lipO(ActionCategory.lipSync, 'Lip O'),
  lipQW(ActionCategory.lipSync, 'Lip QW'),
  lipR(ActionCategory.lipSync, 'Lip R'),
  lipSad(ActionCategory.lipSync, 'Lip Sad'),
  lipScared(ActionCategory.lipSync, 'Lip Scared'),
  lipShocked(ActionCategory.lipSync, 'Lip Shocked'),
  lipTh(ActionCategory.lipSync, 'Lip Th'),
  lipU(ActionCategory.lipSync, 'Lip U');

  final ActionCategory category;
  final String label;
  const ActionPreset(this.category, this.label);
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
  bool autoPoseDirection = false, pathGhostEnabled = true, flipLR = false;
  bool lipSync = true, autoBlink = true, forceBlink = false, pathLoop = true;
  bool visible = true, locked = false, lockScaleXY = true;
  bool shadowEnabled = false, rimLightingEnabled = false;
  int blinkIntervalFrames = 90, rimColorValue = 0xFFFFD54F;
  double pathRadius = 55, x = 0, y = 0, scaleX = 1, scaleY = 1;
  double rotation = 0, opacity = 1, speed = 1, charBlur = 0;
  double shadowDx = 0, shadowDy = 12, shadowOpacity = 0.55;
  double rimDx = 0, rimDy = -2, rimOpacity = 0.55;
  double tearLevel = 0.0, tearDx = 0.0, tearDy = 12.0, tearScale = 1.0, tearOpacity = 0.9;
  double sweatLevel = 0.0, sweatDx = 28.0, sweatDy = -14.0, sweatScale = 1.0, sweatOpacity = 0.9;
  double brightness = 0.0, contrast = 1.0, saturation = 1.0;
  final List<Offset> pathPoints = [
    const Offset(-110, 20),
    const Offset(0, -25),
    const Offset(110, 20),
  ];
  Emotion emotion = Emotion.neutral;
  ActionPreset action = ActionPreset.idle;
  final PartSlot hairBack = PartSlot(dy: -74, scaleX: 1.15, scaleY: 1.15);
  final PartSlot head = PartSlot(dy: -68), hairFront = PartSlot(dy: -84);
  final PartSlot beard = PartSlot(dy: -46, visible: false);
  final PartSlot eyes = PartSlot(dy: -78), eyesClosed = PartSlot(dy: -78);
  final PartSlot body = PartSlot(dy: 10);
  final PartSlot rightUpperHand = PartSlot(dx: 34, dy: 12), rightLowerHand = PartSlot(dx: 0, dy: 34);
  final PartSlot leftUpperHand = PartSlot(dx: -34, dy: 12), leftLowerHand = PartSlot(dx: 0, dy: 34);
  final PartSlot rightUpperLeg = PartSlot(dx: 24, dy: 52), rightLowerLeg = PartSlot(dx: 0, dy: 34);
  final PartSlot leftUpperLeg = PartSlot(dx: -20, dy: 52), leftLowerLeg = PartSlot(dx: 0, dy: 34);
  final PartSlot vehicle = PartSlot(dx: 0, dy: 64, scaleX: 1.2, scaleY: 1.2, visible: false);
  final PartSlot propR = PartSlot(dx: 56, dy: 28, visible: false);
  final PartSlot propL = PartSlot(dx: -56, dy: 28, visible: false);
  final PartSlot propMouth = PartSlot(dx: 40, dy: -40, visible: false);
  final List<PartSlot> mouths = List.generate(8, (_) => PartSlot(dy: -50));
  final List<PartSlot> brows = List.generate(8, (_) => PartSlot(dy: -92));

  static const List<String> mouthLabels = [
    'M1: Neutral', 'M2: Talk Open', 'M3: Angry', 'M4: Silent',
    'M5: Happy', 'M6: Sad', 'M7: Fear', 'M8: Surprised',
  ];
  static const List<String> browLabels = [
    'B1: Normal', 'B2: Raised', 'B3: Angry', 'B4: Flat',
    'B5: Happy', 'B6: Sad', 'B7: Fear', 'B8: Surprised',
  ];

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
      : (emotion == Emotion.talk && lipSync
          ? mouths[talkOpen ? 1 : 0]
          : mouths[emotion.index.clamp(0, 7)]);
  PartSlot activeBrow() => brows[emotion.index.clamp(0, 7)];
    Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'gender': gender, 'modelType': modelType.name,
        'viewPose': viewPose.name, 'pathMode': pathMode.name,
        'autoPoseDirection': autoPoseDirection, 'pathGhostEnabled': pathGhostEnabled,
        'flipLR': flipLR, 'lipSync': lipSync, 'autoBlink': autoBlink,
        'forceBlink': forceBlink, 'pathLoop': pathLoop, 'visible': visible,
        'locked': locked, 'lockScaleXY': lockScaleXY, 'shadowEnabled': shadowEnabled,
        'rimLightingEnabled': rimLightingEnabled, 'rimColorValue': rimColorValue,
        'blinkIntervalFrames': blinkIntervalFrames, 'pathRadius': pathRadius,
        'pathPoints': pathPoints.map((p) => {'dx': p.dx, 'dy': p.dy}).toList(),
        'emotion': emotion.name, 'action': action.name,
        'x': x, 'y': y, 'scaleX': scaleX, 'scaleY': scaleY, 'rotation': rotation,
        'opacity': opacity, 'speed': speed, 'charBlur': charBlur,
        'shadowDx': shadowDx, 'shadowDy': shadowDy, 'shadowOpacity': shadowOpacity,
        'rimDx': rimDx, 'rimDy': rimDy, 'rimOpacity': rimOpacity,
        'tearLevel': tearLevel, 'tearDx': tearDx, 'tearDy': tearDy,
        'tearScale': tearScale, 'tearOpacity': tearOpacity,
        'sweatLevel': sweatLevel, 'sweatDx': sweatDx, 'sweatDy': sweatDy,
        'sweatScale': sweatScale, 'sweatOpacity': sweatOpacity,
        'brightness': brightness, 'contrast': contrast, 'saturation': saturation,
        'hairBack': hairBack.toJson(), 'head': head.toJson(), 'hairFront': hairFront.toJson(),
        'beard': beard.toJson(), 'eyes': eyes.toJson(), 'eyesClosed': eyesClosed.toJson(),
        'body': body.toJson(), 'rightUpperHand': rightUpperHand.toJson(),
        'rightLowerHand': rightLowerHand.toJson(), 'leftUpperHand': leftUpperHand.toJson(),
        'leftLowerHand': leftLowerHand.toJson(), 'rightUpperLeg': rightUpperLeg.toJson(),
        'rightLowerLeg': rightLowerLeg.toJson(), 'leftUpperLeg': leftUpperLeg.toJson(),
        'leftLowerLeg': leftLowerLeg.toJson(), 'vehicle': vehicle.toJson(),
        'propR': propR.toJson(), 'propL': propL.toJson(), 'propMouth': propMouth.toJson(),
        'mouths': mouths.map((e) => e.toJson()).toList(),
        'brows': brows.map((e) => e.toJson()).toList(),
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
    rimColorValue = (m['rimColorValue'] as num?)?.toInt() ?? rimColorValue;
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
    shadowDx = (m['shadowDx'] as num?)?.toDouble() ?? shadowDx;
    shadowDy = (m['shadowDy'] as num?)?.toDouble() ?? shadowDy;
    shadowOpacity = (m['shadowOpacity'] as num?)?.toDouble() ?? shadowOpacity;
    rimDx = (m['rimDx'] as num?)?.toDouble() ?? rimDx;
    rimDy = (m['rimDy'] as num?)?.toDouble() ?? rimDy;
    rimOpacity = (m['rimOpacity'] as num?)?.toDouble() ?? rimOpacity;
    tearLevel = (m['tearLevel'] as num?)?.toDouble() ?? tearLevel;
    tearDx = (m['tearDx'] as num?)?.toDouble() ?? tearDx;
    tearDy = (m['tearDy'] as num?)?.toDouble() ?? tearDy;
    tearScale = (m['tearScale'] as num?)?.toDouble() ?? tearScale;
    tearOpacity = (m['tearOpacity'] as num?)?.toDouble() ?? tearOpacity;
    sweatLevel = (m['sweatLevel'] as num?)?.toDouble() ?? sweatLevel;
    sweatDx = (m['sweatDx'] as num?)?.toDouble() ?? sweatDx;
    sweatDy = (m['sweatDy'] as num?)?.toDouble() ?? sweatDy;
    sweatScale = (m['sweatScale'] as num?)?.toDouble() ?? sweatScale;
    sweatOpacity = (m['sweatOpacity'] as num?)?.toDouble() ?? sweatOpacity;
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
      for (int i = 0; i < 8 && i < mList.length; i++) mouths[i].applyJson(mList[i] as Map<String, dynamic>?);
    }
    final bList = m['brows'] as List?;
    if (bList != null) {
      for (int i = 0; i < 8 && i < bList.length; i++) brows[i].applyJson(bList[i] as Map<String, dynamic>?);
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
  final TextEditingController _animSearchCtrl = TextEditingController();
  StudioTab _tab = StudioTab.parts;
  ActionCategory _actionCat = ActionCategory.all;
  StudioLibraryFolder _activeFolder = StudioLibraryFolder.assembledRigs;
  TouchAdjustTool _touchTool = TouchAdjustTool.none;
  bool _stageEmptyMode = true, _playing = false, _rendering = false;
  bool _showPathOverlay = false, _editPathMode = false, _loadingFolder = false;
  bool _maskEnabled = false, _animateMask = false, _camAnimEnabled = true;
  String? _selectedClipId, _playingAudioPath, _audioPath;
  String _animSearch = '', _activeTrack = 'char', _audioName = 'None', _lastSaved = '', _selectedPartKey = 'head';
  StudioMaskMode _maskMode = StudioMaskMode.none;
  double? _stageAspectRatio = 16 / 9;
  double _stageScale = 1.0, _maskSize = 0.92, _camShake = 0.0, _camZoom = 1.0, _volume = 0.85;
  Offset _camPan = Offset.zero;
  final int _fps = 30;
  int _frame = 0, _exportMinutes = 1, _selectedChar = 0, _selectedScene = 0, _selectedLayerIdx = 0;
  Timer? _timer;
  final List<String> _undoStack = [];
  Map<String, dynamic> _namedRigs = {}, _customAnimations = {};
  List<FileSystemEntity> _folderFiles = [];
  final List<CameraKeyframe> _camKeys = [const CameraKeyframe(frame: 0, zoom: 1.0, panX: 0, panY: 0, shake: 0)];
  final List<CustomKeyPose> _keyPoses = [];
  final List<StudioCharacter> _savedChars = [], _chars = [];
  final List<SceneItem> _scenes = [SceneItem('Scene 1')];
  final List<StageLayerItem> _layers = [
    StageLayerItem(id: 'l_bg', title: 'Background', type: StageLayerType.bg, pathEnabled: false, pathMode: PathMoveMode.horizontal),
    StageLayerItem(id: 'l_loop', title: 'Birds Loop', type: StageLayerType.looper, preset: 'birds', pathEnabled: true, pathMode: PathMoveMode.horizontal),
    StageLayerItem(id: 'l_ov', title: 'Rain Overlay', type: StageLayerType.overlay, preset: 'rain', opacity: 0.45),
    StageLayerItem(id: 'l_vfx', title: 'Glow VFX', type: StageLayerType.vfx, preset: 'glow', opacity: 0.12),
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
    _loadCustomAnimations();
    _refreshFolderFiles();
    _loadSavedRigsFromDisk();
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
      final files = dir.listSync().whereType<File>().where((f) => f.path.toLowerCase().endsWith('.json')).toList()
        ..sort((a, b) => b.path.compareTo(a.path));
      final loaded = <StudioCharacter>[];
      for (final f in files) {
        final raw = jsonDecode(await f.readAsString());
        if (raw is Map<String, dynamic> && raw.containsKey('head')) {
          loaded.add(StudioCharacter(
            raw['id']?.toString() ?? f.uri.pathSegments.last,
            raw['name']?.toString() ?? f.uri.pathSegments.last.replaceAll('.json', ''),
          )..applyJson(raw));
        }
      }
      if (mounted) setState(() => _savedChars..clear()..addAll(loaded));
    } catch (_) {}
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
        copy.x = ((_chars.length % 3) - 1) * 55.0;
        copy.y = 0;
        copy.visible = true;
        copy.locked = false;
        _chars.add(copy);
        _selectedChar = _chars.length - 1;
        if (!_layers.any((l) => l.type == StageLayerType.character)) {
          _layers.add(StageLayerItem(id: 'l_char_${DateTime.now().microsecondsSinceEpoch}', title: 'Characters', type: StageLayerType.character));
        }
        final cid = 'ch_${copy.id}';
        _charClips.add(TimelineClip(id: cid, title: copy.name, startSec: _curSec, durationSec: 15, charId: copy.id, poseOverride: copy.viewPose, actionOverride: copy.action));
        _selectedClipId = cid;
      } else {
        _chars[_selectedChar.clamp(0, _chars.length - 1)]..name = result.name..applyJson(result.toJson());
      }
      _lastSaved = file.path;
    });
    await _refreshFolderFiles();
    _toast('Saved & added to Video Studio');
  }
    Future<void> _loadCustomAnimations() async {
    try {
      final f = await _customAnimFile();
      if (!await f.exists()) return;
      final raw = jsonDecode(await f.readAsString());
      if (raw is Map<String, dynamic> && mounted) {
        setState(() => _customAnimations = raw);
      }
    } catch (_) {}
  }

  Future<File> _customAnimFile() async {
    final dir = await _folderDir(StudioLibraryFolder.animations);
    return File('${dir.path}/custom_animations.json');
  }

  Future<void> _saveCustomAnimationDialog() async {
    final ctrl = TextEditingController(text: 'Anim_${_customAnimations.length + 1}');
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save Custom Animation'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(hintText: 'Animation name')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (name == null || name.isEmpty || _chars.isEmpty) return;
    _customAnimations[name] = _c.toJson();
    final f = await _customAnimFile();
    await f.writeAsString(jsonEncode(_customAnimations));
    if (mounted) setState(() => _lastSaved = f.path);
    _toast('Saved animation: $name');
  }

  void _applyCustomAnimation(String name) {
    final raw = _customAnimations[name];
    if (raw is! Map || _chars.isEmpty) return;
    _pushUndo();
    setState(() => _c.applyJson(Map<String, dynamic>.from(raw)));
  }

  void _captureCharKeyframe() {
    if (_chars.isEmpty) return;
    _pushUndo();
    setState(() {
      _keyPoses.removeWhere((k) => k.frame == _frame);
      _keyPoses.add(CustomKeyPose(frame: _frame, poseData: _c.toJson()));
    });
    _toast('Keyframe @ frame $_frame');
  }

  void _addCameraKeyframe() {
    _pushUndo();
    setState(() {
      _camKeys.removeWhere((k) => k.frame == _frame);
      _camKeys.add(CameraKeyframe(frame: _frame, zoom: _camZoom, panX: _camPan.dx, panY: _camPan.dy, shake: _camShake));
    });
    _toast('Cam key @ frame $_frame');
  }

  CameraKeyframe _effectiveCameraAtFrame(int frame) {
    if (!_camAnimEnabled || _camKeys.isEmpty) {
      return CameraKeyframe(frame: frame, zoom: _camZoom, panX: _camPan.dx, panY: _camPan.dy, shake: _camShake);
    }
    final sorted = [..._camKeys]..sort((a, b) => a.frame.compareTo(b.frame));
    CameraKeyframe chosen = sorted.first;
    for (final k in sorted) {
      if (k.frame <= frame) chosen = k;
    }
    return chosen;
  }
    Future<void> _refreshFolderFiles() async {
    if (mounted) setState(() => _loadingFolder = true);
    try {
      final dir = await _folderDir(_activeFolder);
      final files = dir.listSync()..sort((a, b) => b.path.compareTo(a.path));
      if (mounted) setState(() => _folderFiles = files);
    } catch (_) {}
    if (mounted) setState(() => _loadingFolder = false);
  }

  Future<void> _importIntoActiveFolder() async {
    final mime = switch (_activeFolder) {
      StudioLibraryFolder.audio => 'audio/*',
      StudioLibraryFolder.animations || StudioLibraryFolder.assembledRigs => 'application/json',
      _ => 'image/*',
    };
    final p = await _pickFile(mime);
    if (p == null) return;
    final dir = await _folderDir(_activeFolder);
    final src = File(p);
    if (await src.exists()) {
      await src.copy('${dir.path}/${p.split('/').last}');
    }
    await _refreshFolderFiles();
    _toast('Added to ${_activeFolder.label}');
  }

  void _addSavedCharacterToStage(StudioCharacter sc) {
    _pushUndo();
    setState(() {
      _stageEmptyMode = false;
      final copy = StudioCharacter('stage_${DateTime.now().microsecondsSinceEpoch}', sc.name, modelType: sc.modelType)..applyJson(sc.toJson());
      copy.x = ((_chars.length % 3) - 1) * 55.0;
      copy.visible = true;
      _chars.add(copy);
      _selectedChar = _chars.length - 1;
      final cid = 'ch_${copy.id}';
      _charClips.add(TimelineClip(id: cid, title: copy.name, startSec: _curSec, durationSec: 15, charId: copy.id, poseOverride: copy.viewPose, actionOverride: copy.action));
      _selectedClipId = cid;
    });
  }

  void _deleteSelectedCharacter() {
    if (_chars.isEmpty) return;
    _pushUndo();
    final idx = _selectedChar.clamp(0, _chars.length - 1);
    final removed = _chars.removeAt(idx);
    _charClips.removeWhere((cl) => cl.charId == removed.id);
    setState(() {
      _selectedChar = _chars.isEmpty ? 0 : _selectedChar.clamp(0, _chars.length - 1);
      _stageEmptyMode = _chars.isEmpty;
    });
  }

  void _clearStageToEmpty() {
    _pushUndo();
    setState(() {
      _stageEmptyMode = true;
      _chars.clear();
      _charClips.clear();
      _selectedClipId = null;
    });
  }

  Future<void> _useFolderEntity(FileSystemEntity entity) async {
    if (entity is! File) return;
    final p = entity.path;
    if (p.toLowerCase().endsWith('.json')) {
      try {
        final raw = jsonDecode(await entity.readAsString());
        if (raw is Map<String, dynamic> && raw.containsKey('head')) {
          final sc = StudioCharacter(raw['id']?.toString() ?? 'rig', raw['name']?.toString() ?? 'Rig')..applyJson(raw);
          _addSavedCharacterToStage(sc);
          return;
        }
      } catch (_) {}
    }
    _pushUndo();
    setState(() {
      if (_activeFolder == StudioLibraryFolder.audio) {
        _audioPath = p;
        _audioName = p.split('/').last;
      } else if (_activeFolder == StudioLibraryFolder.backgrounds) {
        _scene.bgPath = p;
        _scene.greenBg = false;
      } else if (_chars.isNotEmpty) {
        _slotByKey(_c, _selectedPartKey)..path = p..visible = true;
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
    }));
    if (_undoStack.length > 25) _undoStack.removeAt(0);
  }

    void _undo() {
    if (_undoStack.isEmpty) return;
    final snap = jsonDecode(_undoStack.removeLast()) as Map<String, dynamic>;
    setState(() {
      _frame = (snap['frame'] as num?)?.toInt() ?? _frame;
      _selectedChar = (snap['selectedChar'] as num?)?.toInt() ?? _selectedChar;
      _selectedLayerIdx = (snap['selectedLayerIdx'] as num?)?.toInt() ?? _selectedLayerIdx;
      final cList = snap['chars'] as List?;
      if (cList != null) {
        _chars.clear();
        for (final e in cList) {
          if (e is Map) {
            final m = Map<String, dynamic>.from(e);
            _chars.add(
              StudioCharacter(
                m['id']?.toString() ?? 'c',
                m['name']?.toString() ?? 'Char',
              )..applyJson(m),
            );
          }
        }
      }
      final lList = snap['layers'] as List?;
      if (lList != null) {
        _layers.clear();
        for (final e in lList) {
          if (e is Map) {
            _layers.add(StageLayerItem.fromJson(Map<String, dynamic>.from(e)));
          }
        }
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
    String? path;
    if (type == StageLayerType.object) path = await _pickFile('image/*');
    _pushUndo();
    setState(() {
      _layers.add(StageLayerItem(id: 'lyr_${DateTime.now().microsecondsSinceEpoch}', title: title, type: type, preset: preset, path: path));
      _selectedLayerIdx = _layers.length - 1;
    });
  }

  List<TimelineClip> _clipsForTrack(String tr) => tr == 'bg' ? _bgClips : (tr == 'audio' ? _audioClips : _charClips);
  TimelineClip? _findClipAtSec(List<TimelineClip> clips, double sec) {
    for (final cl in clips) {
      if (sec >= cl.startSec && sec <= cl.endSec) return cl;
    }
    return clips.isEmpty ? null : clips.first;
  }

  TimelineClip? _activeClip(String tr) {
    final clips = _clipsForTrack(tr);
    if (_selectedClipId != null) {
      for (final cl in clips) {
        if (cl.id == _selectedClipId) return cl;
      }
    }
    return _findClipAtSec(clips, _curSec);
  }
    void _splitSelectedTrack() {
    final clips = _clipsForTrack(_activeTrack);
    final idx = clips.indexWhere((c1) => c1.id == _selectedClipId);
    final targetIdx = idx >= 0 ? idx : clips.indexWhere((c1) => _curSec >= c1.startSec && _curSec <= c1.endSec);
    if (targetIdx < 0) return;
    final src = clips[targetIdx];
    final splitAt = _curSec.clamp(src.startSec + 0.5, src.endSec - 0.5);
    if (splitAt <= src.startSec || splitAt >= src.endSec) return;
    _pushUndo();
    setState(() {
      final right = TimelineClip(id: 'clip_${DateTime.now().microsecondsSinceEpoch}', title: '${src.title} (2)', startSec: splitAt, durationSec: src.endSec - splitAt, path: src.path, greenBg: src.greenBg, charId: src.charId, poseOverride: src.poseOverride, actionOverride: src.actionOverride);
      src.durationSec = splitAt - src.startSec;
      clips.insert(targetIdx + 1, right);
      _selectedClipId = right.id;
    });
  }

  void _deleteSelectedClip() {
    if (_activeTrack == 'char') {
      _deleteSelectedCharacter();
      return;
    }
    final clips = _clipsForTrack(_activeTrack);
    if (clips.length <= 1) return;
    _pushUndo();
    setState(() {
      clips.removeWhere((c1) => c1.id == _selectedClipId);
      _selectedClipId = clips.isNotEmpty ? clips.first.id : null;
    });
  }

  void _replaceSelectedClip() async {
    final cl = _activeClip(_activeTrack);
    if (cl == null) return;
    final p = await _pickFile(_activeTrack == 'audio' ? 'audio/*' : 'image/*');
    if (p == null) return;
    _pushUndo();
    setState(() {
      cl.path = p;
      cl.title = p.split('/').last;
      if (_activeTrack == 'bg') {
        _scene.bgPath = p;
        _scene.greenBg = false;
      } else if (_activeTrack == 'audio') {
        _audioPath = p;
        _audioName = cl.title;
      }
    });
  }

  void _addNextClip() {
    final clips = _clipsForTrack(_activeTrack);
    double s = 0;
    for (final cl in clips) {
      if (cl.endSec > s) s = cl.endSec;
    }
    _pushUndo();
    setState(() {
      final nc = TimelineClip(id: 'clip_${DateTime.now().microsecondsSinceEpoch}', title: 'Clip ${clips.length + 1}', startSec: s, durationSec: 10);
      clips.add(nc);
      _selectedClipId = nc.id;
    });
  }

  Future<String?> _pickFile(String mime) async {
    try {
      final res = await _channel.invokeMethod('pickFile', {'mime': mime});
      return res?.toString();
    } catch (_) {
      return null;
    }
  }

  PartSlot _slotByKey(StudioCharacter c, String key) {
    if (key.startsWith('mouth_')) return c.mouths[(int.tryParse(key.split('_').last) ?? 0).clamp(0, 7)];
    if (key.startsWith('brow_')) return c.brows[(int.tryParse(key.split('_').last) ?? 0).clamp(0, 7)];
    return switch (key) {
      'hairBack' => c.hairBack, 'hairFront' => c.hairFront, 'beard' => c.beard, 'eyes' => c.eyes, 'eyesClosed' => c.eyesClosed, 'body' => c.body,
      'rightUpperHand' => c.rightUpperHand, 'rightLowerHand' => c.rightLowerHand, 'leftUpperHand' => c.leftUpperHand, 'leftLowerHand' => c.leftLowerHand,
      'rightUpperLeg' => c.rightUpperLeg, 'rightLowerLeg' => c.rightLowerLeg, 'leftUpperLeg' => c.leftUpperLeg, 'leftLowerLeg' => c.leftLowerLeg,
      'vehicle' => c.vehicle, 'propR' => c.propR, 'propL' => c.propL, 'propMouth' => c.propMouth, _ => c.head,
    };
  }

  Future<void> _attachPart(String key) async {
    if (_chars.isEmpty) return;
    final p = await _pickFile('image/*');
    if (p == null) return;
    _pushUndo();
    setState(() => _slotByKey(_c, key)..path = p..visible = true);
  }
    void _togglePlay() {
    if (_playing) {
      _timer?.cancel();
      setState(() => _playing = false);
      return;
    }
    setState(() => _playing = true);
    _timer = Timer.periodic(Duration(milliseconds: (1000 / _fps).round()), (_) {
      if (!mounted) return;
      setState(() {
        _frame++;
        if (_animateMask) {
          _maskSize = 0.25 + 0.75 * ((_frame % 90) / 90.0);
        }
      });
    });
  }

  Future<void> _exportMp4() async {
    if (_rendering) return;
    setState(() => _rendering = true);
    try {
      final dir = await _folderDir(StudioLibraryFolder.exports);
      final outPath = '${dir.path}/toon_${DateTime.now().millisecondsSinceEpoch}.mp4';
      await _channel.invokeMethod('renderVideo', {
        'outPath': outPath,
        'fps': _fps,
        'seconds': _exportMinutes * 60,
        'width': 1280,
        'height': 720,
      });
      if (mounted) setState(() => _lastSaved = outPath);
      _toast('Exported: $outPath');
    } catch (e) {
      _toast('Export error: $e');
    } finally {
      if (mounted) setState(() => _rendering = false);
    }
  }

  Future<void> _snapshotPng() async {
    try {
      final boundary = _stageKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final img = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return;
      final dir = await _folderDir(StudioLibraryFolder.exports);
      final f = File('${dir.path}/snap_${DateTime.now().millisecondsSinceEpoch}.png');
      await f.writeAsBytes(bytes.buffer.asUint8List());
      if (mounted) setState(() => _lastSaved = f.path);
      _toast('Saved PNG: ${f.path}');
    } catch (e) {
      _toast('Snapshot error: $e');
    }
  }

  Future<void> _saveAssembledRigToFolder() async {
    if (_chars.isEmpty) return;
    final dir = await _folderDir(StudioLibraryFolder.assembledRigs);
    final f = File('${dir.path}/${_c.name.replaceAll(' ', '_')}_${_c.id}.json');
    await f.writeAsString(jsonEncode(_c.toJson()));
    if (mounted) setState(() => _lastSaved = f.path);
    _toast('Saved rig: ${f.path}');
  }

  Future<void> _saveNamedRigDialog() async {
    if (_chars.isEmpty) return;
    final ctrl = TextEditingController(text: _c.name);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save Named Rig'),
        content: TextField(controller: ctrl),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    _namedRigs[name] = _c.toJson();
    final dir = await _folderDir(StudioLibraryFolder.assembledRigs);
    final f = File('${dir.path}/${name.replaceAll(' ', '_')}.json');
    await f.writeAsString(jsonEncode(_namedRigs[name]));
    if (mounted) setState(() => _lastSaved = f.path);
    await _loadSavedRigsFromDisk();
    _toast('Saved: $name');
  }
    @override
  void dispose() {
    _timer?.cancel();
    _animSearchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cam = _effectiveCameraAtFrame(_frame);
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          SizedBox(width: 24, height: 24, child: CustomPaint(painter: _ToonStudioLogoPainter())),
          const SizedBox(width: 8),
          const Text('My Toon Studio', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        ]),
        actions: [
          IconButton(onPressed: _undoStack.isEmpty ? null : _undo, icon: const Icon(Icons.undo)),
          IconButton(onPressed: _togglePlay, icon: Icon(_playing ? Icons.pause : Icons.play_arrow)),
          IconButton(onPressed: _rendering ? null : _exportMp4, icon: const Icon(Icons.movie_creation_outlined)),
        ],
      ),
      body: Column(children: [
        Expanded(
          flex: 5,
          child: Container(
            color: Colors.black,
            child: Center(
              child: AspectRatio(
                aspectRatio: _stageAspectRatio ?? 16 / 9,
                child: RepaintBoundary(
                  key: _stageKey,
                  child: ClipPath(
                    clipper: _StudioPathMaskClipper(mode: _maskEnabled ? _maskMode : StudioMaskMode.none, progress: _maskSize),
                    child: Transform.scale(
                      scale: cam.zoom * _stageScale,
                      child: Transform.translate(
                        offset: Offset(cam.panX + _camPan.dx, cam.panY + _camPan.dy),
                        child: Stack(fit: StackFit.expand, children: [
                          if (_scene.greenBg) Container(color: const Color(0xFF00FF00))
                          else if (_scene.bgPath != null) Image.file(File(_scene.bgPath!), fit: BoxFit.cover)
                          else Container(color: const Color(0xFF101520)),
                          for (final l in _layers)
                            if (l.visible && l.type == StageLayerType.overlay && l.preset == 'rain')
                              IgnorePointer(child: CustomPaint(painter: _OverlayEffectPainter(frame: _frame, preset: 'rain'))),
                          for (int i = 0; i < _chars.length; i++)
                            if (_chars[i].visible)
                              GestureDetector(
                                onTap: () => setState(() => _selectedChar = i),
                                onPanUpdate: _chars[i].locked
                                    ? null
                                    : (d) {
                                        if (i == _selectedChar && _editPathMode) {
                                          setState(() => _chars[i].pathPoints.add(Offset(_chars[i].x + d.delta.dx, _chars[i].y + d.delta.dy)));
                                        } else {
                                          setState(() {
                                            _chars[i].x += d.delta.dx;
                                            _chars[i].y += d.delta.dy;
                                          });
                                        }
                                      },
                                child: _drawCharStatic(_chars[i], _chars[i].forceBlink || (_chars[i].autoBlink && (_frame % _chars[i].blinkIntervalFrames) < 5), _chars[i].emotion == Emotion.talk && (_frame % 10) < 5, t: _frame / _fps),
                              ),
                          if (_showPathOverlay && _chars.isNotEmpty)
                            IgnorePointer(child: CustomPaint(painter: _PathOverlayPainter(_c.pathPoints, highlight: _editPathMode))),
                          if (_stageEmptyMode && _chars.isEmpty)
                            Center(child: Text('Tap + Char to add', style: TextStyle(color: Colors.white.withOpacity(0.5)))),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        _buildTabBar(),
        Expanded(flex: 5, child: _buildTabPanel()),
      ]),
    );
  }
    Widget _buildTabBar() => SizedBox(
        height: 40,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 6), children: [
          for (final t in StudioTab.values)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: ChoiceChip(label: Text(t.name, style: const TextStyle(fontSize: 11)), selected: _tab == t, onSelected: (_) => setState(() => _tab = t)),
            ),
        ]),
      );

  Widget _buildTabPanel() => switch (_tab) {
        StudioTab.parts => ListView(padding: const EdgeInsets.all(8), children: [
            Wrap(spacing: 6, children: [
              FilledButton.icon(onPressed: () => _openCharacterBuilder(createNew: true), icon: const Icon(Icons.person_add, size: 16), label: const Text('+ Char')),
              OutlinedButton.icon(onPressed: _chars.isEmpty ? null : () => _openCharacterBuilder(createNew: false), icon: const Icon(Icons.edit, size: 16), label: const Text('Edit Rig')),
              OutlinedButton.icon(onPressed: _clearStageToEmpty, icon: const Icon(Icons.clear_all, size: 16), label: const Text('Clear')),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 5, runSpacing: 4, children: [
              for (final k in _allPartKeys) ChoiceChip(label: Text(k, style: const TextStyle(fontSize: 10)), selected: _selectedPartKey == k, onSelected: (_) => setState(() => _selectedPartKey = k)),
            ]),
            const SizedBox(height: 6),
            FilledButton.icon(onPressed: _chars.isEmpty ? null : () => _attachPart(_selectedPartKey), icon: const Icon(Icons.upload), label: Text('Attach PNG: $_selectedPartKey')),
          ]),
        StudioTab.characters => ListView(padding: const EdgeInsets.all(8), children: [
            for (int i = 0; i < _chars.length; i++)
              ListTile(
                dense: true,
                selected: i == _selectedChar,
                title: Text(_chars[i].name),
                subtitle: Text('${_chars[i].modelType.label} • ${_chars[i].viewPose.label}'),
                trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () { _selectedChar = i; _deleteSelectedCharacter(); }),
                onTap: () => setState(() => _selectedChar = i),
              ),
          ]),
        StudioTab.library => ListView(padding: const EdgeInsets.all(8), children: [
            Wrap(spacing: 6, children: [
              for (final f in StudioLibraryFolder.values)
                ChoiceChip(label: Text(f.label, style: const TextStyle(fontSize: 10)), selected: _activeFolder == f, onSelected: (_) { setState(() => _activeFolder = f); _refreshFolderFiles(); }),
            ]),
            const SizedBox(height: 6),
            FilledButton.icon(onPressed: _importIntoActiveFolder, icon: const Icon(Icons.add), label: const Text('Import')),
            if (_loadingFolder) const LinearProgressIndicator(),
            for (final e in _folderFiles) ListTile(dense: true, title: Text(e.path.split('/').last), onTap: () => _useFolderEntity(e)),
          ]),
        StudioTab.layers => ListView(padding: const EdgeInsets.all(8), children: [
            Row(children: [
              IconButton(onPressed: () => _moveLayer(-1), icon: const Icon(Icons.arrow_upward)),
              IconButton(onPressed: () => _moveLayer(1), icon: const Icon(Icons.arrow_downward)),
              const SizedBox(width: 8),
              OutlinedButton(onPressed: () => _addStageLayer(StageLayerType.object, 'prop', 'Prop'), child: const Text('+ Prop')),
            ]),
            for (int i = 0; i < _layers.length; i++)
              CheckboxListTile(dense: true, value: _layers[i].visible, title: Text(_layers[i].title), onChanged: (v) => setState(() => _layers[i].visible = v ?? true)),
          ]),
        StudioTab.scenes => ListView(padding: const EdgeInsets.all(8), children: [
            SwitchListTile(dense: true, title: const Text('Green BG'), value: _scene.greenBg, onChanged: (v) => setState(() => _scene.greenBg = v)),
            FilledButton.icon(onPressed: () async { final p = await _pickFile('image/*'); if (p != null) setState(() { _scene.bgPath = p; _scene.greenBg = false; }); }, icon: const Icon(Icons.image), label: const Text('Pick BG')),
          ]),
        StudioTab.properties => _chars.isEmpty
            ? const Center(child: Text('Add a character first'))
            : ListView(padding: const EdgeInsets.all(8), children: [
                Text(_c.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                _slider('Pos X', _c.x, -220, 220, (v) => _c.x = v),
                _slider('Pos Y', _c.y, -180, 180, (v) => _c.y = v),
                _slider('Scale', _c.scaleX, 0.25, 3.0, (v) { _c.scaleX = v; if (_c.lockScaleXY) _c.scaleY = v; }),
                SwitchListTile(dense: true, title: const Text('Shadow'), value: _c.shadowEnabled, onChanged: (v) => setState(() => _c.shadowEnabled = v)),
                SwitchListTile(dense: true, title: const Text('Rim Lighting'), value: _c.rimLightingEnabled, onChanged: (v) => setState(() => setState(() => _c.rimLightingEnabled = v) as bool)),
                SwitchListTile(dense: true, title: const Text('Path Overlay'), value: _showPathOverlay, onChanged: (v) => setState(() => _showPathOverlay = v)),
                SwitchListTile(dense: true, title: const Text('Edit Path'), value: _editPathMode, onChanged: (v) => setState(() => _editPathMode = v)),
              ]),
        StudioTab.audio => ListView(padding: const EdgeInsets.all(8), children: [
            FilledButton.icon(onPressed: () async { final p = await _pickFile('audio/*'); if (p != null) setState(() { _audioPath = p; _audioName = p.split('/').last; }); }, icon: const Icon(Icons.audiotrack), label: const Text('Pick Audio')),
            Text('Audio: $_audioName'),
            _slider('Volume', _volume, 0, 1, (v) async { _volume = v; try { await _channel.invokeMethod('setVolume', {'volume': v}); } catch (_) {} }),
          ]),
        StudioTab.timeline => ListView(padding: const EdgeInsets.all(8), children: [
            Text('Frame: $_frame / ${_exportMinutes * 60 * _fps}'),
            _slider('Scrub', _frame.toDouble(), 0, 1800, (v) => _frame = v.round()),
            Wrap(spacing: 6, children: [
              FilledButton.icon(onPressed: _captureCharKeyframe, icon: const Icon(Icons.key, size: 16), label: Text('Key (${_keyPoses.length})')),
              FilledButton.icon(onPressed: _addNextClip, icon: const Icon(Icons.add, size: 16), label: const Text('Add')),
              OutlinedButton.icon(onPressed: _splitSelectedTrack, icon: const Icon(Icons.content_cut, size: 16), label: const Text('Split')),
              OutlinedButton.icon(onPressed: _deleteSelectedClip, icon: const Icon(Icons.delete_outline, size: 16), label: const Text('Delete')),
              OutlinedButton.icon(onPressed: _replaceSelectedClip, icon: const Icon(Icons.swap_horiz, size: 16), label: const Text('Replace')),
            ]),
          ]),
        StudioTab.exportTab => ListView(padding: const EdgeInsets.all(8), children: [
            Wrap(spacing: 6, children: [
              for (final m in [1, 5, 10, 20]) ChoiceChip(label: Text('${m}m'), selected: _exportMinutes == m, onSelected: (_) => setState(() => _exportMinutes = m)),
            ]),
            const SizedBox(height: 6),
            Wrap(spacing: 6, children: [
              FilledButton.icon(onPressed: _rendering ? null : _exportMp4, icon: const Icon(Icons.movie), label: Text(_rendering ? 'Exporting...' : 'MP4')),
              OutlinedButton.icon(onPressed: _snapshotPng, icon: const Icon(Icons.image), label: const Text('PNG')),
              OutlinedButton.icon(onPressed: _saveAssembledRigToFolder, icon: const Icon(Icons.folder_special), label: const Text('Save Assembled')),
              OutlinedButton.icon(onPressed: _saveNamedRigDialog, icon: const Icon(Icons.bookmark_add), label: const Text('Save Named')),
              OutlinedButton.icon(onPressed: _saveCustomAnimationDialog, icon: const Icon(Icons.animation), label: const Text('Save Anim')),
            ]),
            if (_lastSaved.isNotEmpty) Text('Saved: $_lastSaved', style: const TextStyle(fontSize: 11)),
          ]),
      };

  Widget _slider(String label, double val, double min, double max, void Function(double) onSet) => Row(children: [
        SizedBox(width: 86, child: Text('$label: ${val.toStringAsFixed(1)}', style: const TextStyle(fontSize: 11))),
        Expanded(child: Slider(value: val.clamp(min, max), min: min, max: max, onChangeStart: (_) => _pushUndo(), onChanged: (v) => setState(() => onSet(v)))),
      ]);

  static Widget _drawCharStatic(StudioCharacter c, bool blink, bool talkOpen, {double t = 0}) {
    final pulse = math.sin(t * 2.4);
    double bob = pulse * 1.5, armLA = 0, armRA = 0, lowerArmLA = 0, lowerArmRA = 0, legLA = 0, legRA = 0, lowerLegLA = 0, lowerLegRA = 0, headTilt = 0, bodyRot = 0;
    switch (c.action) {
      case ActionPreset.walk || ActionPreset.walkTwo:
        bob = pulse * 5; armLA = -pulse * 0.48; armRA = pulse * 0.48; lowerArmLA = -pulse.abs() * 0.35; lowerArmRA = -pulse.abs() * 0.35; legLA = pulse * 0.45; legRA = -pulse * 0.45; lowerLegLA = (pulse > 0 ? pulse : 0) * 0.4; lowerLegRA = (-pulse > 0 ? -pulse : 0) * 0.4;
      case ActionPreset.talkBothHand || ActionPreset.talkBothHandOnly:
        armLA = -0.6 + pulse * 0.35; armRA = -0.6 - pulse * 0.35;
      case ActionPreset.talkLeftHand || ActionPreset.talkLeftHandOnly:
        armLA = -0.7 + pulse * 0.35;
      case ActionPreset.talkRightHand:
        armRA = -0.7 - pulse * 0.35;
      case ActionPreset.talkAngry || ActionPreset.talkAngryHandOnly:
        headTilt = 0.08; armRA = -0.9 + pulse * 0.4;
      case ActionPreset.playingHand || ActionPreset.propOnHeadHands:
        armLA = -0.8 + pulse * 0.3; armRA = -0.8 - pulse * 0.3;
      case ActionPreset.leftHandEating:
        armLA = -1.25 - pulse.abs() * 0.25; lowerArmLA = -0.5;
      case ActionPreset.rightHandEating:
        armRA = -1.25 - pulse.abs() * 0.25; lowerArmRA = -0.5;
      case ActionPreset.headFlip:
        headTilt = pulse * 0.6;
      case ActionPreset.slip:
        bodyRot = -0.85; bob = 20;
      case ActionPreset.sleepTwo:
        bodyRot = -1.35; bob = 26;
      case ActionPreset.fearFullBody:
        bob = pulse * 7;
      default:
        break;
    }
    final mouth = c.activeMouth(talkOpen), brow = c.activeBrow(), eyeSlot = blink && c.eyesClosed.path != null ? c.eyesClosed : c.eyes;
    final sideOffset = c.viewPose == StudioViewPose.side ? 12.0 : ((c.viewPose == StudioViewPose.threeQuarterFront || c.viewPose == StudioViewPose.threeQuarterBack) ? 6.0 : 0.0);
    final isCartoon = c.modelType == IndianCharacterModelType.cartoonCharacter2D;
    final b = c.brightness * 255.0, ct = c.contrast, sa = c.saturation, r = 0.2126 * (1 - sa), g = 0.7152 * (1 - sa), bl = 0.0722 * (1 - sa);
    final colorMatrix = <double>[(r + sa) * ct, g * ct, bl * ct, 0, b, r * ct, (g + sa) * ct, bl * ct, 0, b, r * ct, g * ct, (bl + sa) * ct, 0, b, 0, 0, 0, 1, 0];
    Widget limbChain(PartSlot upper, PartSlot lower, double uAngle, double lAngle, Color col, String uLabel, String lLabel) => Transform.translate(
          offset: Offset(upper.dx, upper.dy),
          child: Transform.rotate(
            angle: uAngle,
            alignment: Alignment.topCenter,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              _slotLayerStatic(PartSlot(path: upper.path, scaleX: upper.scaleX, scaleY: upper.scaleY, rotation: upper.rotation, opacity: upper.opacity, blur: upper.blur, visible: upper.visible), 26, 36, col, uLabel, 0),
              Transform.translate(
                offset: Offset(lower.dx, lower.dy - 26),
                child: Transform.rotate(
                  angle: lAngle,
                  alignment: Alignment.topCenter,
                  child: _slotLayerStatic(PartSlot(path: lower.path, scaleX: lower.scaleX, scaleY: lower.scaleY, rotation: lower.rotation, opacity: lower.opacity, blur: lower.blur, visible: lower.visible), 24, 34, col.withOpacity(0.85), lLabel, 0),
                ),
              ),
            ]),
          ),
        );
    final charTree = Opacity(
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
                if (c.shadowEnabled) BoxShadow(color: Colors.black.withOpacity(c.shadowOpacity.clamp(0.0, 1.0)), blurRadius: 16, offset: Offset(c.shadowDx, c.shadowDy)),
                if (c.rimLightingEnabled) BoxShadow(color: Color(c.rimColorValue).withOpacity(c.rimOpacity.clamp(0.0, 1.0)), blurRadius: 14, spreadRadius: 2, offset: Offset(c.rimDx, c.rimDy)),
              ]),
              child: Stack(alignment: Alignment.center, children: [
                if (c.vehicle.visible) _slotLayerStatic(c.vehicle, 180, 90, Colors.teal, 'VEHICLE', 0),
                _slotLayerStatic(c.hairBack, 92, 92, Colors.brown.shade900, '', 0),
                limbChain(c.leftUpperLeg, c.leftLowerLeg, legLA, lowerLegLA, isCartoon ? Colors.orange.shade700 : Colors.blueGrey.shade700, 'L-ULEG', 'L-LLEG'),
                limbChain(c.rightUpperLeg, c.rightLowerLeg, legRA, lowerLegRA, isCartoon ? Colors.orange.shade800 : Colors.blueGrey.shade800, 'R-ULEG', 'R-LLEG'),
                limbChain(c.leftUpperHand, c.leftLowerHand, armLA, lowerArmLA, isCartoon ? Colors.deepOrange : Colors.indigo.shade700, 'L-UARM', 'L-LARM'),
                _slotLayerStatic(c.body, 84, 90, isCartoon ? Colors.amber.shade700 : Colors.deepPurple, 'BODY', 0),
                Transform.rotate(
                  angle: headTilt,
                  child: Stack(alignment: Alignment.center, children: [
                    _slotLayerStatic(c.head, 82, 76, Colors.amber.shade300, 'HEAD', 0),
                    if (!c.isBackFacing && c.gender != 'Female') Transform.translate(offset: Offset(sideOffset, 0), child: _slotLayerStatic(c.beard, 66, 44, Colors.brown.shade800, 'BEARD', 0)),
                    if (!c.isBackFacing) (eyeSlot.path != null ? Transform.translate(offset: Offset(sideOffset, 0), child: _slotLayerStatic(eyeSlot, 54, 24, Colors.transparent, '', 0)) : Transform.translate(offset: Offset(c.eyes.dx + sideOffset, c.eyes.dy), child: Text(blink ? '--' : '• •', style: const TextStyle(fontWeight: FontWeight.bold)))),
                    if (!c.isBackFacing && c.tearLevel > 0.05) Transform.translate(offset: Offset(c.eyes.dx + sideOffset + c.tearDx, c.eyes.dy + c.tearDy), child: Opacity(opacity: c.tearOpacity.clamp(0.1, 1.0), child: Transform.scale(scale: c.tearScale, child: Text('💧 💧', style: TextStyle(fontSize: 8 + c.tearLevel * 5))))),
                    if (!c.isBackFacing && c.sweatLevel > 0.05) Transform.translate(offset: Offset(c.head.dx + c.sweatDx, c.head.dy + c.sweatDy), child: Opacity(opacity: c.sweatOpacity.clamp(0.1, 1.0), child: Transform.scale(scale: c.sweatScale, child: Text('💦', style: TextStyle(fontSize: 10 + c.sweatLevel * 6))))),
                    if (!c.isBackFacing && brow.path != null) Transform.translate(offset: Offset(sideOffset, 0), child: _slotLayerStatic(brow, 58, 16, Colors.transparent, '', 0)),
                    if (!c.isBackFacing && mouth.path != null) Transform.translate(offset: Offset(sideOffset, 0), child: _slotLayerStatic(mouth, 40, 20, Colors.transparent, '', 0)),
                    _slotLayerStatic(c.hairFront, 84, 58, c.isBackFacing ? Colors.brown.shade900 : Colors.brown.shade700, 'HAIR', 0),
                  ]),
                ),
                if (c.propMouth.visible) _slotLayerStatic(c.propMouth, 56, 32, Colors.amber, 'NOTE', 0),
                if (c.propR.visible) _slotLayerStatic(c.propR, 80, 80, Colors.amber, 'PROP-R', 0),
                if (c.propL.visible) _slotLayerStatic(c.propL, 80, 80, Colors.cyan, 'PROP-L', 0),
                limbChain(c.rightUpperHand, c.rightLowerHand, armRA, lowerArmRA, isCartoon ? Colors.deepOrange : Colors.indigo.shade700, 'R-UARM', 'R-LARM'),
              ]),
            ),
          ),
        ),
      ),
    );
    return ColorFiltered(colorFilter: ColorFilter.matrix(colorMatrix), child: charTree);
  }

  static Widget _slotLayerStatic(PartSlot s, double w, double h, Color fallback, String label, double angle) {
    if (!s.visible) return const SizedBox.shrink();
    Widget child = s.path != null
        ? Image.file(File(s.path!), width: w * s.scaleX, height: h * s.scaleY, fit: BoxFit.contain)
        : (label.isEmpty
            ? const SizedBox.shrink()
            : Container(
                width: w * s.scaleX,
                height: h * s.scaleY,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: fallback.withOpacity(0.85), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.black, width: 1.5)),
                child: Text(label, style: const TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: Colors.white)),
              ));
    if (s.blur > 0) child = ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: s.blur, sigmaY: s.blur), child: child);
    return Opacity(opacity: s.opacity.clamp(0.05, 1.0), child: Transform.translate(offset: Offset(s.dx, s.dy), child: Transform.rotate(angle: angle + s.rotation, alignment: Alignment.topCenter, child: child)));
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
  TouchAdjustTool _tool = TouchAdjustTool.none;
  bool _showBones = true, _linkMode = false, _previewTalk = false, _previewBlink = false;
  String? _linkSource;

  @override
  void initState() {
    super.initState();
    _draft = StudioCharacter(widget.character.id, widget.character.name, modelType: widget.character.modelType)..applyJson(widget.character.toJson());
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
      'hairBack' => _draft.hairBack, 'hairFront' => _draft.hairFront, 'beard' => _draft.beard, 'eyes' => _draft.eyes, 'eyesClosed' => _draft.eyesClosed, 'body' => _draft.body,
      'rightUpperHand' => _draft.rightUpperHand, 'rightLowerHand' => _draft.rightLowerHand, 'leftUpperHand' => _draft.leftUpperHand, 'leftLowerHand' => _draft.leftLowerHand,
      'rightUpperLeg' => _draft.rightUpperLeg, 'rightLowerLeg' => _draft.rightLowerLeg, 'leftUpperLeg' => _draft.leftUpperLeg, 'leftLowerLeg' => _draft.leftLowerLeg,
      'vehicle' => _draft.vehicle, 'propR' => _draft.propR, 'propL' => _draft.propL, 'propMouth' => _draft.propMouth, _ => _draft.head,
    };
  }

    void _pushHist() { _history.add(_draft.toJson()); if (_history.length > 30) _history.removeAt(0); }
  void _autoMatch() { _pushHist(); final s = _slot(_partKey); setState(() { s.dx = 0; s.dy = switch (_partKey) { 'head' => -68, 'body' => 10, 'rightUpperHand' => 34, 'leftUpperHand' => -34, 'rightLowerHand' || 'leftLowerHand' || 'rightLowerLeg' || 'leftLowerLeg' => 34, 'rightUpperLeg' || 'leftUpperLeg' => 52, _ => 0 }; s.scaleX = 1; s.scaleY = 1; s.rotation = 0; }); }
  void _resetImage() { _pushHist(); setState(() { final s = _slot(_partKey); s.path = null; s.scaleX = 1; s.scaleY = 1; s.rotation = 0; _tool = TouchAdjustTool.none; }); }
  void _cancel() => setState(() { _draft.applyJson(_appliedSnapshot ?? _initialSnapshot); _tool = TouchAdjustTool.none; });
  void _reply() { if (_history.isEmpty) return; setState(() => _draft.applyJson(_history.removeLast())); }
  void _apply() { _appliedSnapshot = _draft.toJson(); setState(() => _tool = TouchAdjustTool.none); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Part changes applied'))); }

  @override
  Widget build(BuildContext context) {
    final s = _slot(_partKey);
    return Scaffold(
      appBar: AppBar(title: const Text('Character Builder (9:16)'), actions: [
        FilledButton.icon(onPressed: () { _draft.name = _nameCtrl.text.trim().isEmpty ? 'Cartoon Char' : _nameCtrl.text.trim(); Navigator.pop(context, _draft); }, icon: const Icon(Icons.check, size: 16), label: const Text('Save')),
      ]),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(10, 6, 10, 4), child: TextField(controller: _nameCtrl, decoration: const InputDecoration(isDense: true, labelText: 'Character Name', border: OutlineInputBorder()))),
        SizedBox(height: 36, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [for (final t in IndianCharacterModelType.values) Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(label: Text('${t.label} (${t.allowedPoses.length}V)', style: const TextStyle(fontSize: 11)), selected: _draft.modelType == t, onSelected: (_) => setState(() => _draft.setModelTypeSafe(t))))])),
        SizedBox(height: 34, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [for (final p in _draft.allowedPoses) Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(label: Text(p.label, style: const TextStyle(fontSize: 11)), selected: _draft.viewPose == p, onSelected: (_) => setState(() => _draft.viewPose = p)))])),
        Expanded(flex: 6, child: Center(child: AspectRatio(aspectRatio: 9 / 16, child: Container(margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), decoration: BoxDecoration(color: const Color(0xFF131A26), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.amberAccent.withOpacity(0.45))), child: Stack(alignment: Alignment.center, children: [
          GestureDetector(
            onPanStart: (_) => _pushHist(),
            onPanUpdate: (d) => setState(() {
              if (_tool == TouchAdjustTool.scale) { final dl = (d.delta.dx + d.delta.dy) * 0.01; s.scaleX = (s.scaleX + dl).clamp(0.25, 3.0); s.scaleY = (s.scaleY + dl).clamp(0.25, 3.0); }
              else if (_tool == TouchAdjustTool.stretch) { s.scaleX = (s.scaleX + d.delta.dx * 0.012).clamp(0.25, 3.0); s.scaleY = (s.scaleY - d.delta.dy * 0.012).clamp(0.25, 3.0); }
              else { s.dx = (s.dx + d.delta.dx).clamp(-180, 180); s.dy = (s.dy + d.delta.dy).clamp(-160, 160); }
            }),
            child: _StudioWorkspaceState._drawCharStatic(_draft, _previewBlink, _previewTalk),
          ),
          if (_showBones) GestureDetector(
            onTapDown: (d) {
              final key = d.localPosition.dy < 130 ? 'head' : (d.localPosition.dx < 110 ? 'leftUpperHand' : (d.localPosition.dx > 210 ? 'rightUpperHand' : 'body'));
              if (_linkMode) {
                if (_linkSource == null) setState(() { _linkSource = key; _partKey = key; });
                else { final a = _slot(_linkSource!), b = _slot(key); _pushHist(); setState(() { b.dx = a.dx; b.dy = a.dy; _linkSource = null; _linkMode = false; _partKey = key; }); }
              } else setState(() => _partKey = key);
            },
            child: CustomPaint(size: Size.infinite, painter: _RigBonesPainter(c: _draft, selectedKey: _partKey, linkSource: _linkSource)),
          ),
          Positioned(right: 6, top: 6, child: Column(children: [
            FilterChip(visualDensity: VisualDensity.compact, label: const Text('Talk', style: TextStyle(fontSize: 9)), selected: _previewTalk, onSelected: (v) => setState(() => _previewTalk = v)),
            FilterChip(visualDensity: VisualDensity.compact, label: const Text('Blink', style: TextStyle(fontSize: 9)), selected: _previewBlink, onSelected: (v) => setState(() => _previewBlink = v)),
          ])),
        ]))))),
        SizedBox(height: 36, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
          ActionChip(label: const Text('Auto Match'), onPressed: _autoMatch), const SizedBox(width: 4),
          ChoiceChip(label: const Text('Scale'), selected: _tool == TouchAdjustTool.scale, onSelected: (_) => setState(() => _tool = _tool == TouchAdjustTool.scale ? TouchAdjustTool.none : TouchAdjustTool.scale)), const SizedBox(width: 4),
          ChoiceChip(label: const Text('Stretch'), selected: _tool == TouchAdjustTool.stretch, onSelected: (_) => setState(() => _tool = _tool == TouchAdjustTool.stretch ? TouchAdjustTool.none : TouchAdjustTool.stretch)), const SizedBox(width: 4),
          ActionChip(label: const Text('Reset Image'), onPressed: _resetImage), const SizedBox(width: 4),
          ActionChip(label: const Text('Cancel'), onPressed: _cancel), const SizedBox(width: 4),
          ActionChip(label: const Text('Reply'), onPressed: _reply), const SizedBox(width: 4),
          FilledButton.tonal(onPressed: _apply, child: const Text('Apply')), const SizedBox(width: 4),
          FilterChip(label: const Text('Bones'), selected: _showBones, onSelected: (v) => setState(() => _showBones = v)), const SizedBox(width: 4),
          FilterChip(label: Text(_linkMode ? 'Link Target...' : 'Link Bone'), selected: _linkMode, onSelected: (v) => setState(() { _linkMode = v; _linkSource = null; })),
        ])),
        Expanded(flex: 4, child: ListView(padding: const EdgeInsets.all(10), children: [
          Wrap(spacing: 5, runSpacing: 4, children: [
            for (int i = 0; i < 8; i++) ChoiceChip(label: Text(StudioCharacter.mouthLabels[i]), selected: _partKey == 'mouth_$i', onSelected: (_) => setState(() => _partKey = 'mouth_$i')),
            for (int i = 0; i < 8; i++) ChoiceChip(label: Text(StudioCharacter.browLabels[i]), selected: _partKey == 'brow_$i', onSelected: (_) => setState(() => _partKey = 'brow_$i')),
          ]),
          const SizedBox(height: 4),
          Wrap(spacing: 5, runSpacing: 4, children: [for (final k in _StudioWorkspaceState._allPartKeys) ChoiceChip(label: Text(k), selected: _partKey == k, onSelected: (_) => setState(() => _partKey = k))]),
          const SizedBox(height: 6),
          Row(children: [
            FilledButton.icon(onPressed: () async { final p = await widget.onPickImage(); if (p == null) return; _pushHist(); setState(() { s.path = p; s.visible = true; }); }, icon: const Icon(Icons.upload), label: Text('PNG: $_partKey')),
            const SizedBox(width: 8),
            FilterChip(label: const Text('Visible'), selected: s.visible, onSelected: (v) { _pushHist(); setState(() => s.visible = v); }),
          ]),
          _rowSlider('X', s.dx, -160, 160, (v) => s.dx = v),
          _rowSlider('Y', s.dy, -160, 160, (v) => s.dy = v),
          _rowSlider('Scale X', s.scaleX, 0.25, 3.0, (v) => s.scaleX = v),
          _rowSlider('Scale Y', s.scaleY, 0.25, 3.0, (v) => s.scaleY = v),
          _rowSlider('Rotate', s.rotation, -3.14, 3.14, (v) => s.rotation = v),
        ])),
      ]),
    );
  }

  Widget _rowSlider(String l, double v, double min, double max, void Function(double) fn) => Row(children: [
        SizedBox(width: 76, child: Text('$l: ${v.toStringAsFixed(1)}', style: const TextStyle(fontSize: 11))),
        Expanded(child: Slider(value: v.clamp(min, max), min: min, max: max, onChangeStart: (_) => _pushHist(), onChanged: (nv) => setState(() => fn(nv)))),
      ]);
}

class _ToonStudioLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(7)), Paint()..color = Colors.deepPurple.shade500);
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
      'leftUpperHand': center + Offset(c.leftUpperHand.dx * 1.3, c.leftUpperHand.dy * 0.7),
      'rightUpperHand': center + Offset(c.rightUpperHand.dx * 1.3, c.rightUpperHand.dy * 0.7),
      'leftUpperLeg': center + Offset(c.leftUpperLeg.dx * 1.2, c.leftUpperLeg.dy * 0.75),
      'rightUpperLeg': center + Offset(c.rightUpperLeg.dx * 1.2, c.rightUpperLeg.dy * 0.75),
    };
    final bp = Paint()..color = Colors.cyanAccent.withOpacity(0.85)..strokeWidth = 2.2..style = PaintingStyle.stroke;
    void link(String a, String b) { if (joints[a] != null && joints[b] != null) canvas.drawLine(joints[a]!, joints[b]!, bp); }
    link('body', 'head'); link('body', 'leftUpperHand'); link('body', 'rightUpperHand'); link('body', 'leftUpperLeg'); link('body', 'rightUpperLeg');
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
