import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PuppetStudioApp());
}

class PuppetStudioApp extends StatelessWidget {
  const PuppetStudioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Toon Studio',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: const StudioWorkspace(),
    );
  }
}

enum StudioTab { parts, anim, bg, cam, vfx, audio, timeline, exportTab }
enum ActionPreset { idle, walk, talk, jump, slip, sleepTwo }
enum StudioViewPose { front, threeQuarterFront, threeQuarterBack, back, side }
enum IndianCharacterModelType { cartoonCharacter2D, puppet3D }
enum TouchAdjustTool { none, scale, stretch }
enum StudioMaskMode { none, circle, rrect, wipeL, wipeR }
class PartSlot {
  PartSlot({
    this.path,
    this.visible = true,
    this.dx = 0,
    this.dy = 0,
    this.scaleX = 1,
    this.scaleY = 1,
    this.rotation = 0,
    this.opacity = 1,
    this.blur = 0,
  });

  String? path;
  bool visible;
  double dx, dy, scaleX, scaleY, rotation, opacity, blur;
}

class StudioCharacter {
  StudioCharacter({
    required this.id,
    required this.name,
    this.modelType = IndianCharacterModelType.cartoonCharacter2D,
    this.gender = 'Male',
    this.viewPose = StudioViewPose.front,
    this.x = 0,
    this.y = 0,
    this.scaleX = 1,
    this.scaleY = 1,
    this.lockScaleXY = true,
    this.rotation = 0,
    this.speed = 1,
    this.opacity = 1,
    this.charBlur = 0,
    this.brightness = 0,
    this.contrast = 1,
    this.saturation = 1,
    this.shadowEnabled = true,
    this.shadowColor = Colors.black,
    this.shadowOpacity = 0.45,
    this.shadowDx = 0,
    this.shadowDy = 14,
    this.rimLightingEnabled = false,
    this.rimColor = Colors.cyanAccent,
    this.rimOpacity = 0.6,
    this.rimDx = 0,
    this.rimDy = 0,
    this.flipLR = false,
  });

  final String id;
  String name;
  IndianCharacterModelType modelType;
  String gender;
  StudioViewPose viewPose;

  double x, y, scaleX, scaleY, rotation, speed, opacity, charBlur;
  bool lockScaleXY, flipLR;

  double brightness, contrast, saturation;
  bool shadowEnabled, rimLightingEnabled;
  Color shadowColor, rimColor;
  double shadowOpacity, shadowDx, shadowDy, rimOpacity, rimDx, rimDy;

  final PartSlot hairBack = PartSlot();
  final PartSlot head = PartSlot();
  final PartSlot hairFront = PartSlot();
  final PartSlot beard = PartSlot();
  final PartSlot eyes = PartSlot();
  final PartSlot eyesClosed = PartSlot();
  final PartSlot body = PartSlot();
  final PartSlot rightUpperHand = PartSlot();
  final PartSlot rightLowerHand = PartSlot();
  final PartSlot leftUpperHand = PartSlot();
  final PartSlot leftLowerHand = PartSlot();
  final PartSlot rightUpperLeg = PartSlot();
  final PartSlot rightLowerLeg = PartSlot();
  final PartSlot leftUpperLeg = PartSlot();
  final PartSlot leftLowerLeg = PartSlot();
  final PartSlot vehicle = PartSlot();
  final PartSlot propR = PartSlot();
  final PartSlot propL = PartSlot();
  final PartSlot propMouth = PartSlot();

  final List<PartSlot> mouths = List.generate(8, (_) => PartSlot());
  final List<PartSlot> brows = List.generate(8, (_) => PartSlot());
  final List<StudioViewPose> allowedPoses = StudioViewPose.values;

  bool get isBackFacing =>
      viewPose == StudioViewPose.back || viewPose == StudioViewPose.threeQuarterBack;

  PartSlot activeMouth(bool talkOpen) =>
      !talkOpen ? mouths.first : (mouths.length > 2 ? mouths[2] : mouths.first);

