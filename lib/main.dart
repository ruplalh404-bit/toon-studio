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

enum StudioViewPose {
  front('Front'),
  threeQuarterFront('3/4 Front'),
  side('Side'),
  threeQuarterBack('3/4 Back'),
  back('Back');

  final String label;
  const StudioViewPose(this.label);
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

  StudioCharacter(this.id, this.name);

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

  final List<StudioCharacter> _chars = [StudioCharacter('c1', 'Hero 1')];
  int _selectedChar = 0;
  String _selectedPartKey = 'head';

  final List<SceneItem> _scenes = [SceneItem('Scene 1')];
  int _selectedScene = 0;

  final List<TimelineClip> _bgClips = [
    TimelineClip(id: 'bg1', title: 'Scene 1 BG', startSec: 0, durationSec: 20),
  ];
  final List<TimelineClip> _charClips = [
    TimelineClip(id: 'ch1', title: 'Hero 1', startSec: 0, durationSec: 20, charId: 'c1'),
  ];
  final List<TimelineClip> _audioClips = [
    TimelineClip(id: 'au1', title: 'None', startSec: 0, durationSec: 20),
  ];

  String _activeTrack = 'char';
  String? _selectedClipId;
  String? _playingAudioPath;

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
  double get _curSec => _frame / _fps;

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _pushUndo() {
    _undoStack.add(jsonEncode({
      'frame': _frame,
      'selectedChar': _selectedChar,
      'selectedScene': _selectedScene,
      'activeTrack': _activeTrack,
      'selectedClipId': _selectedClipId,
      'chars': _chars.map((e) => e.toJson()).toList(),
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
      _scene.bgPath = snap['bgPath'] as String? ?? _scene.bgPath;
      _scene.greenBg = (snap['greenBg'] as bool?) ?? _scene.greenBg;
      _scene.bgScale = (snap['bgScale'] as num?)?.toDouble() ?? _scene.bgScale;
      _scene.bgDx = (snap['bgDx'] as num?)?.toDouble() ?? _scene.bgDx;
      _scene.bgDy = (snap['bgDy'] as num?)?.toDouble() ?? _scene.bgDy;
      _scene.bgBlur = (snap['bgBlur'] as num?)?.toDouble() ?? _scene.bgBlur;
      _audioPath = snap['audioPath'] as String? ?? _audioPath;
      _audioName = (snap['audioName'] as String?) ?? _audioName;

      List<TimelineClip> restoreClips(String key, List<TimelineClip> fallback) {
        final raw = snap[key] as List?;
        if (raw == null) return fallback;
        return raw.map((e) => TimelineClip.fromJson(e as Map<String, dynamic>)).toList();
      }

      _bgClips
        ..clear()
        ..addAll(restoreClips('bgClips', _bgClips));
      _charClips
        ..clear()
        ..addAll(restoreClips('charClips', _charClips));
      _audioClips
        ..clear()
        ..addAll(restoreClips('audioClips', _audioClips));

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
    final firstDur = _curSec - target.startSec;
    final secondDur = target.endSec - _curSec;
    setState(() {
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
        clips.add(TimelineClip(
          id: '${_activeTrack}_empty_${DateTime.now().microsecondsSinceEpoch}',
          title: 'Empty',
          startSec: 0,
          durationSec: 10,
          greenBg: true,
        ));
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
      _toast('BG clip replaced');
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
      _toast('Audio clip replaced');
    } else {
      _pushUndo();
      setState(() {
        clip.charId = _c.id;
        clip.title = '${_c.name} [${_c.viewPose.label}]';
        clip.poseOverride = _c.viewPose;
        clip.actionOverride = _c.action;
      });
      _toast('Character clip replaced with ${_c.name}');
    }
  }

  Future<void> _addNextClip() async {
    final clips = _clipsForTrack(_activeTrack);
    double nextStart = 0;
    for (final cl in clips) {
      if (cl.endSec > nextStart) nextStart = cl.endSec;
    }
    if (_activeTrack == 'bg') {
      final path = await _pickFile('image/*');
      if (path == null) return;
      _pushUndo();
      setState(() {
        final nc = TimelineClip(
          id: 'bg_${DateTime.now().microsecondsSinceEpoch}',
          title: path.split('/').last,
          startSec: nextStart,
          durationSec: 10,
          path: path,
        );
        clips.add(nc);
        _selectedClipId = nc.id;
      });
    } else if (_activeTrack == 'audio') {
      final path = await _pickFile('audio/*');
      if (path == null) return;
      _pushUndo();
      setState(() {
        final nc = TimelineClip(
          id: 'au_${DateTime.now().microsecondsSinceEpoch}',
          title: path.split('/').last,
          startSec: nextStart,
          durationSec: 12,
          path: path,
        );
        clips.add(nc);
        _selectedClipId = nc.id;
      });
    } else {
      _pushUndo();
      setState(() {
        final nc = TimelineClip(
          id: 'ch_${DateTime.now().microsecondsSinceEpoch}',
          title: '${_c.name} [${_c.viewPose.label}]',
          startSec: nextStart,
          durationSec: 10,
          charId: _c.id,
          poseOverride: _c.viewPose,
          actionOverride: _c.action,
        );
        clips.add(nc);
        _selectedClipId = nc.id;
      });
    }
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
      'eyesClosed' => c.eyesClosed,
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
      if (key == 'head') _c.poseHeadPaths[_c.viewPose.name] = path;
      if (key == 'body') _c.poseBodyPaths[_c.viewPose.name] = path;
      if (key == 'hairBack') _c.poseHairBackPaths[_c.viewPose.name] = path;
    });
    _toast('$key (${_c.viewPose.label}) PNG attached');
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
        'namedRigs': _namedRigs,
        'bgClips': _bgClips.map((e) => e.toJson()).toList(),
        'charClips': _charClips.map((e) => e.toJson()).toList(),
        'audioClips': _audioClips.map((e) => e.toJson()).toList(),
      }));
      setState(() => _lastSaved = f.path);
      _toast('Rig & Timeline saved');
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
              await _saveRigJson();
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

