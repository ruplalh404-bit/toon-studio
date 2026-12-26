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
import 'package:flutter/material.dart';

class ToonStudioLogo extends StatelessWidget {
  final double size;
  const ToonStudioLogo({super.key, this.size = 72});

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
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.35),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: CustomPaint(painter: _LogoPainter()),
    );
  }
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final framePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.06;

    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.18, h * 0.24, w * 0.64, h * 0.52),
      Radius.circular(w * 0.1),
    );
    canvas.drawRRect(rect, framePaint);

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
import 'package:path_provider/path_provider.dart';
import '../models/toon_models.dart';

class FolderManager {
  static Future<Directory> getRootBackupDir() async {
    final dir = await getApplicationDocumentsDirectory();
    final root = Directory('${dir.path}/ToonStudio_Workspace');
    if (!await root.exists()) await root.create(recursive: true);

    for (final folder in AppCategoryFolder.values) {
      final sub = Directory('${root.path}/${folder.path}');
      if (!await sub.exists()) await sub.create(recursive: true);
    }
    return root;
  }
}
import 'package:flutter/material.dart';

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
import 'package:flutter/material.dart';
import '../models/toon_models.dart';

class TransportBar extends StatelessWidget {
  final bool isPlaying;
  final VoidCallback onPrev, onPlay, onPause, onStop, onNext;
  final PreviewQuality quality;
  final ValueChanged<PreviewQuality> onQualityChanged;

  const TransportBar({
    super.key,
    required this.isPlaying,
    required this.onPrev,
    required this.onPlay,
    required this.onPause,
    required this.onStop,
    required this.onNext,
    required this.quality,
    required this.onQualityChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            IconButton(onPressed: onPrev, icon: const Icon(Icons.skip_previous)),
            IconButton(
              onPressed: isPlaying ? onPause : onPlay,
              icon: Icon(isPlaying ? Icons.pause : Icons.play_arrow),
            ),
            IconButton(onPressed: onStop, icon: const Icon(Icons.stop)),
            IconButton(onPressed: onNext, icon: const Icon(Icons.skip_next)),
          ],
        ),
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
import 'package:flutter/material.dart';

class AdjustToolbar extends StatelessWidget {
  final VoidCallback onAutoMatch, onScale, onStretch, onReset, onCancel, onReply, onApply;

  const AdjustToolbar({
    super.key,
    required this.onAutoMatch,
    required this.onScale,
    required this.onStretch,
    required this.onReset,
    required this.onCancel,
    required this.onReply,
    required this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    final items = [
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
        children: items
            .map((e) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ActionChip(label: Text(e.$1), onPressed: e.$2),
                ))
            .toList(),
      ),
    );
  }
}
import 'dart:io';
import 'package:flutter/material.dart';
import '../data/puppet_parts.dart';
import '../models/toon_models.dart';

class RigCanvas extends StatelessWidget {
  final GlobalKey boundaryKey;
  final RigPose5 activePose;
  final Map<String, File?> partFiles;
  final Map<String, PartTransform> transforms;
  final String selectedPart;
  final bool hideSelectionBorder;
  final ValueChanged<String> onSelectPart;
  final void Function(String part, Offset delta) onDragPart;

