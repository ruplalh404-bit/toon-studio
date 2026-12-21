import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  runApp(const MyToonStudioApp());
}

enum CharacterView { front, side, back }

class SavedCharacter {
  final String id;
  String name;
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

  SavedCharacter({
    required this.id,
    required this.name,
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

  SavedCharacter copyWithId(String newId, {String? newName}) => SavedCharacter(
        id: newId,
        name: newName ?? name,
        headPath: headPath,
        eyesBlinkPath: eyesBlinkPath,
        mouthOpenPath: mouthOpenPath,
        mouthClosedPath: mouthClosedPath,
        bodyPath: bodyPath,
        armLPath: armLPath,
        armRPath: armRPath,
        legLPath: legLPath,
        legRPath: legRPath,
        carPath: carPath,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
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

  factory SavedCharacter.fromJson(Map<String, dynamic> json) => SavedCharacter(
        id: json['id']?.toString() ?? UniqueKey().toString(),
        name: json['name']?.toString() ?? 'Character',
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

class StageActor {
  final String instanceId;
  final SavedCharacter character;
  double x;
  double y;
  double scale;
  bool flipX;
  bool talking;
  bool carMode;
  CharacterView view;

  StageActor({
    required this.instanceId,
    required this.character,
    this.x = 0,
    this.y = 0,
    this.scale = 1.0,
    this.flipX = false,
    this.talking = true,
    this.carMode = false,
    this.view = CharacterView.front,
  });

  Map<String, dynamic> toJson() => {
        'instanceId': instanceId,
        'character': character.toJson(),
        'x': x,
        'y': y,
        'scale': scale,
        'flipX': flipX,
        'talking': talking,
        'carMode': carMode,
        'view': view.name,
      };

  factory StageActor.fromJson(Map<String, dynamic> json) {
    CharacterView view = CharacterView.front;
    final v = json['view']?.toString();
    if (v == 'side') view = CharacterView.side;
    if (v == 'back') view = CharacterView.back;

    return StageActor(
      instanceId: json['instanceId']?.toString() ?? UniqueKey().toString(),
      character: SavedCharacter.fromJson(
        (json['character'] as Map<String, dynamic>? ?? {}),
      ),
      x: (json['x'] as num?)?.toDouble() ?? 0,
      y: (json['y'] as num?)?.toDouble() ?? 0,
      scale: (json['scale'] as num?)?.toDouble() ?? 1.0,
      flipX: json['flipX'] == true,
      talking: json['talking'] != false,
      carMode: json['carMode'] == true,
      view: view,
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
      home: const StudioLibraryPage(),
    );
  }
}

class StudioLibraryPage extends StatefulWidget {
  const StudioLibraryPage({super.key});

  @override
  State<StudioLibraryPage> createState() => _StudioLibraryPageState();
}

class _StudioLibraryPageState extends State<StudioLibraryPage> {
  final ImagePicker _picker = ImagePicker();
  final List<SavedCharacter> _library = [
    SavedCharacter(id: 'base_1', name: 'Hero 1'),
  ];
  final List<StageActor> _stage = [];

  int _selectedStageIndex = 0;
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

  @override
  void initState() {
    super.initState();
    _loadStudioData();
    if (_stage.isEmpty) {
      _stage.add(StageActor(instanceId: 'init_1', character: _library.first));
    }
  }

  Future<File> _storageFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/my_toon_studio_db.json');
  }

  Future<void> _saveStudioData() async {
    final payload = {
      'bgIndex': _bgIndex,
      'bgImagePath': _bgImagePath,
      'library': _library.map((e) => e.toJson()).toList(),
      'stage': _stage.map((e) => e.toJson()).toList(),
    };
    final file = await _storageFile();
    await file.writeAsString(jsonEncode(payload));
    _toast('Library & Scene সেভ হয়েছে');
  }

  Future<void> _loadStudioData() async {
    final file = await _storageFile();
    if (!await file.exists()) return;
    try {
      final data = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final lib = (data['library'] as List<dynamic>? ?? [])
          .map((e) => SavedCharacter.fromJson(e as Map<String, dynamic>))
          .toList();
      final stg = (data['stage'] as List<dynamic>? ?? [])
          .map((e) => StageActor.fromJson(e as Map<String, dynamic>))
          .toList();

      if (!mounted) return;
      setState(() {
        _bgIndex = (data['bgIndex'] as int?) ?? 0;
        _bgImagePath = data['bgImagePath'] as String?;
        if (lib.isNotEmpty) {
          _library
            ..clear()
            ..addAll(lib);
        }
        if (stg.isNotEmpty) {
          _stage
            ..clear()
            ..addAll(stg.take(5));
          _selectedStageIndex = 0;
        }
      });
    } catch (_) {}
  }

  Future<String?> _pickPngFromGallery() async {
    final XFile? picked = await _picker.pickImage(source: ImageSource.gallery);
    return picked?.path;
  }

  Future<void> _openCharacterBuilder({SavedCharacter? existing}) async {
    final target = existing ??
        SavedCharacter(
          id: 'char_${DateTime.now().millisecondsSinceEpoch}',
          name: 'Character ${_library.length + 1}',
        );
    final nameCtrl = TextEditingController(text: target.name);

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            Future<void> pick(String part) async {
              final path = await _pickPngFromGallery();
              if (path == null) return;
              setSheet(() {
                switch (part) {
                  case 'head':
                    target.headPath = path;
                    break;
                  case 'eyes_blink':
                    target.eyesBlinkPath = path;
                    break;
                  case 'mouth_open':
                    target.mouthOpenPath = path;
                    break;
                  case 'mouth_closed':
                    target.mouthClosedPath = path;
                    break;
                  case 'body':
                    target.bodyPath = path;
                    break;
                  case 'arm_l':
                    target.armLPath = path;
                    break;
                  case 'arm_r':
                    target.armRPath = path;
                    break;
                  case 'leg_l':
                    target.legLPath = path;
                    break;
                  case 'leg_r':
                    target.legRPath = path;
                    break;
                  case 'car':
                    target.carPath = path;
                    break;
                }
              });
            }

            Widget partTile(String title, String key, String? p) => ListTile(
                  dense: true,
                  title: Text(title),
                  subtitle: Text(
                    p == null ? 'Default shape' : p.split('/').last,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.photo_library),
                  onTap: () => pick(key),
                );

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: 14,
                  right: 14,
                  top: 14,
                  bottom: MediaQuery.of(ctx).viewInsets.bottom + 14,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Save Character to Library',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Character Name',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      partTile('Head (head.png)', 'head', target.headPath),
                      partTile('Eyes Blink (eyes_blink.png)', 'eyes_blink', target.eyesBlinkPath),
                      partTile('Mouth Open (mouth_open.png)', 'mouth_open', target.mouthOpenPath),
                      partTile('Mouth Closed (mouth_closed.png)', 'mouth_closed', target.mouthClosedPath),
                      partTile('Body (body.png)', 'body', target.bodyPath),
                      partTile('Left Arm (arm_l.png)', 'arm_l', target.armLPath),
                      partTile('Right Arm (arm_r.png)', 'arm_r', target.armRPath),
                      partTile('Left Leg (leg_l.png)', 'leg_l', target.legLPath),
                      partTile('Right Leg (leg_r.png)', 'leg_r', target.legRPath),
                      partTile('Car/Bike (car.png)', 'car', target.carPath),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () async {
                            target.name = nameCtrl.text.trim().isEmpty
                                ? 'Character'
                                : nameCtrl.text.trim();
                            setState(() {
                              final idx = _library.indexWhere((e) => e.id == target.id);
                              if (idx >= 0) {
                                _library[idx] = target;
                              } else {
                                _library.add(target);
                              }
                            });
                            await _saveStudioData();
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                          icon: const Icon(Icons.save),
                          label: const Text('Save Character'),
                        ),
                      ),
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

  void _addCharacterToStage(SavedCharacter char) {
    if (_stage.length >= 5) {
      _toast('Stage-এ সর্বোচ্চ ৫টা ক্যারেক্টার রাখা যাবে');
      return;
    }
    setState(() {
      _stage.add(
        StageActor(
          instanceId: 'act_${DateTime.now().millisecondsSinceEpoch}',
          character: char.copyWithId(char.id),
          x: (_stage.length - 1) * 24.0,
        ),
      );
      _selectedStageIndex = _stage.length - 1;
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
        for (final actor in _stage) {
          if (actor.carMode) {
            actor.x += actor.flipX ? -4.0 : 4.0;
            if (actor.x > 130) actor.x = -130;
            if (actor.x < -130) actor.x = 130;
          }
        }
      });
    });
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
    final active = _stage.isNotEmpty
        ? _stage[_selectedStageIndex.clamp(0, _stage.length - 1)]
        : null;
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
            onPressed: () => _openCharacterBuilder(),
            icon: const Icon(Icons.person_add_alt_1),
            tooltip: 'New Character',
          ),
          IconButton(
            onPressed: () async {
              final p = await _pickPngFromGallery();
              if (p != null) setState(() => _bgImagePath = p);
            },
            icon: const Icon(Icons.image),
            tooltip: 'BG PNG',
          ),
          IconButton(
            onPressed: () => setState(() => _bgIndex = (_bgIndex + 1) % _bgColors.length),
            icon: const Icon(Icons.wallpaper),
            tooltip: 'BG Color',
          ),
          IconButton(
            onPressed: _saveStudioData,
            icon: const Icon(Icons.save),
            tooltip: 'Save All',
          ),
        ],
      ),
      body: Column(
        children: [
          // Saved Character Library Strip
          SizedBox(
            height: 46,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              itemCount: _library.length,
              itemBuilder: (ctx, i) {
                final c = _library[i];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ActionChip(
                    avatar: const Icon(Icons.add, size: 16),
                    label: Text(c.name),
                    onPressed: () => _addCharacterToStage(c),
                    onLongPress: () => _openCharacterBuilder(existing: c),
                  ),
                );
              },
            ),
          ),

