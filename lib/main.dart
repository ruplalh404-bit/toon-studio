import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  runApp(const MyToonStudioApp());
}

enum CharacterView { front, side, back }

class CharacterSlot {
  final String id;
  String name;
  double x;
  double y;
  double scale;
  bool flipX;
  bool talking;
  bool carMode;
  CharacterView view;

  // Custom PNG file paths picked from phone storage
  String? headPath;
  String? eyesBlinkPath;
  String? mouthOpenPath;
  String? mouthClosedPath;
  String? bodyPath;
  String? armLPath;
  String? armRPath;
  String? legLPath;
  String? legRPath;
  String? carPath;

  CharacterSlot({
    required this.id,
    required this.name,
    this.x = 0,
    this.y = 0,
    this.scale = 1.0,
    this.flipX = false,
    this.talking = true,
    this.carMode = false,
    this.view = CharacterView.front,
    this.headPath,
    this.eyesBlinkPath,
    this.mouthOpenPath,
    this.mouthClosedPath,
    this.bodyPath,
    this.armLPath,
    this.armRPath,
    this.legLPath,
    this.legRPath,
    this.carPath,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'x': x,
        'y': y,
        'scale': scale,
        'flipX': flipX,
        'talking': talking,
        'carMode': carMode,
        'view': view.name,
        'headPath': headPath,
        'eyesBlinkPath': eyesBlinkPath,
        'mouthOpenPath': mouthOpenPath,
        'mouthClosedPath': mouthClosedPath,
        'bodyPath': bodyPath,
        'armLPath': armLPath,
        'armRPath': armRPath,
        'legLPath': legLPath,
        'legRPath': legRPath,
        'carPath': carPath,
      };

  factory CharacterSlot.fromJson(Map<String, dynamic> json) {
    CharacterView parsedView = CharacterView.front;
    final v = json['view']?.toString();
    if (v == 'side') parsedView = CharacterView.side;
    if (v == 'back') parsedView = CharacterView.back;

    return CharacterSlot(
      id: json['id']?.toString() ?? UniqueKey().toString(),
      name: json['name']?.toString() ?? 'Char',
      x: (json['x'] as num?)?.toDouble() ?? 0,
      y: (json['y'] as num?)?.toDouble() ?? 0,
      scale: (json['scale'] as num?)?.toDouble() ?? 1.0,
      flipX: json['flipX'] == true,
      talking: json['talking'] != false,
      carMode: json['carMode'] == true,
      view: parsedView,
      headPath: json['headPath'] as String?,
      eyesBlinkPath: json['eyesBlinkPath'] as String?,
      mouthOpenPath: json['mouthOpenPath'] as String?,
      mouthClosedPath: json['mouthClosedPath'] as String?,
      bodyPath: json['bodyPath'] as String?,
      armLPath: json['armLPath'] as String?,
      armRPath: json['armRPath'] as String?,
      legLPath: json['legLPath'] as String?,
      legRPath: json['legRPath'] as String?,
      carPath: json['carPath'] as String?,
    );
  }
}

class MyToonStudioApp extends StatelessWidget {
  const MyToonStudioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'My Toon Studio',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const StudioMultiPage(),
    );
  }
}

class StudioMultiPage extends StatefulWidget {
  const StudioMultiPage({super.key});

  @override
  State<StudioMultiPage> createState() => _StudioMultiPageState();
}

class _StudioMultiPageState extends State<StudioMultiPage> {
  final List<CharacterSlot> _characters = [
    CharacterSlot(id: 'c1', name: 'Char 1', x: 0, y: 0),
  ];
  int _selectedIndex = 0;
  int _bgIndex = 0;
  String? _bgImagePath;
  bool _isPlaying = false;
  int _tick = 0;
  Timer? _timer;

  static const List<Color> _bgColors = [
    Color(0xFFF3EFEA),
    Color(0xFF1E293B),
    Color(0xFF0F766E),
    Color(0xFF7C2D12),
  ];

  CharacterSlot get _active => _characters[_selectedIndex];

  void _addCharacter() {
    if (_characters.length >= 5) {
      _toast('একসাথে সর্বোচ্চ ৫টা ক্যারেক্টার রাখা যাবে।');
      return;
    }
    final nextNum = _characters.length + 1;
    setState(() {
      _characters.add(
        CharacterSlot(
          id: 'c_${DateTime.now().millisecondsSinceEpoch}',
          name: 'Char $nextNum',
          x: (nextNum - 2) * 35.0,
          y: 0,
        ),
      );
      _selectedIndex = _characters.length - 1;
    });
  }

  void _togglePlay() {
    if (_isPlaying) {
      _timer?.cancel();
      setState(() => _isPlaying = false);
      return;
    }
    setState(() => _isPlaying = true);
    _timer = Timer.periodic(const Duration(milliseconds: 90), (_) {
      setState(() {
        _tick++;
        for (final c in _characters) {
          if (c.carMode) {
            c.x += c.flipX ? -4.0 : 4.0;
            if (c.x > 130) c.x = -130;
            if (c.x < -130) c.x = 130;
          }
        }
      });
    });
  }

