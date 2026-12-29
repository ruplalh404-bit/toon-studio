import 'package:flutter/material.dart';

enum StudioTrackKind { bg, character, object, audio }

class StudioTrackItem {
  final String id;
  String label;
  final StudioTrackKind kind;
  String? path;
  double startSec;
  double durationSec;

  StudioTrackItem({
    required this.id,
    required this.label,
    required this.kind,
    this.path,
    this.startSec = 0,
    this.durationSec = 10,
  });

  double get endSec => startSec + durationSec;

  StudioTrackItem copyWith({
    String? id,
    String? label,
    StudioTrackKind? kind,
    String? path,
    double? startSec,
    double? durationSec,
  }) {
    return StudioTrackItem(
      id: id ?? this.id,
      label: label ?? this.label,
      kind: kind ?? this.kind,
      path: path ?? this.path,
      startSec: startSec ?? this.startSec,
      durationSec: durationSec ?? this.durationSec,
    );
  }
}

class MultiTrackTimelinePanel extends StatefulWidget {
  final List<StudioTrackItem> tracks;
  final int maxTracks;
  final int selectedIndex;
  final double currentSec;
  final double maxSec;
  final VoidCallback? onBeforeMutate;
  final ValueChanged<int> onSelectTrack;
  final Future<void> Function(StudioTrackKind kind) onAddTrack;
  final void Function(int oldIdx, int newIdx) onReorderTrack;
  final ValueChanged<double> onSeekSec;
  final void Function(int index, double splitSec)? onSplitTrack;
  final ValueChanged<int>? onDeleteTrack;
  final VoidCallback? onTracksChanged;

  const MultiTrackTimelinePanel({
    super.key,
    required this.tracks,
    this.maxTracks = 15,
    required this.selectedIndex,
    required this.currentSec,
    required this.maxSec,
    this.onBeforeMutate,
    required this.onSelectTrack,
    required this.onAddTrack,
    required this.onReorderTrack,
    required this.onSeekSec,
    this.onSplitTrack,
    this.onDeleteTrack,
    this.onTracksChanged,
  });

  @override
  State<MultiTrackTimelinePanel> createState() => _MultiTrackTimelinePanelState();
}

class _MultiTrackTimelinePanelState extends State<MultiTrackTimelinePanel> {
  double _pxPerSec = 24.0;
  bool _didSnapshotForDrag = false;

  Color _colorFor(StudioTrackKind k) => switch (k) {
        StudioTrackKind.bg => const Color(0xFF2563EB),
        StudioTrackKind.character => const Color(0xFF16A34A),
        StudioTrackKind.object => const Color(0xFFD97706),
        StudioTrackKind.audio => const Color(0xFF9333EA),
      };

  IconData _iconFor(StudioTrackKind k) => switch (k) {
        StudioTrackKind.bg => Icons.landscape,
        StudioTrackKind.character => Icons.person,
        StudioTrackKind.object => Icons.park,
        StudioTrackKind.audio => Icons.audiotrack,
      };

  void _ensureDragSnapshot() {
    if (!_didSnapshotForDrag) {
      widget.onBeforeMutate?.call();
      _didSnapshotForDrag = true;
    }
  }

  void _handleSplit() {
    if (widget.tracks.isEmpty) return;
    final idx = widget.selectedIndex.clamp(0, widget.tracks.length - 1);
    final t = widget.tracks[idx];
    final splitSec = widget.currentSec;
    if (splitSec <= t.startSec + 0.2 || splitSec >= t.endSec - 0.2) return;

    widget.onBeforeMutate?.call();
    if (widget.onSplitTrack != null) {
      widget.onSplitTrack!(idx, splitSec);
    } else {
      final firstDur = splitSec - t.startSec;
      final secondDur = t.endSec - splitSec;
      setState(() {
        widget.tracks[idx] = t.copyWith(durationSec: firstDur);
        widget.tracks.insert(
          idx + 1,
          t.copyWith(
            id: '${t.id}_s_${DateTime.now().microsecondsSinceEpoch}',
            label: '${t.label} (2)',
            startSec: splitSec,
            durationSec: secondDur,
          ),
        );
      });
      widget.onTracksChanged?.call();
    }
  }