  PartSlot activeBrow() => brows.first;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'modelType': modelType.name,
        'gender': gender,
        'viewPose': viewPose.name,
        'x': x,
        'y': y,
        'scaleX': scaleX,
        'scaleY': scaleY,
        'rotation': rotation,
        'speed': speed,
        'opacity': opacity,
        'charBlur': charBlur,
      };

  void applyJson(Map<String, dynamic> json) {
    name = (json['name'] as String?) ?? name;
    x = (json['x'] as num?)?.toDouble() ?? x;
    y = (json['y'] as num?)?.toDouble() ?? y;
    scaleX = (json['scaleX'] as num?)?.toDouble() ?? scaleX;
    scaleY = (json['scaleY'] as num?)?.toDouble() ?? scaleY;
    rotation = (json['rotation'] as num?)?.toDouble() ?? rotation;
    speed = (json['speed'] as num?)?.toDouble() ?? speed;
    opacity = (json['opacity'] as num?)?.toDouble() ?? opacity;
    charBlur = (json['charBlur'] as num?)?.toDouble() ?? charBlur;
  }
}

class SceneState {
  double bgDx = 0, bgDy = 0, bgBlur = 0, maskProgress = 1.0;
  String? bgImagePath;
  String vfxPreset = 'none';
  StudioMaskMode maskMode = StudioMaskMode.none;
  List<Offset> pathPoints = [];
  bool editPathMode = false;
  int frame = 0;
}
class StudioWorkspace extends StatefulWidget {
  const StudioWorkspace({super.key});

  @override
  State<StudioWorkspace> createState() => _StudioWorkspaceState();
}

class _StudioWorkspaceState extends State<StudioWorkspace> {
  static const _channel = MethodChannel('com.toonstudio/native');
  static const _allPartKeys = [
    'hairBack', 'head', 'hairFront', 'beard',
    'rightUpperHand', 'rightLowerHand', 'leftUpperHand', 'leftLowerHand',
    'rightUpperLeg', 'rightLowerLeg', 'leftUpperLeg', 'leftLowerLeg',
    'vehicle', 'propR', 'propL', 'propMouth',
  ];

  final GlobalKey _stageKey = GlobalKey();
  final TextEditingController _animSearchCtrl = TextEditingController();

  StudioTab _tab = StudioTab.parts;
  ActionPreset _actionCat = ActionPreset.idle;
  String _animSearch = '';

  final List<StudioCharacter> _chars = [
    StudioCharacter(id: 'char_1', name: 'Cartoon Char 1'),
  ];
  int _activeCharIdx = 0;
  final SceneState _scene = SceneState();

  double _camZoom = 1.0, _camShake = 0.0, _volume = 1.0;
  String? _audioPath;
  bool _isPlaying = false, _previewTalk = false, _previewBlink = false;

  StudioCharacter get _c => _chars[_activeCharIdx];

  @override
  void dispose() {
    _animSearchCtrl.dispose();
    super.dispose();
  }
    Future<String?> _pickFile(String type) async {
    try {
      return await _channel.invokeMethod<String>('pickFile', {'type': type});
    } catch (_) {
      return null;
    }
  }

  void _togglePlay() {
    setState(() => _isPlaying = !_isPlaying);
    if (_isPlaying) {
      Future.doWhile(() async {
        await Future.delayed(const Duration(milliseconds: 33));
        if (!mounted || !_isPlaying) return false;
        setState(() {
          _scene.frame = (_scene.frame + 1) % 1200;
          _previewBlink = (_scene.frame % 90) < 4;
        });
        return true;
      });
    }
  }

  Future<void> _export4KVideo() async {
    try {
      await _channel.invokeMethod('export4K', {
        'audioPath': _audioPath,
        'volume': _volume,
        'frameCount': 1200,
        'resolution': '3840x2160',
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('4K Export started.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Native 4K encoder not connected yet.')),
      );
    }
  }