  Future<String?> _pickPng() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['png'],
    );
    return result?.files.single.path;
  }

  Future<void> _pickBackgroundImage() async {
    final path = await _pickPng();
    if (path != null) {
      setState(() => _bgImagePath = path);
    }
  }

  Future<void> _openPartsSheet() async {
    final c = _active;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            Future<void> assign(String key) async {
              final path = await _pickPng();
              if (path == null) return;
              setState(() {
                switch (key) {
                  case 'head':
                    c.headPath = path;
                    break;
                  case 'eyes_blink':
                    c.eyesBlinkPath = path;
                    break;
                  case 'mouth_open':
                    c.mouthOpenPath = path;
                    break;
                  case 'mouth_closed':
                    c.mouthClosedPath = path;
                    break;
                  case 'body':
                    c.bodyPath = path;
                    break;
                  case 'arm_l':
                    c.armLPath = path;
                    break;
                  case 'arm_r':
                    c.armRPath = path;
                    break;
                  case 'leg_l':
                    c.legLPath = path;
                    break;
                  case 'leg_r':
                    c.legRPath = path;
                    break;
                  case 'car':
                    c.carPath = path;
                    break;
                }
              });
              setSheet(() {});
            }

            Widget row(String label, String key, String? current) {
              return ListTile(
                dense: true,
                title: Text(label),
                subtitle: Text(
                  current == null ? 'Fallback shape' : current.split('/').last,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.upload_file),
                onTap: () => assign(key),
              );
            }

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${c.name} — PNG Parts Upload',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      row('Head (head.png)', 'head', c.headPath),
                      row('Eyes Blink (eyes_blink.png)', 'eyes_blink', c.eyesBlinkPath),
                      row('Mouth Open (mouth_open.png)', 'mouth_open', c.mouthOpenPath),
                      row('Mouth Closed (mouth_closed.png)', 'mouth_closed', c.mouthClosedPath),
                      row('Body (body.png)', 'body', c.bodyPath),
                      row('Left Arm (arm_l.png)', 'arm_l', c.armLPath),
                      row('Right Arm (arm_r.png)', 'arm_r', c.armRPath),
                      row('Left Leg (leg_l.png)', 'leg_l', c.legLPath),
                      row('Right Leg (leg_r.png)', 'leg_r', c.legRPath),
                      row('Car/Vehicle (car.png)', 'car', c.carPath),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<File> _sceneFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/my_toon_scene.json');
  }

  Future<void> _saveScene() async {
    final payload = {
      'bgIndex': _bgIndex,
      'bgImagePath': _bgImagePath,
      'characters': _characters.map((e) => e.toJson()).toList(),
    };
    final file = await _sceneFile();
    await file.writeAsString(jsonEncode(payload));
    _toast('Scene saved: ${file.path}');
  }

  Future<void> _loadScene() async {
    final file = await _sceneFile();
    if (!await file.exists()) {
      _toast('কোনো সেভ করা Scene পাওয়া যায়নি।');
      return;
    }
    final data = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    final list = (data['characters'] as List<dynamic>? ?? [])
        .map((e) => CharacterSlot.fromJson(e as Map<String, dynamic>))
        .toList();
    if (list.isEmpty) return;

    setState(() {
      _bgIndex = (data['bgIndex'] as int?) ?? 0;
      _bgImagePath = data['bgImagePath'] as String?;
      _characters
        ..clear()
        ..addAll(list.take(5));
      _selectedIndex = 0;
    });
    _toast('Scene loaded!');
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _active;
    final walkPhase = _isPlaying ? _tick * 0.35 : 0.0;
    final legAngle = math.sin(walkPhase) * 0.45;
    final armAngle = -math.sin(walkPhase) * 0.35;
    final bodyBob = _isPlaying ? math.sin(walkPhase * 2).abs() * -8.0 : 0.0;
    final isBlinking = _isPlaying && (_tick % 28 == 0 || _tick % 28 == 1);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Toon Studio'),
        actions: [
          IconButton(
            onPressed: _addCharacter,
            icon: const Icon(Icons.person_add),
            tooltip: 'Add Character',
          ),
          IconButton(
            onPressed: _pickBackgroundImage,
            icon: const Icon(Icons.image),
            tooltip: 'BG PNG',
          ),
          IconButton(
            onPressed: () =>
                setState(() => _bgIndex = (_bgIndex + 1) % _bgColors.length),
            icon: const Icon(Icons.wallpaper),
            tooltip: 'BG Color',
          ),
          IconButton(
            onPressed: _saveScene,
            icon: const Icon(Icons.save),
            tooltip: 'Save JSON',
          ),
          IconButton(
            onPressed: _loadScene,
            icon: const Icon(Icons.folder_open),
            tooltip: 'Load JSON',
          ),
        ],
      ),
      body: Column(
        children: [
          // Character Tabs (up to 5)
          SizedBox(
            height: 40,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              itemCount: _characters.length,
              itemBuilder: (ctx, i) {
                final selected = i == _selectedIndex;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(_characters[i].name),
                    selected: selected,
                    onSelected: (_) => setState(() => _selectedIndex = i),
                  ),
                );
              },
            ),
          ),

          // Stage
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _bgColors[_bgIndex],
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.black12),
                image: _bgImagePath != null && File(_bgImagePath!).existsSync()
                    ? DecorationImage(
                        image: FileImage(File(_bgImagePath!)),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              child: Stack(
                children: [
                  for (int i = 0; i < _characters.length; i++)
                    _buildCharacterWidget(
                      slot: _characters[i],
                      index: i,
                      legAngle: legAngle,
                      armAngle: armAngle,
                      bodyBob: bodyBob,
                      isBlinking: isBlinking,
                    ),
                ],
              ),
            ),
          ),

          // Size Slider
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const Text('Size'),
                Expanded(
                  child: Slider(
                    value: c.scale,
                    min: 0.5,
                    max: 1.5,
                    onChanged: (v) => setState(() => c.scale = v),
                  ),
                ),
                Text('${(c.scale * 100).round()}%'),
              ],
            ),
          ),

          // Controls
          Wrap(
            spacing: 6,
            runSpacing: 4,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _openPartsSheet,
                icon: const Icon(Icons.upload_file),
                label: const Text('Upload PNGs'),
              ),
              FilterChip(
                selected: c.talking,
                label: const Text('Lip-Sync'),
                onSelected: (v) => setState(() => c.talking = v),
              ),
              FilterChip(
                selected: c.carMode,
                label: const Text('Car'),
                onSelected: (v) => setState(() => c.carMode = v),
              ),
              OutlinedButton(
                onPressed: () => setState(() => c.flipX = !c.flipX),
                child: const Text('Flip'),
              ),
            ],
          ),

          const SizedBox(height: 6),

          // Play / Pause + 4K Note
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: _togglePlay,
                    icon: Icon(_isPlaying ? Icons.pause : Icons.play_arrow),
                    label: Text(_isPlaying ? 'Pause' : 'Play'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _toast(
                      'Scene JSON সেভ হয়; 4K MP4-এর জন্য পরের ধাপে FFmpeg লাগবে।',
                    ),
                    child: const Text('4K Info'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCharacterWidget({
    required CharacterSlot slot,
    required int index,
    required double legAngle,
    required double armAngle,
    required double bodyBob,
    required bool isBlinking,
  }) {
    final isMouthOpen = _isPlaying &&
        slot.talking &&
        (slot.view != CharacterView.back) &&
        (_tick % 4 < 2);

    return Positioned(
      left: 120 + slot.x,
      top: 90 + slot.y,
      child: GestureDetector(
        onTap: () => setState(() => _selectedIndex = index),
        onPanUpdate: (details) {
          setState(() {
            _selectedIndex = index;
            slot.x += details.delta.dx;
            slot.y += details.delta.dy;
          });
        },
        child: Transform.scale(
          scale: slot.scale,
          child: Transform.flip(
            flipX: slot.flipX,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                Transform.translate(
                  offset: Offset(0, bodyBob - (slot.carMode ? 24 : 0)),
                  child: SizedBox(
                    width: 170,
                    height: 230,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned(
                          top: 84,
                          left: 26,
                          child: Transform.rotate(
                            angle: -armAngle,
                            alignment: Alignment.topCenter,
                            child: _FileOrBox(
                              path: slot.armLPath,
                              w: 24,
                              h: 66,
                              color: Colors.deepPurple,
                              label: 'L',
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 12,
                          left: 52,
                          child: Transform.rotate(
                            angle: legAngle,
                            alignment: Alignment.topCenter,
                            child: _FileOrBox(
                              path: slot.legLPath,
                              w: 26,
                              h: 72,
                              color: Colors.blueGrey.shade700,
                              label: 'L',
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 12,
                          right: 52,
                          child: Transform.rotate(
                            angle: -legAngle,
                            alignment: Alignment.topCenter,
                            child: _FileOrBox(
                              path: slot.legRPath,
                              w: 26,
                              h: 72,
                              color: Colors.blueGrey.shade900,
                              label: 'R',
                            ),
                          ),
                        ),
                        Positioned(
                          top: 76,
                          child: _FileOrBox(
                            path: slot.bodyPath,
                            w: 84,
                            h: 84,
                            color: Colors.deepPurple,
                            label: slot.name,
                          ),
                        ),
                        Positioned(
                          top: 84,
                          right: 26,
                          child: Transform.rotate(
                            angle: armAngle,
                            alignment: Alignment.topCenter,
                            child: _FileOrBox(
                              path: slot.armRPath,
                              w: 24,
                              h: 66,
                      