  double _actionStep(ActionPreset a) {
    return switch (a) {
      ActionPreset.run => 2.8,
      ActionPreset.walk || ActionPreset.pushCart || ActionPreset.animalwalk => 1.35,
      ActionPreset.cycle => 2.2,
      ActionPreset.bikeRide => 2.9,
      ActionPreset.carDrive => 3.6,
      ActionPreset.oxCart => 1.1,
      ActionPreset.birdFlap => 1.8,
      _ => 0.0,
    };
  }

  void _stepPathAnimation(StudioCharacter c, int frame) {
    final mode = c.effectivePathMode;
    if (mode == PathMoveMode.none) return;
    final step = _actionStep(c.action) * c.speed;
    if (step <= 0 || !c.pathLoop) return;
    final dir = c.flipLR ? -1.0 : 1.0;

    switch (mode) {
      case PathMoveMode.none:
        break;
      case PathMoveMode.horizontal:
        c.x += step * dir;
        if (c.x > 165) c.x = -165;
        if (c.x < -165) c.x = 165;
        break;
      case PathMoveMode.vertical:
        c.y -= step * dir;
        if (c.y < -115) c.y = 115;
        if (c.y > 115) c.y = -115;
        break;
      case PathMoveMode.up:
        c.y -= step;
        if (c.y < -115) c.y = 115;
        break;
      case PathMoveMode.down:
        c.y += step;
        if (c.y > 115) c.y = -115;
        break;
      case PathMoveMode.diagonal:
        c.x += step * 0.85 * dir;
        c.y -= step * 0.45 * dir;
        if (c.x > 165 || c.y < -115) {
          c.x = -150;
          c.y = 95;
        }
        break;
      case PathMoveMode.circle:
        final angle = frame * 0.045 * c.speed * dir;
        c.x = math.cos(angle) * c.pathRadius;
        c.y = math.sin(angle) * (c.pathRadius * 0.55);
        break;
      case PathMoveMode.waypoints:
        if (c.pathPoints.length >= 2) {
          final totalSegs = c.pathPoints.length;
          final prog = ((frame * 0.015 * c.speed) % totalSegs);
          final i0 = prog.floor() % totalSegs;
          final i1 = (i0 + 1) % totalSegs;
          final frac = prog - prog.floor();
          final p0 = c.pathPoints[i0];
          final p1 = c.pathPoints[i1];
          c.x = p0.dx + (p1.dx - p0.dx) * frac;
          c.y = p0.dy + (p1.dy - p0.dy) * frac;
        }
        break;
    }
  }