  Future<void> _openCharacterBuilder({StudioCharacter? base}) async {
    final target = base ??
        StudioCharacter(
          id: 'char_${_chars.length + 1}',
          name: 'Cartoon Char ${_chars.length + 1}',
        );
    final result = await Navigator.of(context).push<StudioCharacter>(
      MaterialPageRoute(
        builder: (_) => CharacterBuilderScreen(
          character: target,
          onPickImage: () => _pickFile('image/*'),
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() {
        if (base == null) {
          _chars.add(result);
          _activeCharIdx = _chars.length - 1;
        } else {
          _chars[_activeCharIdx] = result;
        }
      });
    }
  }

  Widget _slider(String label, double value, double min, double max, ValueChanged<double> onChanged) {
    return Row(
      children: [
        SizedBox(width: 96, child: Text('$label: ${value.toStringAsFixed(2)}', style: const TextStyle(fontSize: 11))),
        Expanded(child: Slider(value: value.clamp(min, max), min: min, max: max, onChanged: onChanged)),
      ],
    );
  }
    Widget _buildTabPanel() {
    final c = _c;
    final filteredAnims = ActionPreset.values.where((a) {
      final q = _animSearch.trim().toLowerCase();
      return q.isEmpty || a.name.toLowerCase().contains(q);
    }).toList();

    return switch (_tab) {
      StudioTab.parts => ListView(
          padding: const EdgeInsets.all(10),
          children: [
            FilledButton.icon(onPressed: () => _openCharacterBuilder(), icon: const Icon(Icons.person_add), label: const Text('Create New Character')),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: () => _openCharacterBuilder(base: c), icon: const Icon(Icons.edit), label: Text('Edit ${c.name}')),
            Wrap(
              spacing: 6,
              children: [
                FilterChip(label: const Text('Flip LR'), selected: c.flipLR, onSelected: (v) => setState(() => c.flipLR = v)),
                FilterChip(label: const Text('Lock XY'), selected: c.lockScaleXY, onSelected: (v) => setState(() => c.lockScaleXY = v)),
                FilterChip(label: const Text('Shadow'), selected: c.shadowEnabled, onSelected: (v) => setState(() => c.shadowEnabled = v)),
                FilterChip(label: const Text('Rim Light'), selected: c.rimLightingEnabled, onSelected: (v) => setState(() => c.rimLightingEnabled = v)),
              ],
            ),
            _slider('Pos X', c.x, -220, 220, (v) => setState(() => c.x = v)),
            _slider('Pos Y', c.y, -140, 140, (v) => setState(() => c.y = v)),
            _slider('Scale X', c.scaleX, 0.25, 3.0, (v) => setState(() { c.scaleX = v; if (c.lockScaleXY) c.scaleY = v; })),
            _slider('Scale Y', c.scaleY, 0.25, 3.0, (v) => setState(() { c.scaleY = v; if (c.lockScaleXY) c.scaleX = v; })),
            _slider('Rotation', c.rotation, -180, 180, (v) => setState(() => c.rotation = v)),
            _slider('Speed', c.speed, 0.3, 3.0, (v) => setState(() => c.speed = v)),
            _slider('Opacity', c.opacity, 0.1, 1.0, (v) => setState(() => c.opacity = v)),
            _slider('Char Blur', c.charBlur, 0, 14, (v) => setState(() => c.charBlur = v)),
          ],
        ),
      StudioTab.anim => ListView(
          padding: const EdgeInsets.all(10),
          children: [
            TextField(controller: _animSearchCtrl, decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search action...'), onChanged: (v) => setState(() => _animSearch = v)),
            Wrap(spacing: 6, children: ActionPreset.values.map((p) => ChoiceChip(label: Text(p.name), selected: _actionCat == p, onSelected: (_) => setState(() => _actionCat = p))).toList()),
            ...filteredAnims.map((a) => ListTile(dense: true, title: Text('Preset: ${a.name}'), trailing: const Icon(Icons.play_arrow), onTap: () => setState(() => _actionCat = a))),
          ],
        ),
      StudioTab.bg => ListView(
          padding: const EdgeInsets.all(10),
          children: [
            FilledButton.icon(onPressed: () async { final p = await _pickFile('image/*'); if (p != null) setState(() => _scene.bgImagePath = p); }, icon: const Icon(Icons.image), label: const Text('Pick Background')),
            _slider('BG X', _scene.bgDx, -220, 220, (v) => setState(() => _scene.bgDx = v)),
            _slider('BG Y', _scene.bgDy, -140, 140, (v) => setState(() => _scene.bgDy = v)),
            _slider('BG Blur', _scene.bgBlur, 0, 20, (v) => setState(() => _scene.bgBlur = v)),
            DropdownButton<StudioMaskMode>(
              value: _scene.maskMode,
              items: StudioMaskMode.values.map((m) => DropdownMenuItem(value: m, child: Text('Mask: ${m.name}'))).toList(),
              onChanged: (v) => setState(() => _scene.maskMode = v ?? StudioMaskMode.none),
            ),
            _slider('Mask Progress', _scene.maskProgress, 0.05, 1.0, (v) => setState(() => _scene.maskProgress = v)),
          ],
        ),
      StudioTab.cam => ListView(
          padding: const EdgeInsets.all(10),
          children: [
            _slider('Cam Zoom', _camZoom, 0.7, 2.5, (v) => setState(() => _camZoom = v)),
            _slider('Cam Shake', _camShake, 0, 2.5, (v) => setState(() => _camShake = v)),
            SwitchListTile(title: const Text('Path Edit Mode'), value: _scene.editPathMode, onChanged: (v) => setState(() => _scene.editPathMode = v)),
            TextButton(onPressed: () => setState(() => _scene.pathPoints.clear()), child: const Text('Clear Path')),
          ],
        ),
      StudioTab.vfx => ListView(
          padding: const EdgeInsets.all(10),
          children: [
            _slider('Brightness', c.brightness, -0.5, 0.5, (v) => setState(() => c.brightness = v)),
            _slider('Contrast', c.contrast, 0.5, 1.8, (v) => setState(() => c.contrast = v)),
            _slider('Saturation', c.saturation, 0, 2.0, (v) => setState(() => c.saturation = v)),
            _slider('Shadow X', c.shadowDx, -60, 60, (v) => setState(() => c.shadowDx = v)),
            _slider('Shadow Y', c.shadowDy, -60, 60, (v) => setState(() => c.shadowDy = v)),
            _slider('Shadow Opacity', c.shadowOpacity, 0, 1, (v) => setState(() => c.shadowOpacity = v)),
            _slider('Rim X', c.rimDx, -40, 40, (v) => setState(() => c.rimDx = v)),
            _slider('Rim Y', c.rimDy, -40, 40, (v) => setState(() => c.rimDy = v)),
            _slider('Rim Opacity', c.rimOpacity, 0, 1, (v) => setState(() => c.rimOpacity = v)),
            DropdownButton<String>(
              value: _scene.vfxPreset,
              items: const [DropdownMenuItem(value: 'none', child: Text('VFX: None')), DropdownMenuItem(value: 'rain', child: Text('VFX: Rain'))],
              onChanged: (v) => setState(() => _scene.vfxPreset = v ?? 'none'),
            ),
          ],
        ),
      StudioTab.audio => ListView(
          padding: const EdgeInsets.all(10),
          children: [
            FilledButton.icon(onPressed: () async { final p = await _pickFile('audio/*'); if (p != null) setState(() => _audioPath = p); }, icon: const Icon(Icons.audiotrack), label: Text(_audioPath == null ? 'Pick MP3 Audio' : 'Audio Selected')),
            _slider('Volume', _volume, 0, 1, (v) async { setState(() => _volume = v); try { await _channel.invokeMethod('setVolume', {'volume': v}); } catch (_) {} }),
          ],
        ),
      StudioTab.timeline => ListView(
          padding: const EdgeInsets.all(10),
          children: [
            Row(children: [
              FilledButton.icon(onPressed: _togglePlay, icon: Icon(_isPlaying ? Icons.pause : Icons.play_arrow), label: Text(_isPlaying ? 'Pause' : 'Play')),
              const SizedBox(width: 8),
              FilterChip(label: const Text('Talk'), selected: _previewTalk, onSelected: (v) => setState(() => _previewTalk = v)),
              const SizedBox(width: 6),
              FilterChip(label: const Text('Blink'), selected: _previewBlink, onSelected: (v) => setState(() => _previewBlink = v)),
            ]),
            _slider('Frame', _scene.frame.toDouble(), 0, 1200, (v) => setState(() => _scene.frame = v.toInt())),
          ],
        ),
      StudioTab.exportTab => ListView(
          padding: const EdgeInsets.all(10),
          children: [
            const ListTile(leading: Icon(Icons.high_quality), title: Text('Watermark-Free 4K Export Ready'), subtitle: Text('MP3 + 4K Pipeline')),
            FilledButton.icon(onPressed: _export4KVideo, icon: const Icon(Icons.movie_creation), label: const Text('Export 4K MP4')),
          ],
        ),
    };
    }
    Widget _drawCharStatic(StudioCharacter c, bool blink, bool talkOpen, double t) {
    double bodyRot = 0, bob = 0;
    switch (_actionCat) {
      case ActionPreset.walk:
        bodyRot = math.sin(t * 6) * 0.08;
        bob = math.sin(t * 12).abs() * -8;
      case ActionPreset.jump:
        bob = -24;
      case ActionPreset.slip:
        bodyRot = -0.85;
        bob = 18;
      case ActionPreset.sleepTwo:
        bodyRot = -1.25;
        bob = 20;
      case ActionPreset.idle:
      case ActionPreset.talk:
        break;
    }

    final b = c.brightness * 255.0, ct = c.contrast, sa = c.saturation;
    final r = 0.2126 * (1 - sa), g = 0.7152 * (1 - sa), bl = 0.0722 * (1 - sa);
    final matrix = <double>[
      (r + sa) * ct, g * ct, bl * ct, 0, b,
      r * ct, (g + sa) * ct, bl * ct, 0, b,
      r * ct, g * ct, (bl + sa) * ct, 0, b,
      0, 0, 0, 1, 0,
    ];

    Widget limbChain(PartSlot upper, PartSlot lower, String label) {
      return Transform.translate(
        offset: Offset(upper.dx, upper.dy),
        child: Transform.rotate(
          angle: upper.rotation,
          alignment: Alignment.topCenter,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _slotLayerStatic(upper, 26, 38, Colors.deepOrange, label, 0),
            Transform.translate(
              offset: Offset(lower.dx, lower.dy - 26),
              child: Transform.rotate(angle: lower.rotation, alignment: Alignment.topCenter, child: _slotLayerStatic(lower, 24, 34, Colors.orange, label, 0)),
            ),
          ]),
        ),
      );
    }

