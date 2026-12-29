import 'dart:math' as math;
import 'package:flutter/material.dart';

enum StudioTrackKind { bg, character, object, audio }

class StudioTrackItem {
  final String id;
  String label;
  StudioTrackKind kind;
  bool visible;
  bool locked;
  String? linkedLayerId;
  String? linkedCharId;
  double startSec;
  double durationSec;
  String? path;
  Color color;

  StudioTrackItem({
    required this.id,
    required this.label,
    required this.kind,
    this.visible = true,
    this.locked = false,
    this.linkedLayerId,
    this.linkedCharId,
    this.startSec = 0,
    this.durationSec = 10,
    this.path,
    Color? color,
  }) : color = color ?? _defaultColor(kind);

  double get endSec => startSec + durationSec;

  static Color _defaultColor(StudioTrackKind k) => switch (k) {
        StudioTrackKind.bg => Colors.teal,
        StudioTrackKind.character => Colors.orange,
        StudioTrackKind.object => Colors.green,
        StudioTrackKind.audio => Colors.blueAccent,
      };
}

class MultiTrackTimelinePanel extends StatefulWidget {
  final List<StudioTrackItem> tracks;
  final int maxTracks;
  final int selectedIndex;
  final double currentSec;
  final double maxSec;
  final void Function(int index) onSelectTrack;
  final void Function(StudioTrackKind kind) onAddTrack;
  final void Function(int oldIndex, int newIndex) onReorderTrack;
  final void Function(double newSec) onSeekSec;
  final VoidCallback onBeforeMutate;

  const MultiTrackTimelinePanel({
    super.key,
    required this.tracks,
    this.maxTracks = 15,
    required this.selectedIndex,
    required this.currentSec,
    required this.maxSec,
    required this.onSelectTrack,
    required this.onAddTrack,
    required this.onReorderTrack,
    required this.onSeekSec,
    required this.onBeforeMutate,
  });

  @override
  State<MultiTrackTimelinePanel> createState() => _MultiTrackTimelinePanelState();
}

class _MultiTrackTimelinePanelState extends State<MultiTrackTimelinePanel> {
  static const double _labelW = 92;
  static const double _rowH = 34;

