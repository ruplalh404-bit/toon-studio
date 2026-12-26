import 'package:flutter/material.dart';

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

class CustomKeyframe {
  final double timeSec;
  final Offset position;
  final double scale;
  final double rotation;
  final String expression;

  const CustomKeyframe({
    required this.timeSec,
    required this.position,
    this.scale = 1.0,
    this.rotation = 0.0,
    this.expression = 'idle',
  });
}

class CustomAnimationClip {
  final String name;
  final Offset pathStart;
  final Offset pathEnd;
  final List<CustomKeyframe> keyframes;

  const CustomAnimationClip({
    required this.name,
    this.pathStart = Offset.zero,
    this.pathEnd = Offset.zero,
    this.keyframes = const [],
  });
}
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'toon_models_and_parts.dart';

class ToonStorageService {
  static Future<Directory> getRootDir() async {
    final base = await getApplicationDocumentsDirectory();
    final root = Directory('${base.path}/ToonStudio_Workspace');
    if (!await root.exists()) {
      await root.create(recursive: true);
    }
    for (final folder in AppCategoryFolder.values) {
      final sub = Directory('${root.path}/${folder.path}');
      if (!await sub.exists()) {
        await sub.create(recursive: true);
      }
    }
    return root;
  }

  static Future<File?> exportFlatPng({
    required GlobalKey boundaryKey,
    required String characterName,
    required RigPose5 pose,
    double pixelRatio = 3.0,
  }) async {
    final ctx = boundaryKey.currentContext;
    if (ctx == null) return null;

    final obj = ctx.findRenderObject();
    if (obj is! RenderRepaintBoundary) return null;

    final ui.Image img = await obj.toImage(pixelRatio: pixelRatio);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) return null;

    final root = await getRootDir();
    final outDir = Directory(
      '${root.path}/${AppCategoryFolder.savedHumans.path}',
    );
    if (!await outDir.exists()) {
      await outDir.create(recursive: true);
    }

    final safeName = characterName.trim().isEmpty
        ? 'character'
        : characterName.trim().replaceAll(RegExp(r'[^\w\-]+'), '_');
    final file = File(
      '${outDir.path}/${safeName}_${pose.name}_${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
    return file;
  }
}
import 'package:flutter/material.dart';

class ToonStudioLogo extends StatelessWidget {
  final double size;
  const ToonStudioLogo({super.key, this.size = 40});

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
import 'dart:io';
import 'package:flutter/material.dart';
import 'toon_models_and_parts.dart';

class ToonRigCanvas extends StatelessWidget {
  final GlobalKey boundaryKey;
  final RigPose5 activePose;
  final Map<String, File?> partFiles;
  final Map<String, PartTransform> transforms;
  final String selectedPart;
  final bool hideBorder;
  final ValueChanged<String> onSelectPart;
  final void Function(String part, Offset delta) onDragPart;

  const ToonRigCanvas({
    super.key,
    required this.boundaryKey,
    required this.activePose,
    required this.partFiles,
    required this.transforms,
    required this.selectedPart,
    this.hideBorder = false,
    required this.onSelectPart,
    required this.onDragPart,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF14131A),
      alignment: Alignment.center,
      child: RepaintBoundary(
        key: boundaryKey,
        child: SizedBox(
          width: 360,
          height: 360,
          child: Stack(
            alignment: Alignment.center,
            children: [
              for (final part in kPuppetParts) _layer(part),
            ],
          ),
        ),
      ),
    );
  }

