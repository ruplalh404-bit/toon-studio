import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ToonStudioApp());
}

enum AppCategoryFolder {
  animations('Animations'),
  cutoutPuppet('Characters/Cutout_Puppet'),
  cartoon2D('Characters/Cartoon_2D'),
  human('Human'),
  savedHumans('Saved_Rendered_Humans'),
  vehicles('Vehicles'),
  birdsFeeders('Birds_Feeders'),
  animals('Animals');

  final String path;
  const AppCategoryFolder(this.path);
}

enum RigPose5 { front, threeQuarterFront, side, back, threeQuarterBack }

enum PreviewQuality { low, medium, high, ultra }

const List<String> kPuppetParts = [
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

class PartTransform {
  double dx;
  double dy;
  double scaleX;
  double scaleY;
  double rotation;
  bool visible;

  PartTransform({
    this.dx = 0,
    this.dy = 0,
    this.scaleX = 1,
    this.scaleY = 1,
    this.rotation = 0,
    this.visible = true,
  });

  PartTransform copy() => PartTransform(
        dx: dx,
        dy: dy,
        scaleX: scaleX,
        scaleY: scaleY,
        rotation: rotation,
        visible: visible,
      );
}

class CustomAnimationClip {
  final String name;
  final double durationSec;
  final Offset pathStart;
  final Offset pathEnd;

  const CustomAnimationClip({
    required this.name,
    this.durationSec = 2.0,
    this.pathStart = Offset.zero,
    this.pathEnd = const Offset(120, 0),
  });
}

class ToonStudioApp extends StatelessWidget {
  const ToonStudioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Toon Studio',
      theme: ThemeData.dark().copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6D4AFF),
          brightness: Brightness.dark,
        ),
      ),
      home: const ToonStudioHome(),
    );
  }
}

class ToonStudioLogo extends StatelessWidget {
  final double size;
  const ToonStudioLogo({super.key, this.size = 36});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.24),
        gradient: const LinearGradient(
          colors: [Color(0xFF6D4AFF), Color(0xFF231942)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: CustomPaint(painter: _ToonLogoPainter()),
    );
  }
}