  Future<void> _syncAudioForSec(double sec) async {
    final clip = _findClipAtSec(_audioClips, sec);
    final path = clip?.path ?? _audioPath;
    if (path == null || path == _playingAudioPath) return;
    _playingAudioPath = path;
    try {
      await _channel.invokeMethod('playAudio', {'path': path, 'volume': _volume});
    } catch (_) {}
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
    _timer = Timer.periodic(Duration(milliseconds: (1000 / _fps).round().clamp(16, 100)), (_) async {
      setState(() {
        _frame++;
        final hasActiveCharClip = _findClipAtSec(_charClips, _curSec) != null;
        if (!hasActiveCharClip) return;
        for (final c in _chars) {
          _stepPathAnimation(c, _frame);
        }
      });
      await _syncAudioForSec(_curSec);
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
        setState(() {
          _frame++;
          for (final c in _chars) {
            _stepPathAnimation(c, _frame);
          }
        });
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
    final interval = c.blinkIntervalFrames.clamp(20, 300);
    final blink = c.forceBlink || (c.autoBlink && (_frame % interval < 6));
    final totalSec = (_exportMinutes * 60).toDouble();
    final curSec = _curSec.clamp(0.0, totalSec);

    final activeBg = _findClipAtSec(_bgClips, curSec);
    final activeCharClip = _findClipAtSec(_charClips, curSec);
    final bgPath = activeBg?.path ?? _scene.bgPath;
    final greenBg = activeBg?.greenBg ?? _scene.greenBg;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: Colors.deepPurple.shade400,
                borderRadius: BorderRadius.circular(7),
              ),
              alignment: Alignment.center,
              child: const Icon(Icons.movie_filter, size: 16, color: Colors.white),
            ),
            const SizedBox(width: 8),
            const Flexible(child: Text('My Toon Studio', overflow: TextOverflow.ellipsis)),
          ],
        ),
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
                      label: Text(_chars[i].name, style: const TextStyle(fontSize: 10)),
                      selected: _selectedChar == i,
                      onSelected: (_) => setState(() => _selectedChar = i),
                    ),
                  ),
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  label: const Text('+ Char', style: TextStyle(fontSize: 10)),
                  onPressed: () {
                    _pushUndo();
                    setState(() {
                      _chars.add(StudioCharacter('c${_chars.length + 1}', 'Hero ${_chars.length + 1}')..x = 55);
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
                    color: greenBg ? const Color(0xFF00B140) : const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (activeBg != null)
                        ImageFiltered(
                          imageFilter: ui.ImageFilter.blur(sigmaX: _scene.bgBlur, sigmaY: _scene.bgBlur),
                          child: Transform.translate(
                            offset: Offset(_scene.bgDx, _scene.bgDy),
                            child: Transform.scale(
                              scale: _scene.bgScale,
                              child: !greenBg && bgPath != null
                                  ? Image.file(File(bgPath), fit: BoxFit.cover, width: double.infinity, height: double.infinity)
                                  : const SizedBox.expand(),
                            ),
                          ),
                        ),
                      if (activeCharClip != null)
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            for (int i = 0; i < _chars.length; i++)
                              _draggableCharLayer(i, _chars[i], t, blink, talkOpen),
                          ],
                        ),
                      if (_showPathOverlay && c.effectivePathMode == PathMoveMode.waypoints && c.pathPoints.length >= 2)
                        IgnorePointer(
                          child: CustomPaint(
                            size: Size.infinite,
                            painter: _PathOverlayPainter(c.pathPoints),
                          ),
                        ),
                      Positioned(
                        left: 8,
                        top: 6,
                        child: Text(
                          '${c.name} | ${c.viewPose.label} | ${c.action.name} | ${_fmtSec(curSec.floor())}/${_fmtSec(totalSec.floor())}',
                          style: const TextStyle(fontSize: 10, shadows: [Shadow(blurRadius: 4, color: Colors.black)]),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          _buildClipToolbar(),
          _buildDraggableTimeline(totalSec, curSec),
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

  Widget _draggableCharLayer(int idx, StudioCharacter ch, double t, bool blink, bool talkOpen) {
    final isSelected = _selectedChar == idx;
    return GestureDetector(
      onTap: () => setState(() => _selectedChar = idx),
      onPanStart: (_) {
        _pushUndo();
        setState(() => _selectedChar = idx);
      },
      onPanUpdate: (d) {
        setState(() {
          ch.x = (ch.x + d.delta.dx).clamp(-220, 220);
          ch.y = (ch.y + d.delta.dy).clamp(-140, 140);
          if (ch.effectivePathMode == PathMoveMode.waypoints && ch.pathPoints.isNotEmpty) {
            ch.pathPoints[ch.pathPoints.length - 1] = Offset(ch.x, ch.y);
          }
        });
      },
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (isSelected && ch.pathGhostEnabled)
            Opacity(
              opacity: 0.35,
              child: Transform.translate(
                offset: const Offset(36, -14),
                child: _drawChar(ch, idx, t, blink, talkOpen),
              ),
            ),
          ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: ch.charBlur, sigmaY: ch.charBlur),
            child: _drawChar(ch, idx, t, blink, talkOpen),
          ),
        ],
      ),
    );
  }

  Widget _buildClipToolbar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Row(
        children: [
          for (final tr in [('bg', 'BG'), ('char', 'Char'), ('audio', 'Audio')])
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: ChoiceChip(
                visualDensity: VisualDensity.compact,
                label: Text(tr.$2, style: const TextStyle(fontSize: 10)),
                selected: _activeTrack == tr.$1,
                onSelected: (_) => setState(() => _activeTrack = tr.$1),
              ),
            ),
          const Spacer(),
          IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.add_box_outlined, size: 18), tooltip: 'Add Next Clip', onPressed: _addNextClip),
          IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.content_cut, size: 18), tooltip: 'Split Clip', onPressed: _splitSelectedTrack),
          IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.swap_horiz, size: 18), tooltip: 'Replace Clip', onPressed: _replaceSelectedClip),
          IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.delete_outline, size: 18), tooltip: 'Delete Clip', onPressed: _deleteSelectedClip),
        ],
      ),
    );
  }

  Widget _buildDraggableTimeline(double totalSec, double curSec) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white12),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final trackW = math.max(120.0, box.maxWidth - 52);
          final maxSec = math.max(20.0, totalSec);
          final playheadX = ((curSec / maxSec).clamp(0.0, 1.0)) * trackW;

          return GestureDetector(
            onHorizontalDragUpdate: (d) {
              final nextX = (playheadX + d.delta.dx).clamp(0.0, trackW);
              final sec = (nextX / trackW) * maxSec;
              setState(() => _frame = (sec * _fps).round());
            },
            child: Stack(
              children: [
                Column(
                  children: [
                    _multiClipTrackRow('BG', 'bg', Colors.teal, _bgClips, maxSec, trackW),
                    const SizedBox(height: 3),
                    _multiClipTrackRow('Char', 'char', Colors.orange, _charClips, maxSec, trackW),
                    const SizedBox(height: 3),
                    _multiClipTrackRow('Audio', 'audio', Colors.blueAccent, _audioClips, maxSec, trackW),
                  ],
                ),
                Positioned(
                  left: 52 + playheadX,
                  top: 0,
                  bottom: 0,
                  child: Container(width: 2, color: Colors.redAccent),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _multiClipTrackRow(
    String label,
    String trackKey,
    Color color,
    List<TimelineClip> clips,
    double maxSec,
    double trackW,
  ) {
    return Row(
      children: [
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
            child: Stack(
              children: [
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
                      onHorizontalDragUpdate: (d) {
                        final deltaSec = (d.delta.dx / trackW) * maxSec;
                        setState(() {
                          cl.startSec = (cl.startSec + deltaSec).clamp(0.0, maxSec - 1);
                        });
                      },
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        decoration: BoxDecoration(
                          color: color.withOpacity(_selectedClipId == cl.id ? 0.55 : 0.30),
                          border: Border.all(color: _selectedClipId == cl.id ? Colors.amberAccent : color),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        alignment: Alignment.centerLeft,
                        child: Row(
                          children: [
                            Expanded(child: Text(cl.title, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9))),
                            GestureDetector(
                              onHorizontalDragStart: (_) => _pushUndo(),
                              onHorizontalDragUpdate: (d) {
                                final deltaSec = (d.delta.dx / trackW) * maxSec;
                                setState(() {
                                  cl.durationSec = (cl.durationSec + deltaSec).clamp(0.8, maxSec);
                                });
                              },
                              child: const Icon(Icons.drag_handle, size: 12, color: Colors.white70),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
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
                for (final k in ['hairBack', 'head', 'hairFront', 'beard', 'eyes', 'eyesClosed', 'body', 'armL', 'armR', 'legL', 'legR', 'vehicle', 'propR', 'propL', 'propMouth'])
                  ChoiceChip(label: Text(k), selected: _selectedPartKey == k, onSelected: (_) => setState(() => _selectedPartKey = k)),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                FilledButton.icon(onPressed: () => _attachPart(_selectedPartKey), icon: const Icon(Icons.add_photo_alternate), label: Text('PNG: $_selectedPartKey')),
                FilterChip(label: const Text('Visible'), selected: slot.visible, onSelected: (v) { _pushUndo(); setState(() => slot.visible = v); }),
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
            const Text('5 View Poses:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            Wrap(
              spacing: 5,
              runSpacing: 4,
              children: [
                for (final pose in StudioViewPose.values)
                  ChoiceChip(
                    label: Text(pose.label),
                    selected: c.viewPose == pose,
                    onSelected: (_) {
                      _pushUndo();
                      setState(() {
                        c.viewPose = pose;
                        if (pose == StudioViewPose.side) c.flipLR = false;
                        final hPath = c.poseHeadPaths[pose.name];
                        if (hPath != null) c.head.path = hPath;
                        final bPath = c.poseBodyPaths[pose.name];
                        if (bPath != null) c.body.path = bPath;
                        final hbPath = c.poseHairBackPaths[pose.name];
                        if (hbPath != null) c.hairBack.path = hbPath;
                      });
                    },
                  ),
              ],
            ),
            SwitchListTile(dense: true, title: const Text('Path Ghost Preview'), value: c.pathGhostEnabled, onChanged: (v) { _pushUndo(); setState(() => c.pathGhostEnabled = v); }),
            SwitchListTile(dense: true, title: const Text('Auto Path by View Pose'), value: c.autoPoseDirection, onChanged: (v) { _pushUndo(); setState(() => c.autoPoseDirection = v); }),
            Wrap(
              spacing: 6,
              children: [
                for (final g in ['Male', 'Female', 'Animal', 'Bird'])
                  ChoiceChip(label: Text(g), selected: c.gender == g, onSelected: (_) { _pushUndo(); setState(() { c.gender = g; if (g == 'Female') c.beard.visible = false; }); }),
              ],
            ),
            Wrap(
              spacing: 6,
              children: [
                ActionChip(label: Text('Open Eyes PNG${c.eyes.path != null ? " ✓" : ""}'), onPressed: () => _attachPart('eyes')),
                ActionChip(label: Text('Blink/Closed PNG${c.eyesClosed.path != null ? " ✓" : ""}'), onPressed: () => _attachPart('eyesClosed')),
              ],
            ),
            SwitchListTile(dense: true, title: const Text('Auto Eye Blink'), value: c.autoBlink, onChanged: (v) { _pushUndo(); setState(() => c.autoBlink = v); }),
            SwitchListTile(dense: true, title: const Text('Test Blink (Closed Eye)'), value: c.forceBlink, onChanged: (v) { _pushUndo(); setState(() => c.forceBlink = v); }),
            _slider('Blink Gap', c.blinkIntervalFrames.toDouble(), 25, 240, (v) => c.blinkIntervalFrames = v.round()),
            SwitchListTile(dense: true, title: const Text('Beard (দাঁড়ি)'), value: c.beard.visible, onChanged: (v) { _pushUndo(); setState(() => c.beard.visible = v); }),
            SwitchListTile(dense: true, title: const Text('Lip-Sync / Talk'), value: c.lipSync, onChanged: (v) { _pushUndo(); setState(() => c.lipSync = v); }),
            SwitchListTile(dense: true, title: const Text('Flip L/R'), value: c.flipLR, onChanged: (v) { _pushUndo(); setState(() => c.flipLR = v); }),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final e in Emotion.values)
                  ChoiceChip(label: Text(e.name), selected: c.emotion == e, onSelected: (_) { _pushUndo(); setState(() => c.emotion = e); }),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(spacing: 4, children: [for (int i = 0; i < 8; i++) ActionChip(label: Text('M${i + 1}${c.mouths[i].path != null ? " ✓" : ""}'), onPressed: () => _attachPart('mouth_$i'))]),
            const SizedBox(height: 4),
            Wrap(spacing: 4, children: [for (int i = 0; i < 8; i++) ActionChip(label: Text('B${i + 1}${c.brows[i].path != null ? " ✓" : ""}'), onPressed: () => _attachPart('brow_$i'))]),
          ],
        );

      case StudioTab.library:
        final filteredActions = _actionCat == ActionCategory.all
            ? ActionPreset.values
            : ActionPreset.values.where((a) => a.category == _actionCat).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Path Animation:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            Wrap(
              spacing: 5,
              runSpacing: 4,
              children: [
                for (final mode in PathMoveMode.values)
                  ChoiceChip(
                    label: Text(mode.label),
                    selected: c.pathMode == mode,
                    onSelected: (_) { _pushUndo(); setState(() { c.autoPoseDirection = false; c.pathMode = mode; }); },
                  ),
              ],
            ),
            _slider('Circle R', c.pathRadius, 15, 130, (v) => c.pathRadius = v),
            Wrap(
              spacing: 6,
              children: [
                ActionChip(label: const Text('+ Waypoint'), onPressed: () { _pushUndo(); setState(() => c.pathPoints.add(Offset(c.x, c.y))); }),
                ActionChip(
                  label: const Text('Reset Path'),
                  onPressed: () {
                    _pushUndo();
                    setState(() {
                      c.x = 0;
                      c.y = 0;
                      c.pathPoints..clear()..addAll([const Offset(-110, 20), const Offset(0, -25), const Offset(110, 20)]);
                    });
                  },
                ),
                FilterChip(label: const Text('Loop Path'), selected: c.pathLoop, onSelected: (v) { _pushUndo(); setState(() => c.pathLoop = v); }),
              ],
            ),
            const SizedBox(height: 6),
            const Text('Animation Category:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            Wrap(
              spacing: 5,
              children: [
                for (final cat in ActionCategory.values)
                  ChoiceChip(label: Text(cat.name), selected: _actionCat == cat, onSelected: (_) => setState(() => _actionCat = cat)),
              ],
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 5,
              runSpacing: 4,
              children: [
                for (final act in filteredActions)
                  ChoiceChip(
                    label: Text(act.name),
                    selected: c.action == act,
                    onSelected: (_) {
                      _pushUndo();
                      setState(() {
                        c.action = act;
                        if (act == ActionPreset.carDrive || act == ActionPreset.bikeRide || act == ActionPreset.cycle || act == ActionPreset.oxCart || act == ActionPreset.pushCart) {
                          c.vehicle.visible = true;
                        }
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                ActionChip(label: const Text('R-Prop'), onPressed: () => _attachPart('propR')),
                ActionChip(label: const Text('L-Prop'), onPressed: () => _attachPart('propL')),
                ActionChip(label: const Text('Mouth Note/Bird'), onPressed: () => _attachPart('propMouth')),
                ActionChip(label: const Text('Car/Bike/Cart'), onPressed: () => _attachPart('vehicle')),
              ],
            ),
            if (_namedRigs.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: _namedRigs.keys.map((k) => ActionChip(label: Text('Load: $k'), onPressed: () { _pushUndo(); setState(() => c.applyJson(Map<String, dynamic>.from(_namedRigs[k] as Map))); })).toList(),
              ),
            ],
          ],
        );

      case StudioTab.scenes:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(dense: true, title: const Text('Green BG (Chroma Key)'), value: _scene.greenBg, onChanged: (v) { _pushUndo(); setState(() { _scene.greenBg = v; final clip = _activeClip('bg'); if (clip != null) clip.greenBg = v; }); }),
            FilledButton.icon(
              onPressed: () async {
                final p = await _pickFile('image/*');
                if (p != null) {
                  _pushUndo();
                  setState(() {
                    _scene.bgPath = p;
                    _scene.greenBg = false;
                    final clip = _activeClip('bg');
                    if (clip != null) { clip.path = p; clip.greenBg = false; clip.title = p.split('/').last; }
                  });
                }
              },
              icon: const Icon(Icons.image),
              label: const Text('Attach / Replace BG PNG'),
            ),
            _slider('BG Scale', _scene.bgScale, 0.5, 2.5, (v) => _scene.bgScale = v),
            _slider('BG Blur', _scene.bgBlur, 0, 14, (v) => _scene.bgBlur = v),
            _slider('BG X', _scene.bgDx, -180, 180, (v) => _scene.bgDx = v),
            _slider('BG Y', _scene.bgDy, -120, 120, (v) => _scene.bgDy = v),
          ],
        );

      case StudioTab.properties:
        return Column(
          children: [
            _slider('Pos X', c.x, -220, 220, (v) => c.x = v),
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
                  _pushUndo();
                  setState(() {
                    _audioPath = path;
                    _audioName = path.split('/').last;
                    final clip = _activeClip('audio');
                    if (clip != null) { clip.path = path; clip.title = _audioName; }
                  });
                }
              },
              icon: const Icon(Icons.audiotrack),
              label: const Text('Pick / Replace Audio'),
            ),
            _slider('Volume', _volume, 0, 1, (v) async { _volume = v; try { await _channel.invokeMethod('setVolume', {'volume': v}); } catch (_) {} }),
          ],
        );

      case StudioTab.timeline:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Frame: $_frame / ${_exportMinutes * 60 * _fps}'),
            _slider('Scrub frame', _frame.toDouble(), 0, 1800, (v) => _frame = v.round()),
            Wrap(
              spacing: 6,
              children: [
                FilledButton.icon(onPressed: _addNextClip, icon: const Icon(Icons.add), label: const Text('Add Clip')),
                OutlinedButton.icon(onPressed: _splitSelectedTrack, icon: const Icon(Icons.content_cut), label: const Text('Split')),
                OutlinedButton.icon(onPressed: _replaceSelectedClip, icon: const Icon(Icons.swap_horiz), label: const Text('Replace')),
                OutlinedButton.icon(onPressed: _deleteSelectedClip, icon: const Icon(Icons.delete_outline), label: const Text('Delete')),
              ],
            ),
          ],
        );

      case StudioTab.exportTab:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(spacing: 6, children: [for (final m in [1, 5, 10, 20]) ChoiceChip(label: Text('${m}m'), selected: _exportMinutes == m, onSelected: (_) => setState(() => _exportMinutes = m))]),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                FilledButton.icon(onPressed: _rendering ? null : _exportMp4, icon: const Icon(Icons.movie), label: Text(_rendering ? 'Exporting...' : 'MP4')),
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
    final isBack = c.isBackFacing;
    final isSide = c.viewPose == StudioViewPose.side;
    final pulse = math.sin(t * 2.4);

    double bob = 0;
    double armLAngle = 0;
    double armRAngle = 0;
    double armLShiftX = 0;
    double armLShiftY = 0;
    double armRShiftX = 0;
    double armRShiftY = 0;
    double headTilt = 0;
    double bodyRot = 0;

    switch (c.action) {
      case ActionPreset.walk || ActionPreset.run || ActionPreset.pushCart:
        bob = pulse * 5;
        armLAngle = -pulse * 0.48;
        armRAngle = pulse * 0.48;
        break;
      case ActionPreset.birdFlap:
        bob = math.sin(t * 3.5) * 10;
        armLAngle = -0.5 - pulse * 0.6;
        armRAngle = 0.5 + pulse * 0.6;
        break;
      case ActionPreset.eat || ActionPreset.drinkTea:
        headTilt = (pulse * 0.08).abs();
        armRShiftX = -16;
        armRShiftY = -42 - (pulse.abs() * 14);
        armRAngle = -1.15 - (pulse.abs() * 0.35);
        break;
      case ActionPreset.phoneCall:
        armRShiftX = -12;
        armRShiftY = -48;
        armRAngle = -1.35;
        headTilt = 0.06;
        break;
      case ActionPreset.digHoe || ActionPreset.cutGrass:
        armLAngle = -0.6 + pulse * 0.55;
        armRAngle = -0.45 + pulse * 0.55;
        bodyRot = pulse * 0.08;
        break;
      case ActionPreset.sleep:
        bodyRot = -1.25;
        bob = 28;
        break;
      default:
        bob = pulse * 1.5;
        break;
    }

    final mouth = c.activeMouth(talkOpen);
    final brow = c.activeBrow();
    final eyeSlot = blink && c.eyesClosed.path != null ? c.eyesClosed : c.eyes;
    final sideOffset = isSide ? 12.0 : ((c.viewPose == StudioViewPose.threeQuarterFront || c.viewPose == StudioViewPose.threeQuarterBack) ? 6.0 : 0.0);

    final faceWidgets = <Widget>[];
    if (!isBack) {
      faceWidgets.add(
        eyeSlot.path != null
            ? Transform.translate(offset: Offset(sideOffset, 0), child: _slotLayer(eyeSlot, 54, 24, Colors.transparent, '', 0))
            : Transform.translate(offset: Offset(c.eyes.dx + sideOffset, c.eyes.dy), child: Text(blink ? '--' : '•  •', style: const TextStyle(fontWeight: FontWeight.bold))),
      );
      if (brow.path != null) faceWidgets.add(Transform.translate(offset: Offset(sideOffset, 0), child: _slotLayer(brow, 58, 16, Colors.transparent, '', 0)));
      if (mouth.path != null) faceWidgets.add(Transform.translate(offset: Offset(sideOffset, 0), child: _slotLayer(mouth, 40, 20, Colors.transparent, '', 0)));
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
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (c.vehicle.visible) _slotLayer(c.vehicle, 180, 90, Colors.teal, 'VEHICLE', 0),
                _slotLayer(c.hairBack, 92, 92, Colors.brown.shade900, '', 0),
                _slotLayer(c.legL, 28, 66, Colors.blueGrey.shade700, 'L-LEG', -armLAngle * 0.6),
                _slotLayer(c.legR, 28, 66, Colors.blueGrey.shade800, 'R-LEG', -armRAngle * 0.6),
                Transform.translate(
                  offset: Offset(c.armL.dx + armLShiftX, c.armL.dy + armLShiftY),
                  child: Transform.rotate(angle: armLAngle, alignment: Alignment.topCenter, child: _slotLayer(c.armL, 30, 68, Colors.indigo.shade700, 'L-ARM', 0)),
                ),
                _slotLayer(c.body, 84, 90, Colors.deepPurple, 'BODY', 0),
                Transform.rotate(
                  angle: headTilt,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      _slotLayer(c.head, 82, 76, Colors.amber.shade300, 'HEAD', 0),
                      if (!isBack && c.gender != 'Female') Transform.translate(offset: Offset(sideOffset, 0), child: _slotLayer(c.beard, 66, 44, Colors.brown.shade800, 'BEARD', 0)),
                      ...faceWidgets,
                      _slotLayer(c.hairFront, 84, 58, isBack ? Colors.brown.shade900 : Colors.brown.shade700, 'HAIR', 0),
                    ],
                  ),
                ),
                if (c.propMouth.visible) _slotLayer(c.propMouth, 56, 32, Colors.amber, 'NOTE', 0),
                if (c.propR.visible) _slotLayer(c.propR, 80, 80, Colors.amber, 'PROP-R', 0),
                if (c.propL.visible) _slotLayer(c.propL, 80, 80, Colors.cyan, 'PROP-L', 0),
                Transform.translate(
                  offset: Offset(c.armR.dx + armRShiftX, c.armR.dy + armRShiftY),
                  child: Transform.rotate(angle: armRAngle, alignment: Alignment.topCenter, child: _slotLayer(c.armR, 30, 68, Colors.indigo.shade700, isBirdOrAnimal ? 'WING' : 'R-ARM', 0)),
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
                decoration: BoxDecoration(color: fallback.withOpacity(0.85), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.black, width: 1.5)),
                child: Text(label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.white)),
              ));
    if (s.blur > 0) child = ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: s.blur, sigmaY: s.blur), child: child);
    return Opacity(
      opacity: s.opacity.clamp(0.05, 1.0),
      child: Transform.translate(offset: Offset(s.dx, s.dy), child: Transform.rotate(angle: angle + s.rotation, alignment: Alignment.topCenter, child: child)),
    );
  }
}

class _PathOverlayPainter extends CustomPainter {
  final List<Offset> points;
  _PathOverlayPainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()..color = Colors.amberAccent.withOpacity(0.85)..strokeWidth = 2.0..style = PaintingStyle.stroke;
    final path = Path()..moveTo(center.dx + points.first.dx, center.dy + points.first.dy);
    for (int i = 1; i < points.length; i++) {
      path.lineTo(center.dx + points[i].dx, center.dy + points[i].dy);
    }
    canvas.drawPath(path, paint);
    final dotPaint = Paint()..color = Colors.redAccent;
    for (final p in points) {
      canvas.drawCircle(center + p, 4, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _PathOverlayPainter oldDelegate) => oldDelegate.points != points;
}
