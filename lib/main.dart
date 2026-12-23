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
                for (final k in [
                  'hairBack', 'head', 'hairFront', 'beard', 'eyes', 'body',
                  'armL', 'armR', 'legL', 'legR', 'vehicle', 'propR', 'propL', 'propMouth',
                ])
                  ChoiceChip(
                    label: Text(k),
                    selected: _selectedPartKey == k,
                    onSelected: (_) => setState(() => _selectedPartKey = k),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                FilledButton.icon(
                  onPressed: () => _attachPart(_selectedPartKey),
                  icon: const Icon(Icons.add_photo_alternate),
                  label: Text('PNG: $_selectedPartKey'),
                ),
                FilterChip(
                  label: const Text('Visible'),
                  selected: slot.visible,
                  onSelected: (v) => setState(() => slot.visible = v),
                ),
                ActionChip(label: const Text('Save Rig'), onPressed: _saveRigJson),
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
            Wrap(
              spacing: 6,
              children: [
                for (final g in ['Male', 'Female', 'Animal', 'Bird'])
                  ChoiceChip(
                    label: Text(g),
                    selected: c.gender == g,
                    onSelected: (_) => setState(() {
                      c.gender = g;
                      if (g == 'Female') c.beard.visible = false;
                    }),
                  ),
              ],
            ),
            SwitchListTile(
              dense: true,
              title: const Text('Beard (দাড়ি)'),
              value: c.beard.visible,
              onChanged: (v) => setState(() => c.beard.visible = v),
            ),
            SwitchListTile(
              dense: true,
              title: const Text('Lip-Sync'),
              value: c.lipSync,
              onChanged: (v) => setState(() => c.lipSync = v),
            ),
            SwitchListTile(
              dense: true,
              title: const Text('Flip L/R'),
              value: c.flipLR,
              onChanged: (v) => setState(() => c.flipLR = v),
            ),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final e in Emotion.values)
                  ChoiceChip(
                    label: Text(e.name),
                    selected: c.emotion == e,
                    onSelected: (_) => setState(() => c.emotion = e),
                  ),
              ],
            ),
            Wrap(
              spacing: 4,
              children: [
                for (int i = 0; i < 8; i++)
                  ActionChip(
                    label: Text('M${i + 1}${c.mouths[i].path != null ? "✓" : ""}'),
                    onPressed: () => _attachPart('mouth_$i'),
                  ),
              ],
            ),
            Wrap(
              spacing: 4,
              children: [
                for (int i = 0; i < 8; i++)
                  ActionChip(
                    label: Text('B${i + 1}${c.brows[i].path != null ? "✓" : ""}'),
                    onPressed: () => _attachPart('brow_$i'),
                  ),
              ],
            ),
          ],
        );

      case StudioTab.library:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                ActionChip(label: const Text('R-Prop'), onPressed: () => _attachPart('propR')),
                ActionChip(label: const Text('L-Prop'), onPressed: () => _attachPart('propL')),
                ActionChip(label: const Text('Mouth Note'), onPressed: () => _attachPart('propMouth')),
                ActionChip(label: const Text('Vehicle'), onPressed: () => _attachPart('vehicle')),
                FilterChip(
                  label: const Text('Loop Walk'),
                  selected: c.pathLoop,
                  onSelected: (v) => setState(() => c.pathLoop = v),
                ),
              ],
            ),
            Wrap(
              spacing: 5,
              runSpacing: 4,
              children: [
                for (final act in ActionPreset.values)
                  ChoiceChip(
                    label: Text(act.name),
                    selected: c.action == act,
                    onSelected: (_) => setState(() => c.action = act),
                  ),
              ],
            ),
          ],
        );

      case StudioTab.scenes:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              dense: true,
              title: const Text('Green BG'),
              value: _scene.greenBg,
              onChanged: (v) => setState(() => _scene.greenBg = v),
            ),
            FilledButton.icon(
              onPressed: () async {
                final p = await _pickFile('image/*');
                if (p != null) setState(() => _scene.bgPath = p);
              },
              icon: const Icon(Icons.image),
              label: const Text('Attach BG PNG'),
            ),
          ],
        );

      case StudioTab.properties:
        return Column(
          children: [
            _slider('Pos X', c.x, -180, 180, (v) => c.x = v),
            _slider('Pos Y', c.y, -140, 140, (v) => c.y = v),
            _slider('Scale X', c.scaleX, 0.3, 2.5, (v) => c.scaleX = v),
            _slider('Scale Y', c.scaleY, 0.3, 2.5, (v) => c.scaleY = v),
            _slider('Rotation', c.rotation, -180, 180, (v) => c.rotation = v),
            _slider('Opacity', c.opacity, 0.1, 1.0, (v) => c.opacity = v),
            _slider('Part Blur', slot.blur, 0, 20, (v) => slot.blur = v),
            _slider('Speed', c.speed, 0.2, 3.0, (v) => c.speed = v),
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
              label: const Text('Pick Audio'),
            ),
            _slider('Volume', _volume, 0, 1, (v) => _volume = v),
          ],
        );

      case StudioTab.timeline:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Frame: $_frame / ${_exportMinutes * 60 * _fps}'),
            _slider('Scrub Frame', _frame.toDouble(), 0, 1800, (v) => _frame = v.round()),
          ],
        );

      case StudioTab.exportTab:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              children: [
                FilledButton.icon(onPressed: _exportMp4, icon: const Icon(Icons.movie), label: const Text('MP4')),
                OutlinedButton.icon(onPressed: _snapshotPng, icon: const Icon(Icons.image), label: const Text('PNG')),
                OutlinedButton.icon(onPressed: _saveRigJson, icon: const Icon(Icons.save), label: const Text('Save Rig')),
                OutlinedButton.icon(onPressed: _loadRigJson, icon: const Icon(Icons.folder_open), label: const Text('Load Rig')),
              ],
            ),
            if (_lastSaved.isNotEmpty) Text('Saved: $_lastSaved', style: const TextStyle(fontSize: 11)),
          ],
        );
    }
  }