class _ToonLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final framePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.06;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.18, h * 0.24, w * 0.64, h * 0.52),
        Radius.circular(w * 0.1),
      ),
      framePaint,
    );
    final jointPaint = Paint()..color = const Color(0xFFFFD166);
    canvas.drawCircle(Offset(w * 0.5, h * 0.38), w * 0.07, jointPaint);
    canvas.drawLine(
      Offset(w * 0.5, h * 0.45),
      Offset(w * 0.5, h * 0.63),
      Paint()
        ..color = const Color(0xFFFFD166)
        ..strokeWidth = w * 0.055
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
class ToonStudioHome extends StatefulWidget {
  const ToonStudioHome({super.key});

  @override
  State<ToonStudioHome> createState() => _ToonStudioHomeState();
}

class _ToonStudioHomeState extends State<ToonStudioHome> {
  final GlobalKey _canvasKey = GlobalKey();
  RigPose5 _pose = RigPose5.front;
  PreviewQuality _quality = PreviewQuality.high;
  bool _playing = false;
  bool _autoClose = true;
  bool _hideBorder = false;
  bool _chromaKey = false;
  double _cameraZoom = 1.0;
  double _blurAmount = 0.0;
  String _sceneBgName = 'Scene 1 BG';
  final String _characterName = 'Hero 1';
  String _audioTrack = 'None';
  String? _openDock;
  String _selectedPart = 'head';

  final Map<String, File?> _partFiles = {for (final p in kPuppetParts) p: null};
  final Map<String, PartTransform> _transforms = {
    for (final p in kPuppetParts) p: PartTransform(),
  };
  final Map<String, PartTransform> _backupTransforms = {
    for (final p in kPuppetParts) p: PartTransform(),
  };
  final List<CustomAnimationClip> _clips = [
    const CustomAnimationClip(name: 'Walk Loop'),
    const CustomAnimationClip(name: 'Talk Lip-Sync'),
    const CustomAnimationClip(name: 'Path Move'),
  ];

  @override
  void initState() {
    super.initState();
    _getRootDir();
  }

  Future<Directory> _getRootDir() async {
    final base = await getApplicationDocumentsDirectory();
    final root = Directory('${base.path}/ToonStudio_Workspace');
    if (!await root.exists()) await root.create(recursive: true);
    for (final folder in AppCategoryFolder.values) {
      final sub = Directory('${root.path}/${folder.path}');
      if (!await sub.exists()) await sub.create(recursive: true);
    }
    return root;
  }

  PartTransform get _current =>
      _transforms.putIfAbsent(_selectedPart, () => PartTransform());

  Future<void> _exportPng() async {
    setState(() => _hideBorder = true);
    await Future.delayed(const Duration(milliseconds: 50));

    final ctx = _canvasKey.currentContext;
    File? savedFile;
    if (ctx != null) {
      final obj = ctx.findRenderObject();
      if (obj is RenderRepaintBoundary) {
        final ratio = _quality == PreviewQuality.ultra ? 4.0 : 2.5;
        final ui.Image img = await obj.toImage(pixelRatio: ratio);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        if (data != null) {
          final root = await _getRootDir();
          final outDir = Directory(
            '${root.path}/${AppCategoryFolder.savedHumans.path}',
          );
          if (!await outDir.exists()) await outDir.create(recursive: true);
          final safeName = _characterName.trim().replaceAll(RegExp(r'[^\w\-]+'), '_');
          savedFile = File(
            '${outDir.path}/${safeName}_${_pose.name}_${DateTime.now().millisecondsSinceEpoch}.png',
          );
          await savedFile.writeAsBytes(data.buffer.asUint8List(), flush: true);
        }
      }
    }

    if (!mounted) return;
    setState(() => _hideBorder = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          savedFile != null ? 'Saved: ${savedFile.path.split('/').last}' : 'Export failed',
        ),
      ),
    );
  }

  Future<void> _setPartPathDialog() async {
    final ctrl = TextEditingController(text: _partFiles[_selectedPart]?.path ?? '');
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('PNG Path: $_selectedPart'),
        content: TextField(controller: ctrl),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, ''), child: const Text('Clear')),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Apply')),
        ],
      ),
    );
    if (res == null) return;
    setState(() => _partFiles[_selectedPart] = res.isEmpty ? null : File(res));
  }

  void _addCustomClipDialog() {
    final ctrl = TextEditingController(text: 'Custom Action');
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Custom Animation'),
        content: TextField(controller: ctrl),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final name = ctrl.text.trim();
              if (name.isNotEmpty) setState(() => _clips.add(CustomAnimationClip(name: name)));
              Navigator.pop(ctx);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }
    @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const Padding(padding: EdgeInsets.all(6), child: ToonStudioLogo(size: 36)),
        title: Text('Toon Studio • $_characterName'),
        actions: [
          IconButton(icon: const Icon(Icons.save_alt), onPressed: _exportPng),
          IconButton(
            icon: const Icon(Icons.folder_copy),
            onPressed: () => setState(() => _openDock = _openDock == 'folders' ? null : 'folders'),
          ),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                IconButton(
                  onPressed: () => setState(() => _pose = RigPose5.values[(_pose.index - 1).clamp(0, 4)]),
                  icon: const Icon(Icons.skip_previous),
                ),
                IconButton(
                  onPressed: () => setState(() => _playing = !_playing),
                  icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                ),
                IconButton(
                  onPressed: () => setState(() => _playing = false),
                  icon: const Icon(Icons.stop),
                ),
                IconButton(
                  onPressed: () => setState(() => _pose = RigPose5.values[(_pose.index + 1).clamp(0, 4)]),
                  icon: const Icon(Icons.skip_next),
                ),
                Text('${_pose.name} • ${_playing ? "PLAY" : "IDLE"}'),
                const SizedBox(width: 12),
                DropdownButton<PreviewQuality>(
                  value: _quality,
                  onChanged: (v) => v != null ? setState(() => _quality = v) : null,
                  items: PreviewQuality.values
                      .map((q) => DropdownMenuItem(value: q, child: Text(q.name.toUpperCase())))
                      .toList(),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 5,
            child: Container(
              color: _chromaKey ? const Color(0xFF0B5D1E) : const Color(0xFF14131A),
              alignment: Alignment.center,
              child: Transform.scale(
                scale: _cameraZoom,
                child: ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(sigmaX: _blurAmount, sigmaY: _blurAmount),
                  child: RepaintBoundary(
                    key: _canvasKey,
                    child: SizedBox(
                      width: 360,
                      height: 360,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [for (final part in kPuppetParts) _buildPartLayer(part)],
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
                _chip('Auto Match', () => setState(() {
                      _current.scaleX = 1.0;
                      _current.scaleY = 1.0;
                      _current.rotation = 0.0;
                    })),
                _chip('Scale', () => setState(() {
                      _current.scaleX *= 1.1;
                      _current.scaleY *= 1.1;
                    })),
                _chip('Stretch', () => setState(() => _current.scaleY *= 1.15)),
                _chip('Rotate', () => setState(() => _current.rotation += 0.12)),
                _chip('Reset', () => setState(() => _transforms[_selectedPart] = PartTransform())),
                _chip('Reply', () => setState(() {
                      _transforms[_selectedPart] = (_backupTransforms[_selectedPart] ?? PartTransform()).copy();
                    })),
                _chip('PNG Path', _setPartPathDialog),
                _chip('Visible', () => setState(() => _current.visible = !_current.visible)),
                _chip('Cancel', () => setState(() => _openDock = null)),
                _chip('Apply', () {
                  _backupTransforms[_selectedPart] = _current.copy();
                  if (_autoClose) setState(() => _openDock = null);
                }),
              ],
            ),
          ),
          if (_openDock == 'folders')
            SizedBox(
              height: 120,
              child: ListView(
                children: AppCategoryFolder.values.map((f) => ListTile(dense: true, title: Text(f.path))).toList(),
              ),
            ),
          if (_openDock == 'parts')
            SizedBox(
              height: 85,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: kPuppetParts
                    .map((p) => Padding(
                          padding: const EdgeInsets.all(6),
                          child: ChoiceChip(
                            label: Text(p),
                            selected: _selectedPart == p,
                            onSelected: (_) => setState(() {
                              _selectedPart = p;
                              if (_autoClose) _openDock = null;
                            }),
                          ),
                        ))
                    .toList(),
              ),
            ),
          if (_openDock == 'anims')
            SizedBox(
              height: 85,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(padding: const EdgeInsets.all(6), child: ActionChip(label: const Text('+ Custom'), onPressed: _addCustomClipDialog)),
                  ..._clips.map((c) => Padding(
                        padding: const EdgeInsets.all(6),
                        child: ActionChip(
                          label: Text(c.name),
                          onPressed: () => setState(() {
                            _playing = true;
                            if (_autoClose) _openDock = null;
                          }),
                        ),
                      )),
                ],
              ),
            ),
          if (_openDock == 'media')
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Row(
                children: [
                  Expanded(child: Text('BG: $_sceneBgName')),
                  Expanded(child: Text('Audio: $_audioTrack')),
                  TextButton(
                    onPressed: () => setState(() {
                      _sceneBgName = _sceneBgName == 'Scene 1 BG' ? 'Village Night' : 'Scene 1 BG';
                      _audioTrack = _audioTrack == 'None' ? 'voice_01.mp3' : 'None';
                    }),
                    child: const Text('Switch'),
                  ),
                ],
              ),
            ),
          if (_openDock == 'vfx')
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  const Text('Zoom'),
                  Expanded(child: Slider(value: _cameraZoom, min: 0.5, max: 2.0, onChanged: (v) => setState(() => _cameraZoom = v))),
                  const Text('Blur'),
                  Expanded(child: Slider(value: _blurAmount, min: 0.0, max: 8.0, onChanged: (v) => setState(() => _blurAmount = v))),
                  IconButton(
                    icon: Icon(_chromaKey ? Icons.check_box : Icons.check_box_outline_blank),
                    onPressed: () => setState(() => _chromaKey = !_chromaKey),
                  ),
                ],
              ),
            ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                TextButton(onPressed: () => setState(() => _openDock = _openDock == 'parts' ? null : 'parts'), child: const Text('Parts')),
                TextButton(onPressed: () => setState(() => _openDock = _openDock == 'anims' ? null : 'anims'), child: const Text('Animations')),
                TextButton(onPressed: () => setState(() => _openDock = _openDock == 'media' ? null : 'media'), child: const Text('BG/Audio')),
                TextButton(onPressed: () => setState(() => _openDock = _openDock == 'vfx' ? null : 'vfx'), child: const Text('Camera/VFX')),
                TextButton(onPressed: () => setState(() => _openDock = _openDock == 'folders' ? null : 'folders'), child: const Text('Folders')),
                TextButton(onPressed: () => setState(() => _autoClose = !_autoClose), child: Text(_autoClose ? 'Auto-Close: ON' : 'Auto-Close: OFF')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, VoidCallback onPressed) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: ActionChip(label: Text(label), onPressed: onPressed),
      );

  Widget _buildPartLayer(String part) {
    final t = _transforms[part] ?? PartTransform();
    if (!t.visible) return const SizedBox.shrink();
    final file = _partFiles[part];
    final isSelected = part == _selectedPart && !_hideBorder;
    final Widget content = (file != null && file.existsSync())
        ? Image.file(file, key: ValueKey('${part}_${file.path}'), fit: BoxFit.contain, gaplessPlayback: true)
        : (isSelected
            ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white10,
                  border: Border.all(color: Colors.lightBlueAccent, width: 1.5),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text('$part (${_pose.name})', style: const TextStyle(color: Colors.white70, fontSize: 12)),
              )
            : const SizedBox.shrink());

    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => setState(() => _selectedPart = part),
        onPanStart: (_) => setState(() => _selectedPart = part),
        onPanUpdate: (d) => setState(() {
          final tr = _transforms.putIfAbsent(part, () => PartTransform());
          tr.dx += d.delta.dx;
          tr.dy += d.delta.dy;
        }),
        child: Center(
          child: Transform.translate(
            offset: Offset(t.dx, t.dy),
            child: Transform.scale(
              scaleX: t.scaleX,
              scaleY: t.scaleY,
              child: Transform.rotate(
                angle: t.rotation,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: isSelected ? BoxDecoration(border: Border.all(color: Colors.lightBlueAccent, width: 1.8)) : null,
                  child: content,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