  Widget _layer(String part) {
    final t = transforms[part] ?? PartTransform();
    if (!t.visible) return const SizedBox.shrink();

    final file = partFiles[part];
    final isSelected = part == selectedPart && !hideBorder;

    final Widget child = (file != null && file.existsSync())
        ? Image.file(
            file,
            key: ValueKey('${part}_${file.path}'),
            fit: BoxFit.contain,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => _placeholder(part, isSelected),
          )
        : _placeholder(part, isSelected);

    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => onSelectPart(part),
        onPanStart: (_) => onSelectPart(part),
        onPanUpdate: (d) => onDragPart(part, d.delta),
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
                  decoration: isSelected
                      ? BoxDecoration(
                          border: Border.all(
                            color: Colors.lightBlueAccent,
                            width: 1.8,
                          ),
                        )
                      : null,
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _placeholder(String part, bool isSelected) {
    if (!isSelected) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white10,
        border: Border.all(color: Colors.lightBlueAccent, width: 1.5),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '$part (${activePose.name})',
        style: const TextStyle(color: Colors.white70, fontSize: 12),
      ),
    );
  }
}
import 'package:flutter/material.dart';
import 'toon_models_and_parts.dart';

class ToonTransportBar extends StatelessWidget {
  final bool isPlaying;
  final RigPose5 pose;
  final PreviewQuality quality;
  final VoidCallback onPrev, onPlay, onPause, onStop, onNext;
  final ValueChanged<PreviewQuality> onQualityChanged;

  const ToonTransportBar({
    super.key,
    required this.isPlaying,
    required this.pose,
    required this.quality,
    required this.onPrev,
    required this.onPlay,
    required this.onPause,
    required this.onStop,
    required this.onNext,
    required this.onQualityChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(onPressed: onPrev, icon: const Icon(Icons.skip_previous)),
        IconButton(
          onPressed: isPlaying ? onPause : onPlay,
          icon: Icon(isPlaying ? Icons.pause : Icons.play_arrow),
        ),
        IconButton(onPressed: onStop, icon: const Icon(Icons.stop)),
        IconButton(onPressed: onNext, icon: const Icon(Icons.skip_next)),
        const SizedBox(width: 4),
        Text(pose.name, style: const TextStyle(fontSize: 12)),
        const Spacer(),
        DropdownButton<PreviewQuality>(
          value: quality,
          onChanged: (v) => v != null ? onQualityChanged(v) : null,
          items: PreviewQuality.values
              .map((q) => DropdownMenuItem(value: q, child: Text(q.name.toUpperCase())))
              .toList(),
        ),
      ],
    );
  }
}

class ToonAdjustToolbar extends StatelessWidget {
  final VoidCallback onAutoMatch, onScale, onStretch, onReset, onReply, onCancel, onApply;