          // Animation Stage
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
                  for (int i = 0; i < _stage.length; i++)
                    _buildActor(_stage[i], i, legAngle, armAngle, bodyBob, isBlinking),
                ],
              ),
            ),
          ),

          if (active != null) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Text(active.character.name),
                  Expanded(
                    child: Slider(
                      value: active.scale,
                      min: 0.5,
                      max: 1.5,
                      onChanged: (v) => setState(() => active.scale = v),
                    ),
                  ),
                  Text('${(active.scale * 100).round()}%'),
                ],
              ),
            ),
            Wrap(
              spacing: 6,
              children: [
                OutlinedButton(
                  onPressed: () => _openCharacterBuilder(existing: active.character),
                  child: const Text('Edit Parts'),
                ),
                FilterChip(
                  selected: active.talking,
                  label: const Text('Lip-Sync'),
                  onSelected: (v) => setState(() => active.talking = v),
                ),
                FilterChip(
                  selected: active.carMode,
                  label: const Text('Car'),
                  onSelected: (v) => setState(() => active.carMode = v),
                ),
                OutlinedButton(
                  onPressed: () => setState(() => active.flipX = !active.flipX),
                  child: const Text('Flip'),
                ),
              ],
            ),
          ],

          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _togglePlay,
                icon: Icon(_isPlaying ? Icons.pause : Icons.play_arrow),
                label: Text(_isPlaying ? 'Pause Animation' : 'Play Animation'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActor(
    StageActor actor,
    int index,
    double legAngle,
    double armAngle,
    double bodyBob,
    bool isBlinking,
  ) {
    final c = actor.character;
    final isMouthOpen = _isPlaying &&
        actor.talking &&
        (actor.view != CharacterView.back) &&
        (_tick % 4 < 2);

    return Positioned(
      left: 110 + actor.x,
      top: 85 + actor.y,
      child: GestureDetector(
        onTap: () => setState(() => _selectedStageIndex = index),
        onPanUpdate: (d) {
          setState(() {
            _selectedStageIndex = index;
            actor.x += d.delta.dx;
            actor.y += d.delta.dy;
          });
        },
        child: Transform.scale(
          scale: actor.scale,
          child: Transform.flip(
            flipX: actor.flipX,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                Transform.translate(
                  offset: Offset(0, bodyBob - (actor.carMode ? 24 : 0)),
                  child: SizedBox(
                    width: 165,
                    height: 225,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned(
                    