  @override
  Widget build(BuildContext context) {
    final canAdd = widget.tracks.length < widget.maxTracks;
    final totalH = (widget.tracks.length * _rowH + 12).clamp(110.0, 260.0);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text(
                'Tracks: ${widget.tracks.length}/${widget.maxTracks}',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              _addChip('+ Char', StudioTrackKind.character, canAdd),
              const SizedBox(width: 4),
              _addChip('+ Tree/Obj', StudioTrackKind.object, canAdd),
              const SizedBox(width: 4),
              _addChip('+ BG', StudioTrackKind.bg, canAdd),
              const SizedBox(width: 4),
              _addChip('+ Audio', StudioTrackKind.audio, canAdd),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: totalH,
            child: LayoutBuilder(
              builder: (context, box) {
                final trackW = math.max(120.0, box.maxWidth - _labelW);
                final maxSec = math.max(20.0, widget.maxSec);
                final playheadX =
                    ((widget.currentSec / maxSec).clamp(0.0, 1.0)) * trackW;

                return Stack(
                  children: [
                    ReorderableListView.builder(
                      buildDefaultDragHandles: false,
                      itemCount: widget.tracks.length,
                      onReorder: (oldIdx, newIdx) {
                        widget.onBeforeMutate();
                        if (newIdx > oldIdx) newIdx -= 1;
                        widget.onReorderTrack(oldIdx, newIdx);
                      },
                      itemBuilder: (context, i) {
                        final tr = widget.tracks[i];
                        final isSel = i == widget.selectedIndex;
                        final left =
                            ((tr.startSec / maxSec).clamp(0.0, 0.92)) * trackW;
                        final width = ((tr.durationSec / maxSec) * trackW)
                            .clamp(44.0, trackW);

                        return Container(
                          key: ValueKey(tr.id),
                          height: _rowH,
                          margin: const EdgeInsets.only(bottom: 2),
                          color: isSel
                              ? Colors.white.withOpacity(0.06)
                              : Colors.transparent,
                          child: Row(
                            children: [
                              ReorderableDragStartListener(
                                index: i,
                                child: SizedBox(
                                  width: _labelW,
                                  child: InkWell(
                                    onTap: () => widget.onSelectTrack(i),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.drag_indicator,
                                            size: 14, color: Colors.white54),
                                        Expanded(
                                          child: Text(
                                            tr.label,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: isSel
                                                  ? FontWeight.bold
                                                  : FontWeight.normal,
                                              color: isSel
                                                  ? Colors.amberAccent
                                                  : Colors.white70,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: SizedBox(
                                  height: _rowH - 6,
                                  child: Stack(
                                    children: [
                                      Positioned(
                                        left: left,
                                        width: width,
                                        top: 0,
                                        bottom: 0,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: tr.color
                                                .withOpacity(isSel ? 0.55 : 0.30),
                                            border: Border.all(
                                              color: isSel
                                                  ? Colors.amberAccent
                                                  : tr.color,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(5),
                                          ),
                                          child: Row(
                                            children: [
                                              GestureDetector(
                                                behavior:
                                                    HitTestBehavior.opaque,
                                                onHorizontalDragStart: (_) {
                                                  if (tr.locked) return;
                                                  widget.onBeforeMutate();
                                                  widget.onSelectTrack(i);
                                                },
                                                onHorizontalDragUpdate: (d) {
                                                  if (tr.locked) return;
                                                  final dSec =
                                                      (d.delta.dx / trackW) *
                                                          maxSec;
                                                  final oldEnd = tr.endSec;
                                                  final newStart =
                                                      (tr.startSec + dSec)
                                                          .clamp(
                                                              0.0, oldEnd - 0.5);
                                                  setState(() {
                                                    tr.startSec = newStart;
                                                    tr.durationSec =
                                                        (oldEnd - newStart)
                                                            .clamp(0.5, maxSec);
                                                  });
                                                },
                                                child: Container(
                                                  width: 10,
                                                  color: Colors.white24,
                                                ),
                                              ),
                                              Expanded(
                                                child: GestureDetector(
                                                  onTap: () =>
                                                      widget.onSelectTrack(i),
                                                  onHorizontalDragStart: (_) {
                                                    if (tr.locked) return;
                                                    widget.onBeforeMutate();
                                                    widget.onSelectTrack(i);
                                                  },
                                                  onHorizontalDragUpdate: (d) {
                                                    if (tr.locked) return;
                                                    final dSec =
                                                        (d.delta.dx / trackW) *
                                                            maxSec;
                                                    setState(() {
                                                      tr.startSec =
                                                          (tr.startSec + dSec)
                                                              .clamp(
                                                                  0.0,
                                                                  maxSec -
                                                                      tr.durationSec);
                                                    });
                                                  },
                                                  child: Padding(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                            horizontal: 4),
                                                    child: Align(
                                                      alignment:
                                                          Alignment.centerLeft,
                                                      child: Text(
                                                        '${tr.label} (${tr.durationSec.toStringAsFixed(1)}s)',
                                                        overflow:
                                                            TextOverflow.ellipsis,
                                                        style: const TextStyle(
                                                            fontSize: 9),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              GestureDetector(
                                                behavior:
                                                    HitTestBehavior.opaque,
                                                onHorizontalDragStart: (_) {
                                                  if (tr.locked) return;
                                                  widget.onBeforeMutate();
                                                  widget.onSelectTrack(i);
                                                },
                                                onHorizontalDragUpdate: (d) {
                                                  if (tr.locked) return;
                                                  final dSec =
                                                      (d.delta.dx / trackW) *
                                                          maxSec;
                                                  setState(() {
                                                    tr.durationSec =
                                                        (tr.durationSec + dSec)
                                                            .clamp(
                                                                0.5,
                                                                maxSec -
                                                                    tr.startSec);
                                                  });
                                                },
                                                child: Container(
                                                  width: 10,
                                                  color: Colors.amberAccent
                                                      .withOpacity(0.45),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    Positioned(
                      left: _labelW + playheadX,
                      top: 0,
                      bottom: 0,
                      child: GestureDetector(
                        onHorizontalDragUpdate: (d) {
                          final nextX =
                              (playheadX + d.delta.dx).clamp(0.0, trackW);
                          widget.onSeekSec((nextX / trackW) * maxSec);
                        },
                        child: Container(width: 2.5, color: Colors.redAccent),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _addChip(String text, StudioTrackKind kind, bool enabled) => ActionChip(
        visualDensity: VisualDensity.compact,
        label: Text(text, style: const TextStyle(fontSize: 9)),
        onPressed: enabled ? () => widget.onAddTrack(kind) : null,
      );
}