  const ToonAdjustToolbar({
    super.key,
    required this.onAutoMatch,
    required this.onScale,
    required this.onStretch,
    required this.onReset,
    required this.onReply,
    required this.onCancel,
    required this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    final actions = [
      ('Auto Match', onAutoMatch),
      ('Scale', onScale),
      ('Stretch', onStretch),
      ('Reset', onReset),
      ('Reply', onReply),
      ('Cancel', onCancel),
      ('Apply', onApply),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: actions
            .map((a) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ActionChip(label: Text(a.$1), onPressed: a.$2),
                ))
            .toList(),
      ),
    );
  }
}
import 'dart:io';
import 'package:flutter/material.dart';
import 'toon_logo_widget.dart';
import 'toon_models_and_parts.dart';
import 'toon_rig_canvas.dart';
import 'toon_storage_service.dart';
import 'toon_toolbars.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ToonStudioApp());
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
  String? _openDock;
  String _selectedPart = 'head';

  final Map<String, File?> _partFiles = {
    for (final p in kPuppetParts) p: null,
  };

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
    ToonStorageService.getRootDir();
  }

  PartTransform get _current =>
      _transforms.putIfAbsent(_selectedPart, () => PartTransform());

  Future<void> _exportPng() async {
    setState(() => _hideBorder = true);
    await Future.delayed(const Duration(milliseconds: 50));

    final file = await ToonStorageService.exportFlatPng(
      boundaryKey: _canvasKey,
      characterName: 'Hero_1',
      pose: _pose,
      pixelRatio: _quality == PreviewQuality.ultra ? 4.0 : 2.5,
    );

    if (!mounted) return;
    setState(() => _hideBorder = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          file != null
              ? 'Saved: ${file.path.split('/').last}'
              : 'Export failed',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const Padding(
          padding: EdgeInsets.all(6),
          child: ToonStudioLogo(size: 36),
        ),
        title: const Text('Toon Studio'),
        actions: [
          IconButton(icon: const Icon(Icons.save_alt), onPressed: _exportPng),
          IconButton(
            icon: const Icon(Icons.folder_copy),
            onPressed: () =>
                setState(() => _openDock = _openDock == 'folders' ? null : 'folders'),
          ),
        ],
      ),
      body: Column(
        children: [
          ToonTransportBar(
            isPlaying: _playing,
            pose: _pose,
            quality: _quality,
            onPrev: () => setState(
              () => _pose = RigPose5.values[(_pose.index - 1).clamp(0, 4)],
            ),
            onPlay: () => setState(() => _playing = true),
            onPause: () => setState(() => _playing = false),
            onStop: () => setState(() => _playing = false),
            onNext: () => setState(
              () => _pose = RigPose5.values[(_pose.index + 1).clamp(0, 4)],
            ),
            onQualityChanged: (q) => setState(() => _quality = q),
          ),
          Expanded(
            flex: 5,
            child: ToonRigCanvas(
              boundaryKey: _canvasKey,
              activePose: _pose,
              partFiles: _partFiles,
              transforms: _transforms,
              selectedPart: _selectedPart,
              hideBorder: _hideBorder,
              onSelectPart: (p) => setState(() => _selectedPart = p),
              onDragPart: (part, delta) {
                setState(() {
                  final t = _transforms.putIfAbsent(part, () => PartTransform());
                  t.dx += delta.dx;
                  t.dy += delta.dy;
                });
              },
            ),
          ),
          ToonAdjustToolbar(
            onAutoMatch: () => setState(() {
              _current.scaleX = 1.0;
              _current.scaleY = 1.0;
              _current.rotation = 0.0;
            }),
            onScale: () => setState(() {
              _current.scaleX *= 1.1;
              _current.scaleY *= 1.1;
            }),
            onStretch: () => setState(() => _current.scaleY *= 1.15),
            onReset: () => setState(() => _transforms[_selectedPart] = PartTransform()),
            onReply: () => setState(() {
              _transforms[_selectedPart] =
                  (_backupTransforms[_selectedPart] ?? PartTransform()).copy();
            }),
            onCancel: () => setState(() => _openDock = null),
            onApply: () {
              _backupTransforms[_selectedPart] = _current.copy();
              if (_autoClose) setState(() => _openDock = null);
            },
          ),
          if (_openDock == 'folders')
            SizedBox(
              height: 115,
              child: ListView(
                children: AppCategoryFolder.values
                    .map((f) => ListTile(dense: true, title: Text(f.path)))
                    .toList(),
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
                children: _clips
                    .map((c) => Padding(
                          padding: const EdgeInsets.all(6),
                          child: ActionChip(
                            label: Text(c.name),
                            onPressed: () {
                              setState(() {
                                _playing = true;
                                if (_autoClose) _openDock = null;
                              });
                            },
                          ),
                        ))
                    .toList(),
              ),
            ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                TextButton(
                  onPressed: () =>
                      setState(() => _openDock = _openDock == 'parts' ? null : 'parts'),
                  child: const Text('Parts'),
                ),
                TextButton(
                  onPressed: () =>
                      setState(() => _openDock = _openDock == 'anims' ? null : 'anims'),
                  child: const Text('Animations'),
                ),
                TextButton(
                  onPressed: () =>
                      setState(() => _openDock = _openDock == 'folders' ? null : 'folders'),
                  child: const Text('Folders'),
                ),
                TextButton(
                  onPressed: () => setState(() => _autoClose = !_autoClose),
                  child: Text(_autoClose ? 'Auto-Close: ON' : 'Auto-Close: OFF'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

