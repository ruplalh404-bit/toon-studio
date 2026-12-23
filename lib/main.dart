                for (final k in [
                  'hairBack',
                  'head',
                  'hairFront',
                  'beard',
                  'body',
                  'armL',
                  'armR',
                  'legL',
                  'legR',
                  'propR',
                  'propL',
                  'propMouth',
                ])
                  ChoiceChip(
                    label: Text('Blur $k'),
                    selected: _selectedPartKey == k,
                    onSelected: (_) => setState(() => _selectedPartKey = k),
                  ),
              ],
            ),
            _slider('Selected Part Blur', p.blur, 0, 18, (v) => p.blur = v),
            _slider('Rotation', a.rotationDeg, -180, 180, (v) => a.rotationDeg = v),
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
                  setState(() {
                    _audioPath = path;
                    _audioName = path.split('/').last;
                  });
                }
              },
              icon: const Icon(Icons.audiotrack),
              label: const Text('Pick MP3 / WAV Audio'),
            ),
            _slider('Volume', _volume, 0, 1, (v) async {
              _volume = v;
              try {
                await _channel.invokeMethod('setVolume', {'volume': v});
              } catch (_) {}
            }),
          ],
        );
      case StudioTab.exportTab:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              children: [
                for (final m in [1, 5, 10, 20])
                  ChoiceChip(
                    label: Text('${m}m target'),
                    selected: _exportMinutes == m,
                    onSelected: (_) => setState(() => _exportMinutes = m),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _rendering ? null : _exportMp4,
                  icon: const Icon(Icons.movie),
                  label: Text(_rendering ? 'Rendering...' : 'Export MP4'),
                ),
                OutlinedButton.icon(
                  onPressed: _snapshotToGallery,
                  icon: const Icon(Icons.image),
                  label: const Text('Save PNG'),
                ),
              ],
            ),
            if (_lastSaved.isNotEmpty) Text('Saved: $_lastSaved', style: const TextStyle(fontSize: 11)),
          ],
        );
    }
  }

  Widget _slider(String label, double val, double min, double max, void Function(double) onSet) => Row(
        children: [
          SizedBox(width: 96, child: Text(label, style: const TextStyle(fontSize: 11))),
          Expanded(
            child: Slider(
              value: val.clamp(min, max),
              min: min,
              max: max,
              onChanged: (v) => setState(() => onSet(v)),
            ),
          ),
          SizedBox(width: 38, child: Text(val.toStringAsFixed(1), style: const TextStyle(fontSize: 10))),
        ],
      );

  Widget _drawActor(StudioActor a, int index, double t, bool blink, bool talkOpen) {
    double armLAngle = math.sin(t) * 0.4;
    double armRAngle = -math.sin(t) * 0.4;
    double legLAngle = -math.sin(t) * 0.45;
    double legRAngle = math.sin(t) * 0.45;
    double bodyTilt = 0;
    double bob = 0;

    switch (a.action) {
      case ActionPreset.walk:
      case ActionPreset.animalWalk:
      case ActionPreset.pushCart:
        bob = -math.sin(t * 2).abs() * 8;
        break;
      case ActionPreset.run:
        armLAngle = math.sin(t * 1.6) * 0.9;
        armRAngle = -math.sin(t * 1.6) * 0.9;
        legLAngle = -math.sin(t * 1.6) * 0.9;
        legRAngle = math.sin(t * 1.6) * 0.9;
        bodyTilt = 0.14;
        bob = -math.sin(t * 3.2).abs() * 14;
        break;
      case ActionPreset.sit:
        legLAngle = -1.2;
        legRAngle = -1.2;
        bob = 28;
        break;
      case ActionPreset.sleep:
        bodyTilt = -1.45;
        bob = 55;
        break;
      case ActionPreset.eat:
      case ActionPreset.drinkTea:
      case ActionPreset.phoneCall:
        armRAngle = -1.35 + math.sin(t * 2) * 0.12;
        break;
      case ActionPreset.digHoe:
      case ActionPreset.cutGrass:
        armLAngle = -0.9 + math.sin(t * 2) * 0.65;
        armRAngle = -0.9 + math.sin(t * 2) * 0.65;
        bodyTilt = 0.35;
        break;
      case ActionPreset.drawWell:
        armLAngle = -1.1 + math.sin(t) * 0.7;
        armRAngle = -1.1 + math.sin(t) * 0.7;
        break;
      case ActionPreset.carryBasket:
        armLAngle = -1.5;
        armRAngle = -1.5;
        bob = -math.sin(t * 2).abs() * 5;
        break;
      case ActionPreset.birdFlap:
        armLAngle = math.sin(t * 3.5) * 1.2;
        armRAngle = -math.sin(t * 3.5) * 1.2;
        bob = -math.sin(t * 3.5) * 18;
        break;
      case ActionPreset.cycle:
      case ActionPreset.carDrive:
      case ActionPreset.oxCart:
        legLAngle = math.sin(t * 2) * 0.5;
        legRAngle = -math.sin(t * 2) * 0.5;
        break;
      case ActionPreset.stand:
      case ActionPreset.idle:
        bob = math.sin(t * 0.7) * 2;
        break;
    }

    final mouth = a.activeMouth(talkOpen);
    final brow = a.activeBrow();

    return Transform.translate(
      offset: Offset(a.stageX, a.stageY + bob),
      child: GestureDetector(
        onTap: () => setState(() => _selected = index),
        onPanUpdate: (d) => setState(() {
          _selected = index;
          a.stageX += d.delta.dx;
          a.stageY += d.delta.dy;
        }),
        child: Transform.rotate(
          angle: a.rotationDeg * math.pi / 180 + bodyTilt,
          child: Transform.scale(
            scaleX: (a.flipLR ? -1 : 1) * a.stageScale,
            scaleY: a.stageScale,
            child: SizedBox(
              width: 240,
              height: 260,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  _partLayer(a.hairBack, 106, 110, Colors.brown.shade900, 'HAIR-B', 0),
                  _partLayer(a.legL, 34, 86, Colors.blueGrey, 'L-LEG', legLAngle),
                  _partLayer(a.legR, 34, 86, Colors.blueGrey.shade700, 'R-LEG', legRAngle),
                  Transform.translate(
                    offset: Offset(a.armL.dx, a.armL.dy),
                    child: Transform.rotate(
                      angle: armLAngle,
                      alignment: Alignment.topCenter,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          _partLayer(
                            PartTransform(path: a.armL.path, blur: a.armL.blur, visible: a.armL.visible),
                            32,
                            76,
                            Colors.indigo,
                            a.isAnimalOrBird ? 'WING-L' : 'L-ARM',
                            0,
                          ),
                          if (a.propL.visible) _partLayer(a.propL, 90, 90, Colors.orange, 'L-PROP', 0),
                        ],
                      ),
                    ),
                  ),
                  Transform.translate(
                    offset: Offset(a.armR.dx, a.armR.dy),
                    child: Transform.rotate(
                      angle: armRAngle,
                      alignment: Alignment.topCenter,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          _partLayer(
                            PartTransform(path: a.armR.path, blur: a.armR.blur, visible: a.armR.visible),
                            32,
                            76,
                            Colors.indigo.shade700,
                            a.isAnimalOrBird ? 'WING-R' : 'R-ARM',
                            0,
                          ),
                          if (a.propR.visible) _partLayer(a.propR, 90, 90, Colors.amber, 'R-PROP', 0),
                        ],
                      ),
                    ),
                  ),
                  _partLayer(a.body, 96, 92, Colors.deepPurple, 'BODY', 0),
                  _partLayer(a.head, 84, 78, Colors.amber.shade300, 'HEAD', 0),
                  _partLayer(a.beard, 66, 46, Colors.brown.shade800, 'BEARD', 0),
                  if (a.eyes.path != null)
                    _partLayer(a.eyes, 56, 20, Colors.transparent, '', 0)
                  else
                    Transform.translate(
                      offset: Offset(a.eyes.dx, a.eyes.dy),
                      child: Text(blink ? '--' : 'o  o', style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  if (brow.path != null) _partLayer(brow, 62, 18, Colors.transparent, '', 0),
                  if (mouth.path != null) _partLayer(mouth, 42, 22, Colors.transparent, '', 0),
                  _partLayer(a.hairFront, 96, 62, Colors.brown.shade700, 'HAIR-F', 0),
                  if (a.propMouth.visible) _partLayer(a.propMouth, 64, 36, Colors.white, 'MSG', 0),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _partLayer(PartTransform p, double w, double h, Color fallback, String label, double angle) {
    if (!p.visible) return const SizedBox.shrink();
    Widget child = p.path != null
        ? Image.file(File(p.path!), width: w * p.scale, height: h * p.scale, fit: BoxFit.contain)
        : (label.isEmpty
            ? const SizedBox.shrink()
            : Container(
                width: w * p.scale,
                height: h * p.scale,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: fallback.withOpacity(0.85),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.black, width: 1.5),
                ),
                child: Text(label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.white)),
              ));

    if (p.blur > 0) {
      child = ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: p.blur, sigmaY: p.blur), child: child);
    }
    return Transform.translate(
      offset: Offset(p.dx, p.dy),
      child: Transform.rotate(angle: angle, alignment: Alignment.topCenter, child: child),
    );
  }
}