    return ColorFiltered(
      colorFilter: ColorFilter.matrix(matrix),
      child: Opacity(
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
                  if (c.shadowEnabled) BoxShadow(color: c.shadowColor.withOpacity(c.shadowOpacity.clamp(0, 1)), blurRadius: 14, offset: Offset(c.shadowDx, c.shadowDy)),
                  if (c.rimLightingEnabled) BoxShadow(color: c.rimColor.withOpacity(c.rimOpacity.clamp(0, 1)), blurRadius: 14, spreadRadius: 2, offset: Offset(c.rimDx, c.rimDy)),
                ]),
                child: Stack(alignment: Alignment.center, children: [
                  if (c.vehicle.visible) _slotLayerStatic(c.vehicle, 180, 90, Colors.teal, 'VEHICLE', 0),
                  _slotLayerStatic(c.hairBack, 92, 92, Colors.brown.shade900, '', 0),
                  limbChain(c.leftUpperLeg, c.leftLowerLeg, 'LEG-L'),
                  limbChain(c.rightUpperLeg, c.rightLowerLeg, 'LEG-R'),
                  limbChain(c.leftUpperHand, c.leftLowerHand, 'ARM-L'),
                  _slotLayerStatic(c.body, 64, 90, Colors.amber.shade700, 'BODY', 0),
                  _slotLayerStatic(c.head, 82, 76, Colors.amber.shade300, 'HEAD', 0),
                  if (c.beard.visible) _slotLayerStatic(c.beard, 60, 44, Colors.brown.shade800, 'BEARD', 0),
                  _slotLayerStatic(blink && c.eyesClosed.path != null ? c.eyesClosed : c.eyes, 54, 24, Colors.transparent, '', 0),
                  _slotLayerStatic(c.activeMouth(talkOpen), 40, 20, Colors.transparent, '', 0),
                  _slotLayerStatic(c.hairFront, 84, 50, Colors.brown.shade700, 'HAIR', 0),
                  if (c.propMouth.visible) _slotLayerStatic(c.propMouth, 56, 32, Colors.amber, 'MOUTH', 0),
                  if (c.propR.visible) _slotLayerStatic(c.propR, 40, 40, Colors.amber, 'PROP-R', 0),
                  if (c.propL.visible) _slotLayerStatic(c.propL, 40, 40, Colors.cyan, 'PROP-L', 0),
                  limbChain(c.rightUpperHand, c.rightLowerHand, 'ARM-R'),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static Widget _slotLayerStatic(PartSlot s, double w, double h, Color fallback, String label, double angle) {
    if (!s.visible) return const SizedBox.shrink();
    Widget child = s.path != null
        ? Image.file(File(s.path!), width: w * s.scaleX, height: h * s.scaleY, fit: BoxFit.contain)
        : (label.isEmpty
            ? const SizedBox.shrink()
            : Container(width: w * s.scaleX, height: h * s.scaleY, alignment: Alignment.center, decoration: BoxDecoration(color: fallback.withOpacity(0.65), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white24)), child: Text(label, style: const TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: Colors.white))));
    if (s.blur > 0) child = ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: s.blur, sigmaY: s.blur), child: child);
    return Opacity(opacity: s.opacity.clamp(0.05, 1.0), child: Transform.translate(offset: Offset(s.dx, s.dy), child: Transform.rotate(angle: s.rotation + angle, child: child)));
  }
    @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [CustomPaint(size: const Size(26, 26), painter: _ToonStudioLogoPainter()), const SizedBox(width: 8), const Text('Toon Studio')]),
        actions: [IconButton(icon: Icon(_isPlaying ? Icons.pause : Icons.play_arrow), onPressed: _togglePlay)],
      ),
      body: Column(children: [
        Expanded(
          flex: 5,
          child: RepaintBoundary(
            key: _stageKey,
            child: ClipPath(
              clipper: _StudioPathMaskClipper(node: _scene.maskMode, progress: _scene.maskProgress),
              child: GestureDetector(
                onTapDown: (d) { if (_scene.editPathMode) setState(() => _scene.pathPoints.add(d.localPosition)); },
                child: Stack(fit: StackFit.expand, children: [
                  if (_scene.bgImagePath != null)
                    Transform.translate(offset: Offset(_scene.bgDx, _scene.bgDy), child: ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: _scene.bgBlur, sigmaY: _scene.bgBlur), child: Image.file(File(_scene.bgImagePath!), fit: BoxFit.cover)))
                  else
                    Container(color: const Color(0xFF10131C)),
                  Transform.scale(
                    scale: _camZoom,
                    child: Transform.translate(
                      offset: Offset(math.sin(_scene.frame * 0.7) * _camShake * 6, math.cos(_scene.frame * 0.9) * _camShake * 6),
                      child: Center(child: _drawCharStatic(_c, _previewBlink, _previewTalk, _scene.frame / 30.0)),
                    ),
                  ),
                  CustomPaint(size: Size.infinite, painter: _PathOverlayPainter(_scene.pathPoints, highlight: _scene.editPathMode)),
                  IgnorePointer(child: CustomPaint(size: Size.infinite, painter: _OverlayEffectPainter(frame: _scene.frame, preset: _scene.vfxPreset))),
                ]),
              ),
            ),
          ),
        ),
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: StudioTab.values.map((t) => Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: ChoiceChip(label: Text(t.name), selected: _tab == t, onSelected: (_) => setState(() => _tab = t)))).toList())),
        Expanded(flex: 4, child: _buildTabPanel()),
      ]),
    );
  }
}
class CharacterBuilderScreen extends StatefulWidget {
  const CharacterBuilderScreen({super.key, required this.character, required this.onPickImage});
  final StudioCharacter character;
  final Future<String?> Function() onPickImage;

