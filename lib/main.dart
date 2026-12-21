import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  runApp(const MyToonStudioApp());
}

class MyToonStudioApp extends StatelessWidget {
  const MyToonStudioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'My Toon Studio',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0C1214),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00A896),
          brightness: Brightness.dark,
        ),
      ),
      home: const ProjectsScreen(),
    );
  }
}

class StudioLayer {
  String id;
  String name;
  String kind;
  String? imagePath;
  double x;
  double y;
  double scale;
  double rotation;
  double opacity;
  bool flipX;
  bool visible;

  StudioLayer({
    required this.id,
    required this.name,
    required this.kind,
    this.imagePath,
    this.x = 0,
    this.y = 0,
    this.scale = 1.0,
    this.rotation = 0,
    this.opacity = 1.0,
    this.flipX = false,
    this.visible = true,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'kind': kind,
        'imagePath': imagePath,
        'x': x,
        'y': y,
        'scale': scale,
        'rotation': rotation,
        'opacity': opacity,
        'flipX': flipX,
        'visible': visible,
      };

  factory StudioLayer.fromJson(Map<String, dynamic> j) => StudioLayer(
        id: j['id'] ?? '',
        name: j['name'] ?? 'Layer',
        kind: j['kind'] ?? 'character',
        imagePath: j['imagePath'],
        x: (j['x'] ?? 0).toDouble(),
        y: (j['y'] ?? 0).toDouble(),
        scale: (j['scale'] ?? 1).toDouble(),
        rotation: (j['rotation'] ?? 0).toDouble(),
        opacity: (j['opacity'] ?? 1).toDouble(),
        flipX: j['flipX'] ?? false,
        visible: j['visible'] ?? true,
      );
}

class StudioScene {
  String id;
  String name;
  List<StudioLayer> layers;
  double brightness;
  double contrast;
  double saturation;

  StudioScene({
    required this.id,
    required this.name,
    List<StudioLayer>? layers,
    this.brightness = 0.0,
    this.contrast = 1.0,
    this.saturation = 1.0,
  }) : layers = layers ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'layers': layers.map((e) => e.toJson()).toList(),
        'brightness': brightness,
        'contrast': contrast,
        'saturation': saturation,
      };

  factory StudioScene.fromJson(Map<String, dynamic> j) => StudioScene(
        id: j['id'] ?? '',
        name: j['name'] ?? 'Scene 1',
        layers: (j['layers'] as List? ?? [])
            .map((e) => StudioLayer.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        brightness: (j['brightness'] ?? 0).toDouble(),
        contrast: (j['contrast'] ?? 1).toDouble(),
        saturation: (j['saturation'] ?? 1).toDouble(),
      );
}

class StudioProject {
  String id;
  String name;
  DateTime createdAt;
  DateTime updatedAt;
  String aspectRatio;
  int fps;
  List<StudioScene> scenes;

  StudioProject({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.aspectRatio = '16:9',
    this.fps = 24,
    List<StudioScene>? scenes,
  }) : scenes = scenes ?? [StudioScene(id: 's1', name: 'Scene 1')];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'aspectRatio': aspectRatio,
        'fps': fps,
        'scenes': scenes.map((e) => e.toJson()).toList(),
      };

  factory StudioProject.fromJson(Map<String, dynamic> j) => StudioProject(
        id: j['id'] ?? '',
        name: j['name'] ?? 'Untitled',
        createdAt: DateTime.tryParse(j['createdAt'] ?? '') ?? DateTime.now(),
        updatedAt: DateTime.tryParse(j['updatedAt'] ?? '') ?? DateTime.now(),
        aspectRatio: j['aspectRatio'] ?? '16:9',
        fps: j['fps'] ?? 24,
        scenes: (j['scenes'] as List? ?? [])
            .map((e) => StudioScene.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

class ProjectStorage {
  static Future<File> _file() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/toon_studio_projects.json');
  }

  static Future<List<StudioProject>> loadAll() async {
    try {
      final f = await _file();
      if (!await f.exists()) return [];
      final raw = await f.readAsString();
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => StudioProject.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveAll(List<StudioProject> projects) async {
    final f = await _file();
    await f.writeAsString(jsonEncode(projects.map((e) => e.toJson()).toList()));
  }
}

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key});

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  List<StudioProject> _projects = [];
  String _search = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await ProjectStorage.loadAll();
    setState(() {
      _projects = list;
      _loading = false;
    });
  }