  void _handleDelete() {
    if (widget.tracks.isEmpty) return;
    final idx = widget.selectedIndex.clamp(0, widget.tracks.length - 1);
    widget.onBeforeMutate?.call();
    if (widget.onDeleteTrack != null) {
      widget.onDeleteTrack!(idx);
    } else {
      setState(() {
        widget.tracks.removeAt(idx);
      });
      widget.onTracksChanged?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxTrackEnd = widget.tracks.fold<double>(
      widget.maxSec,
      (prev, t) => t.endSec > prev ? t.endSec : prev,
    );
    final timelineSec = (maxTrackEnd + 5).clamp(20.0, 600.0);
    final trackAreaWidth = timelineSec * _pxPerSec;
    final safeIdx = widget.tracks.isEmpty
        ? -1
        : widget.selectedIndex.clamp(0, widget.tracks.length - 1);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFF12151C),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Tracks ${widget.tracks.length}/${widget.maxTracks}',
                style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
              ),
              _miniAddBtn('+ BG', StudioTrackKind.bg),
              _miniAddBtn('+ Tree/Obj', StudioTrackKind.object),
              _miniAddBtn('+ Char', StudioTrackKind.character),
              _miniAddBtn('+ Audio', StudioTrackKind.audio),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Split at playhead',
                icon: const Icon(Icons.content_cut, size: 18, color: Colors.amberAccent),
                onPressed: safeIdx >= 0 ? _handleSplit : null,
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Delete selected track',
                icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                onPressed: safeIdx >= 0 ? _handleDelete : null,
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.zoom_out, size: 18, color: Colors.white70),
                onPressed: () => setState(() => _pxPerSec = (_pxPerSec - 4).clamp(12, 60)),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.zoom_in, size: 18, color: Colors.white70),
                onPressed: () => setState(() => _pxPerSec = (_pxPerSec + 4).clamp(12, 60)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 190,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: trackAreaWidth + 110,
                child: Column(
                  children: [
                    Row(
                      children: [
                        const SizedBox(
                          width: 110,
                          child: Text('Playhead', style: TextStyle(color: Colors.white54, fontSize: 11)),
                        ),
                        GestureDetector(
                          onTapDown: (d) => widget.onSeekSec((d.localPosition.dx / _pxPerSec).clamp(0, timelineSec)),
                          onHorizontalDragUpdate: (d) =>
                              widget.onSeekSec((d.localPosition.dx / _pxPerSec).clamp(0, timelineSec)),
                          child: Container(
                            width: trackAreaWidth,
                            height: 22,
                            color: Colors.white10,
                            child: Stack(
                              children: [
                                Positioned(
                                  left: (widget.currentSec * _pxPerSec).clamp(0, trackAreaWidth - 2),
                                  top: 0,
                                  bottom: 0,
                                  child: Container(width: 2, color: Colors.redAccent),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: widget.tracks.length,
                        itemBuilder: (context, i) {
                          final t = widget.tracks[i];
                          final selected = i == safeIdx;
                          final left = t.startSec * _pxPerSec;
                          final width = (t.durationSec * _pxPerSec).clamp(28.0, trackAreaWidth);

                          return Container(
                            height: 34,
                            margin: const EdgeInsets.symmetric(vertical: 2),
                            decoration: BoxDecoration(
                              color: selected ? Colors.white12 : Colors.transparent,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 110,
                                  child: InkWell(
                                    onTap: () => widget.onSelectTrack(i),
                                    child: Row(
                                      children: [
                                        Icon(_iconFor(t.kind), size: 14, color: _colorFor(t.kind)),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            t.label,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: selected ? Colors.white : Colors.white70,
                                              fontSize: 11,
                                              fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                                            ),
                                          ),
                                        ),
                                        if (i > 0)
                                          InkWell(
                                            onTap: () => widget.onReorderTrack(i, i - 1),
                                            child: const Icon(Icons.arrow_upward, size: 13, color: Colors.white54),
                                          ),
                                                    if (i < widget.tracks.length - 1)
              InkWell(
                onTap: () => widget.onReorderTrack(i, i + 1),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 2),
                  child: Icon(Icons.arrow_downward, size: 13, color: Colors.white54),
                ),
              ),
                                      
                                      ],
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Stack(
                                    children: [
                                      Positioned(
                                        left: left,
                                        top: 3,
                                        bottom: 3,
                                        width: width,
                                        child: GestureDetector(
                                          onTap: () => widget.onSelectTrack(i),
                                          onHorizontalDragStart: (_) => _ensureDragSnapshot(),
                                          onHorizontalDragUpdate: (d) {
                                            setState(() {
                                              t.startSec = (t.startSec + d.delta.dx / _pxPerSec)
                                                  .clamp(0.0, (timelineSec - t.durationSec).clamp(0.0, timelineSec));
                                            });
                                            widget.onTracksChanged?.call();
                                          },
                                          onHorizontalDragEnd: (_) => _didSnapshotForDrag = false,
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: _colorFor(t.kind).withOpacity(selected ? 0.92 : 0.65),
                                              borderRadius: BorderRadius.circular(5),
                                              border: selected ? Border.all(color: Colors.white, width: 1.5) : null,
                                            ),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Padding(
                                                    padding: const EdgeInsets.symmetric(horizontal: 6),
                                                    child: Text(
                                                      '${t.startSec.toStringAsFixed(1)}s–${t.endSec.toStringAsFixed(1)}s',
                                                      overflow: TextOverflow.ellipsis,
                                                      style: const TextStyle(color: Colors.white, fontSize: 10),
                                                    ),
                                                  ),
                                                ),
                                                GestureDetector(
                                                  onHorizontalDragStart: (_) => _ensureDragSnapshot(),
                                                  onHorizontalDragUpdate: (d) {
                                                    setState(() {
                                                      t.durationSec = (t.durationSec + d.delta.dx / _pxPerSec)
                                                          .clamp(1.0, 240.0);
                                                    });
                                                    widget.onTracksChanged?.call();
                                                  },
                                                  onHorizontalDragEnd: (_) => _didSnapshotForDrag = false,
                                                  child: Container(
                                                    width: 14,
                                                    color: Colors.black26,
                                                    child: const Icon(Icons.drag_indicator, size: 12, color: Colors.white),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniAddBtn(String text, StudioTrackKind kind) {
    final disabled = widget.tracks.length >= widget.maxTracks;
    return InkWell(
      onTap: disabled ? null : () => widget.onAddTrack(kind),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: disabled ? Colors.white10 : Colors.white12,
          borderRadius: BorderRadius.circular(5),
        ),
        child: Text(
          text,
          style: TextStyle(color: disabled ? Colors.white30 : Colors.white, fontSize: 11),
        ),
      ),
    );
  }
}