  @override
  State<CharacterBuilderScreen> createState() => _CharacterBuilderScreenState();
}

class _CharacterBuilderScreenState extends State<CharacterBuilderScreen> {
  late StudioCharacter _draft;
  late TextEditingController _nameCtrl;
  final List> _history = [];
  Map<String, dynamic>? _appliedSnapshot;

  String _partKey = 'head';
  TouchAdjustTool _tool = TouchAdjustTool.none;
  bool _showBones = true, _previewTalk = false, _previewBlink = false;
  String? _linkSource;

  @override
  void initState() {
    super.initState();
    _draft = widget.character;
    _nameCtrl = TextEditingController(text: _draft.name);
    _appliedSnapshot = _draft.toJson();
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

  PartSlot _slot(String key) {
    if (key.startsWith('mouth_')) {
      final idx = (int.tryParse(key.split('_').last) ?? 0).clamp(0, 7);
      return _draft.mouths[idx];
    }
    if (key.startsWith('brow_')) {
      final idx = (int.tryParse(key.split('_').last) ?? 0).clamp(0, 7);
      return _draft.brows[idx];
    }
    return switch (key) {
      'hairBack' => _draft.hairBack,
      'hairFront' => _draft.hairFront,
      'beard' => _draft.beard,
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

  void _autoMatch(PartSlot s, String key) {
    _pushHist();
    setState(() {
      s.dx = 0;
      s.dy = switch (key) {
        'head' => -68,
        'body' => 16,
        'rightUpperHand' => 54,
        'leftUpperHand' => -54,
        'rightLowerHand' || 'leftLowerHand' || 'rightLowerLeg' || 'leftLowerLeg' => 34,
        'rightUpperLeg' || 'leftUpperLeg' => 52,
        _ => 0,
      };
      s.scaleX = 1;
      s.scaleY = 1;
      s.rotation = 0;
    });
  }

  Widget _rowSlider(String label, double value, double min, double max, ValueChanged<double> onChanged) {
    return Row(children: [
      SizedBox(width: 76, child: Text('$label: ${value.toStringAsFixed(1)}', style: const TextStyle(fontSize: 11))),
      Expanded(child: Slider(value: value.clamp(min, max), min: min, max: max, onChangeStart: (_) => _pushHist(), onChanged: onChanged)),
    ]);
  }
    @override
  Widget build(BuildContext context) {
    final slot = _slot(_partKey);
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
        Padding(padding: const EdgeInsets.all(8), child: TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Character Name', border: OutlineInputBorder()))),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 9 / 16,
              child: Container(
                decoration: BoxDecoration(color: const Color(0xFF131A26), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.amberAccent.withOpacity(0.45))),
                child: Stack(alignment: Alignment.center, children: [
                  GestureDetector(
                    onPanStart: (_) => _pushHist(),
                    onPanUpdate: (d) => setState(() {
                      if (_tool == TouchAdjustTool.scale) {
                        final delta = (d.delta.dx + d.delta.dy) * 0.01;
                        slot.scaleX = (slot.scaleX + delta).clamp(0.25, 3.0);
                        slot.scaleY = (slot.scaleY + delta).clamp(0.25, 3.0);
                      } else if (_tool == TouchAdjustTool.stretch) {
                        slot.scaleX = (slot.scaleX + d.delta.dx * 0.012).clamp(0.25, 3.0);
                        slot.scaleY = (slot.scaleY + d.delta.dy * 0.012).clamp(0.25, 3.0);
                      } else {
                        slot.dx = (slot.dx + d.delta.dx).clamp(-180, 180);
                        slot.dy = (slot.dy + d.delta.dy).clamp(-160, 160);
                      }
                    }),
                    child: _StudioWorkspaceState._slotLayerStatic(slot, 96, 96, Colors.amber, _partKey, 0),
                  ),
                  if (_showBones) IgnorePointer(child: CustomPaint(size: Size.infinite, painter: _RigBonesPainter(c: _draft, selectedKey: _partKey, linkSource: _linkSource))),
                  Positioned(top: 8, right: 8, child: Column(children: [
                    FilterChip(label: const Text('Talk'), selected: _previewTalk, onSelected: (v) => setState(() => _previewTalk = v)),
                    FilterChip(label: const Text('Blink'), selected: _previewBlink, onSelected: (v) => setState(() => _previewBlink = v)),
                  ])),
                ]),
              ),
            ),
          ),
        ),
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
          ActionChip(label: const Text('Auto Match'), onPressed: () => _autoMatch(slot, _partKey)),
          ChoiceChip(label: const Text('Scale'), selected: _tool == TouchAdjustTool.scale, onSelected: (_) => setState(() => _tool = TouchAdjustTool.scale)),
          ChoiceChip(label: const Text('Stretch'), selected: _tool == TouchAdjustTool.stretch, onSelected: (_) => setState(() => _tool = TouchAdjustTool.stretch)),
          ActionChip(label: const Text('Reset Image'), onPressed: () { _pushHist(); setState(() { slot.path = null; slot.scaleX = 1; slot.scaleY = 1; slot.rotation = 0; }); }),
          ActionChip(label: const Text('Cancel'), onPressed: () => setState(() { if (_appliedSnapshot != null) _draft.applyJson(_appliedSnapshot!); })),
          ActionChip(label: const Text('Reply'), onPressed: () { if (_history.isNotEmpty) setState(() => _draft.applyJson(_history.removeLast())); }),
          FilledButton.tonal(onPressed: () { _appliedSnapshot = _draft.toJson(); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Part changes applied'))); }, child: const Text('Apply')),
          FilterChip(label: const Text('Bones'), selected: _showBones, onSelected: (v) => setState(() => _showBones = v)),
          FilterChip(label: Text(_linkSource == null ? 'Link Target' : 'Linked'), selected: _linkSource != null, onSelected: (v) => setState(() => _linkSource = v ? _partKey : null)),
          FilledButton.tonalIcon(onPressed: () async { final path = await widget.onPickImage(); if (path != null) setState(() { slot.path = path; slot.visible = true; }); }, icon: const Icon(Icons.upload), label: Text('PNG: $_partKey')),
        ])),
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
          for (final k in _StudioWorkspaceState._allPartKeys) Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: ChoiceChip(label: Text(k), selected: _partKey == k, onSelected: (_) => setState(() => _partKey = k))),
          for (int i = 0; i < 8; i++) Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: ChoiceChip(label: Text('mouth_$i'), selected: _partKey == 'mouth_$i', onSelected: (_) => setState(() => _partKey = 'mouth_$i'))),
          for (int i = 0; i < 8; i++) Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: ChoiceChip(label: Text('brow_$i'), selected: _partKey == 'brow_$i', onSelected: (_) => setState(() => _partKey = 'brow_$i'))),
        ])),
        _rowSlider('X', slot.dx, -180, 180, (v) => setState(() => slot.dx = v)),
        _rowSlider('Y', slot.dy, -160, 160, (v) => setState(() => slot.dy = v)),
        _rowSlider('Scale X', slot.scaleX, 0.25, 3.0, (v) => setState(() => slot.scaleX = v)),
        _rowSlider('Scale Y', slot.scaleY, 0.25, 3.0, (v) => setState(() => slot.scaleY = v)),
        _rowSlider('Rotate', slot.rotation, -3.14, 3.14, (v) => setState(() => slot.rotation = v)),
      ]),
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
  const _StudioPathMaskClipper({required this.node, required this.progress});
  final StudioMaskMode node;
  final double progress;

  @override
  Path getClip(Size size) {
    final r = Offset.zero & size;
    return switch (node) {
      StudioMaskMode.none => Path()..addRect(r),
      StudioMaskMode.circle => Path()..addOval(Rect.fromCircle(center: size.center(Offset.zero), radius: math.min(size.width, size.height) * 0.5 * progress)),
      StudioMaskMode.rrect => Path()..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: size.center(Offset.zero), width: size.width * progress, height: size.height * progress), const Radius.circular(24))),
      StudioMaskMode.wipeL => Path()..addRect(Rect.fromLTWH(0, 0, size.width * progress, size.height)),
      StudioMaskMode.wipeR => Path()..addRect(Rect.fromLTWH(size.width * (1 - progress), 0, size.width * progress, size.height)),
    };
  }

  @override
  bool shouldReclip(covariant _StudioPathMaskClipper oldClipper) => oldClipper.node != node || oldClipper.progress != progress;
}
  class _RigBonesPainter extends CustomPainter {
  const _RigBonesPainter({required this.c, required this.selectedKey, required this.linkSource});
  final StudioCharacter c;
  final String selectedKey;
  final String? linkSource;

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
      canvas.drawCircle(e.value, isSel ? 7.7 : 5, Paint()..color = isSel ? Colors.amberAccent : Colors.white);
      canvas.drawCircle(e.value, isSel ? 7.9 : 6.5, Paint()..color = Colors.black..style = PaintingStyle.stroke..strokeWidth = 1.4);
    }
  }

  @override
  bool shouldRepaint(covariant _RigBonesPainter oldDelegate) => true;
  }
class _PathOverlayPainter extends CustomPainter {
  const _PathOverlayPainter(this.points, {this.highlight = false});
  final List<Offset> points;
  final bool highlight;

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
  const _OverlayEffectPainter({required this.frame, required this.preset});
  final int frame;
  final String preset;

  @override
  void paint(Canvas canvas, Size size) {
    if (preset != 'rain') return;
    final p = Paint()..color = Colors.lightBlueAccent.withOpacity(0.55)..strokeWidth = 1.2;
    for (int i = 0; i < 45; i++) {
      final x = ((i * 37 + frame * 5) % math.max(1, size.width.toInt())).toDouble();
      final y = ((i * 23 + frame * 18) % math.max(1, size.height.toInt())).toDouble();
      canvas.drawLine(Offset(x, y), Offset(x - 4, y + 14), p);
    }
  }

  @override
  bool shouldRepaint(covariant _OverlayEffectPainter oldDelegate) => oldDelegate.frame != frame || oldDelegate.preset != preset;
}