  const RigCanvas({
    super.key,
    required this.boundaryKey,
    required this.activePose,
    required this.partFiles,
    required this.transforms,
    required this.selectedPart,
    this.hideSelectionBorder = false,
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
              for (final part in kPuppetParts) _buildPartLayer(part),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPartLayer(String part) {
    final t = transforms[part] ?? PartTransform();
    if (!t.visible) return const SizedBox.shrink();

    final file = partFiles[part];
    final isSelected = part == selectedPart && !hideSelectionBorder;

    final Widget content = file != null && file.existsSync()
        ? Image.file(
            file,
            key: ValueKey('${part}_${file.path}'),
            fit: BoxFit.contain,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => _fallbackBox(part, isSelected),
          )
        : _fallbackBox(part, isSelected);

    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => onSelectPart(part),
        onPanStart: (_) => onSelectPart(part),
        onPanUpdate: (details) => onDragPart(part, details.delta),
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
                  child: content,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _fallbackBox(String part, bool isSelected) {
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
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../models/toon_models.dart';
import 'folder_manager.dart';

class RigExporter {
  static Future<File?> exportFlatPng({
    required GlobalKey boundaryKey,
    required String characterName,
    required RigPose5 pose,
    double pixelRatio = 3.0,
  }) async {
    final context = boundaryKey.currentContext;
    if (context == null) return null;

    final renderObject = context.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) return null;

    final ui.Image image = await renderObject.toImage(pixelRatio: pixelRatio);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) return null;

    final root = await FolderManager.getRootBackupDir();
    final targetDir = Directory(
      '${root.path}/${AppCategoryFolder.savedHumans.path}',
    );
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }

    final safeName = characterName.trim().isEmpty
        ? 'character'
        : characterName.trim().replaceAll(RegExp(r'[^\w\-]+'), '_');
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final outFile = File('${targetDir.path}/${safeName}_${pose.name}_$stamp.png');

    await outFile.writeAsBytes(byteData.buffer.asUint8List(), flush: true);
    return outFile;
  }
}
import 'dart:io';
import 'package:flutter/material.dart';
import '../data/puppet_parts.dart';
import '../models/toon_models.dart';
import '../services/folder_manager.dart';
import '../services/rig_exporter.dart';
import '../widgets/adjust_toolbar.dart';
import '../widgets/rig_canvas.dart';
import '../widgets/toon_logo.dart';
import '../widgets/transport_bar.dart';

class StudioHomeScreen extends StatefulWidget {
  const StudioHomeScreen({super.key});

  @override
  State<StudioHomeScreen> createState() => _StudioHomeScreenState();
}

class _StudioHomeScreenState extends State<StudioHomeScreen> {
  final GlobalKey _canvasKey = GlobalKey();
  RigPose5 _pose = RigPose5.front;
  PreviewQuality _quality = PreviewQuality.high;
  bool _playing = false;
  bool _autoCloseMenus = true;
  bool _hideBorderForExport = false;
  String? _openDock;
  String _selectedPart = 'head';

  final Map<String, File?> _partFiles = {
    for (final p in kPuppetParts) p: null,
  };

  final Map<String, PartTransform> _transforms = {
    for (final p in kPuppetParts) p: PartTransform(),
  };

  @override
  void initState() {
    super.initState();
    FolderManager.getRootBackupDir();
  }

  void _resetSelected() {
    setState(() => _transforms[_selectedPart] = PartTransform());
  }

  Future<void> _exportCharacter() async {
    setState(() => _hideBorderForExport = true);
    await Future.delayed(const Duration(milliseconds: 50));

    final saved = await RigExporter.exportFlatPng(
      boundaryKey: _canvasKey,
      characterName: 'Hero_1',
      pose: _pose,
      pixelRatio: _quality == PreviewQuality.ultra ? 4.0 : 2.5,
    );

    if (!mounted) return;
    setState(() => _hideBorderForExport = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved != null
              ? 'Saved: ${saved.path.split('/').last}'
              : 'Export failed',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = _transforms[_selectedPart]!;
    return Scaffold(
      appBar: AppBar(
        leading: const Padding(padding: EdgeInsets.all(6), child: ToonStudioLogo(size: 36)),
        title: const Text('Toon Studio'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save_alt),
            onPressed: _exportCharacter,
          ),
          IconButton(
            icon: const Icon(Icons.folder_copy),
            onPressed: () => setState(() => _openDock = _openDock == 'folders' ? null : 'folders'),
          ),
        ],
      ),
      body: Column(
        children: [
          TransportBar(
            isPlaying: _playing,
            onPrev: () => setState(() => _pose = RigPose5.values[(_pose.index - 1).clamp(0, 4)]),
            onPlay: () => setState(() => _playing = true),
            onPause: () => setState(() => _playing = false),
            onStop: () => setState(() => _playing = false),
            onNext: () => setState(() => _pose = RigPose5.values[(_pose.index + 1).clamp(0, 4)]),
            quality: _quality,
            onQualityChanged: (q) => setState(() => _quality = q),
          ),
          Expanded(
            flex: 5,
            child: RigCanvas(
              boundaryKey: _canvasKey,
              activePose: _pose,
              partFiles: _partFiles,
              transforms: _transforms,
              selectedPart: _selectedPart,
              hideSelectionBorder: _hideBorderForExport,
              onSelectPart: (p) => setState(() => _selectedPart = p),
              onDragPart: (part, delta) {
                setState(() {
                  final t = _transforms[part]!;
                  t.dx += delta.dx;
                  t.dy += delta.dy;
                });
              },
            ),
          ),
          AdjustToolbar(
            onAutoMatch: () => setState(() {
              current.scaleX = 1.0;
              current.scaleY = 1.0;
            }),
            onScale: () => setState(() {
              current.scaleX *= 1.1;
              current.scaleY *= 1.1;
            }),
            onStretch: () => setState(() => current.scaleY *= 1.15),
            onReset: _resetSelected,
            onReply: _resetSelected,
            onCancel: () => setState(() => _openDock = null),
            onApply: () {
              if (_autoCloseMenus) setState(() => _openDock = null);
            },
          ),
          if (_openDock == 'folders')
            SizedBox(
              height: 110,
              child: ListView(
                children: AppCategoryFolder.values
                    .map((f) => ListTile(dense: true, title: Text(f.path)))
                    .toList(),
              ),
            ),
          if (_openDock == 'parts')
            SizedBox(
              height: 90,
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
                              if (_autoCloseMenus) _openDock = null;
                            }),
                          ),
                        ))
                    .toList(),
              ),
            ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                TextButton(onPressed: () => setState(() => _openDock = 'parts'), child: const Text('Parts')),
                TextButton(onPressed: () => setState(() => _openDock = 'folders'), child: const Text('Folders')),
                TextButton(
                  onPressed: () => setState(() => _autoCloseMenus = !_autoCloseMenus),
                  child: Text(_autoCloseMenus ? 'Auto-Close: ON' : 'Auto-Close: OFF'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  },
}