  Future<void> _createProject() async {
    final controller = TextEditingController(
      text: 'Project ${_projects.length + 1}',
    );
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Project'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;

    final now = DateTime.now();
    final p = StudioProject(
      id: 'p_${now.millisecondsSinceEpoch}',
      name: name,
      createdAt: now,
      updatedAt: now,
    );
    setState(() => _projects.insert(0, p));
    await ProjectStorage.saveAll(_projects);
    if (!mounted) return;
    _openProject(p);
  }

  Future<void> _renameProject(StudioProject p) async {
    final controller = TextEditingController(text: p.name);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Project'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    setState(() {
      p.name = name;
      p.updatedAt = DateTime.now();
    });
    await ProjectStorage.saveAll(_projects);
  }

  Future<void> _deleteProject(StudioProject p) async {
    setState(() => _projects.removeWhere((item) => item.id == p.id));
    await ProjectStorage.saveAll(_projects);
  }

  Future<void> _openProject(StudioProject p) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => StudioEditorScreen(project: p)),
    );
    p.updatedAt = DateTime.now();
    await ProjectStorage.saveAll(_projects);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _projects
        .where((p) => p.name.toLowerCase().contains(_search.toLowerCase()))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Animator Projects'),
        backgroundColor: const Color(0xFF131B1E),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _createProject,
                      icon: const Icon(Icons.add),
                      label: const Text('New Project'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Search projects...',
                      filled: true,
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => setState(() => _search = v),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(
                            child: Text(
                              'কোনো প্রজেক্ট নেই—New Project চাপুন',
                              style: TextStyle(color: Colors.white54),
                            ),
                          )
                        : ListView.builder(
                            itemCount: filtered.length,
                            itemBuilder: (_, i) {
                              final p = filtered[i];
                              return Card(
                                color: const Color(0xFF172024),
                                margin: const EdgeInsets.only(bottom: 10),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        p.name,
                                        style: const TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Scenes: ${p.scenes.length} • ${p.aspectRatio} • ${p.fps} FPS',
                                        style: const TextStyle(color: Colors.white60, fontSize: 12),
                                      ),
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: FilledButton(
                                              onPressed: () => _openProject(p),
                                              child: const Text('Open'),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          OutlinedButton(
                                            onPressed: () => _renameProject(p),
                                            child: const Text('Rename'),
                                          ),
                                          const SizedBox(width: 8),
                                          TextButton(
                                            onPressed: () => _deleteProject(p),
                                            child: const Text(
                                              'Delete',
                                              style: TextStyle(color: Colors.redAccent),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
    );
  }
}

class StudioEditorScreen extends StatefulWidget {
  final StudioProject project;
  const StudioEditorScreen({super.key, required this.project});

  @override
  State<StudioEditorScreen> createState() => _StudioEditorScreenState();
}

class _StudioEditorScreenState extends State<StudioEditorScreen> {
  final ImagePicker _picker = ImagePicker();
  int _sceneIndex = 0;
  int? _selectedLayerIndex;
  int _bottomTab = 0;

  bool _isPlaying = false;
  double _playTime = 0;
  Timer? _timer;
  bool _showMaskGuide = false;

  StudioScene get _scene => widget.project.scenes[_sceneIndex];
  StudioLayer? get _selectedLayer {
    final i = _selectedLayerIndex;
    if (i == null || i < 0 || i >= _scene.layers.length) return null;
    return _scene.layers[i];
  }

  Future<void> _pickMedia(String kind) async {
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    setState(() {
      final layer = StudioLayer(
        id: 'l_${DateTime.now().millisecondsSinceEpoch}',
        name: kind == 'bg'
            ? 'Background'
            : kind == 'prop'
                ? 'Prop ${_scene.layers.length + 1}'
                : 'Character ${_scene.layers.length + 1}',
        kind: kind,
        imagePath: picked.path,
        scale: kind == 'bg' ? 1.0 : 0.7,
      );
      if (kind == 'bg') {
        _scene.layers.removeWhere((e) => e.kind == 'bg');
        _scene.layers.insert(0, layer);
        _selectedLayerIndex = 0;
      } else {
        _scene.layers.add(layer);
        _selectedLayerIndex = _scene.layers.length - 1;
      }
    });
  }

  void _togglePlay() {
    if (_isPlaying) {
      _timer?.cancel();
      setState(() => _isPlaying = false);
      return;
    }
    setState(() => _isPlaying = true);
    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      setState(() {
        _playTime += 0.05;
        for (final l in _scene.layers) {
          if (l.kind != 'bg' && l.visible) {
            l.x += l.flipX ? -1.2 : 1.2;
          }
        }
      });
    });
  }

  Future<void> _saveProject() async {
    final all = await ProjectStorage.loadAll();
    final idx = all.indexWhere((e) => e.id == widget.project.id);
    widget.project.updatedAt = DateTime.now();
    if (idx >= 0) {
      all[idx] = widget.project;
    } else {
      all.insert(0, widget.project);
    }
    await ProjectStorage.saveAll(all);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Project saved')),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  double _ratioValue() {
    switch (widget.project.aspectRatio) {
      case '9:16':
        return 9 / 16;
      case '1:1':
        return 1.0;
      default:
        return 16 / 9;
    }
  }

  ColorFilter _colorFilter() {
    final b = _scene.brightness;
    final c = _scene.contrast;
    final s = _scene.saturation;
    final invSat = 1 - s;
    final r = 0.213 * invSat;
    final g = 0.715 * invSat;
    final bl = 0.072 * invSat;
    return ColorFilter.matrix([
      (r + s) * c, g * c, bl * c, 0, b * 255,
      r * c, (g + s) * c, bl * c, 0, b * 255,
      r * c, g * c, (bl + s) * c, 0, b * 255,
      0, 0, 0, 1, 0,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final layer = _selectedLayer;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.project.name),
        backgroundColor: const Color(0xFF131B1E),
        actions: [
          DropdownButton<String>(
            value: widget.project.aspectRatio,
            underline: const SizedBox(),
            items: const [
              DropdownMenuItem(value: '16:9', child: Text('16:9')),
              DropdownMenuItem(value: '9:16', child: Text('9:16')),
              DropdownMenuItem(value: '1:1', child: Text('1:1')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => widget.project.aspectRatio = v);
            },
          ),
          IconButton(icon: const Icon(Icons.save), onPressed: _saveProject),
          IconButton(
            icon: Icon(_isPlaying ? Icons.pause : Icons.play_arrow),
            onPressed: _togglePlay,
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.black,
            padding: const EdgeInsets.all(8),
            child: Center(
              child: AspectRatio(
                aspectRatio: _ratioValue(),
                child: ColorFiltered(
                  colorFilter: _colorFilter(),
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF090E10),
                      border: Border.all(color: Colors.tealAccent.withOpacity(0.4)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        for (int i = 0; i < _scene.layers.length; i++)
                          if (_scene.layers[i].visible)
                            _scene.layers[i].kind == 'bg' && _scene.layers[i].imagePath != null
                                ? Image.file(File(_scene.layers[i].imagePath!), fit: BoxFit.cover)
                                : Positioned(
                                    left: 70 + _scene.layers[i].x,
                                    top: 40 + _scene.layers[i].y,
                                    child: GestureDetector(
                                      onTap: () => setState(() => _selectedLayerIndex = i),
                                      onPanUpdate: (d) {
                                        setState(() {
                                          _selectedLayerIndex = i;
                                          _scene.layers[i].x += d.delta.dx;
                                          _scene.layers[i].y += d.delta.dy;
                                        });
                                      },
                                      child: Opacity(
                                        opacity: _scene.layers[i].opacity,
                                        child: Transform.flip(
                                          flipX: _scene.layers[i].flipX,
                                          child: Transform.rotate(
                                            angle: _scene.layers[i].rotation,
                                            child: Transform.scale(
                                              scale: _scene.layers[i].scale,
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  border: _selectedLayerIndex == i
                                                      ? Border.all(color: Colors.amber, width: 2)
                                                      : null,
                                                ),
                                                child: _scene.layers[i].imagePath != null
                                                    ? Image.file(
                                                        File(_scene.layers[i].imagePath
