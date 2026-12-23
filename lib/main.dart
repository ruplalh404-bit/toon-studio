  Widget _rigActor(StudioActor a, int i, double leg, double arm, double bob, bool blink, bool mouthOpen) {
    final mouthPath = mouthOpen ? (a.mouthOpenPng ?? a.mouthClosedPng) : (a.mouthClosedPng ?? a.mouthOpenPng);
    return Positioned(
      left: 95 + a.posX,
      top: 56 + a.posY,
      child: GestureDetector(
        onTap: () => setState(() => _selected = i),
        onPanUpdate: (d) => setState(() {
          _selected = i;
          a.posX += d.delta.dx;
          a.posY += d.delta.dy;
        }),
        child: Opacity(
          opacity: a.opacity.clamp(0, 1),
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: a.blur, sigmaY: a.blur),
            child: Transform.rotate(
              angle: a.rotationDeg * math.pi / 180,
              child: Transform.scale(
                scaleX: a.flipLR ? -a.scaleX : a.scaleX,
                scaleY: a.scaleY,
                child: Container(
                  decoration: BoxDecoration(
                    border: i == _selected ? Border.all(color: Colors.amber, width: 1.5) : null,
                  ),
                  child: Transform.translate(
                    offset: Offset(0, bob - (a.carMode ? 16 : 0)),
                    child: SizedBox(
                      width: 160,
                      height: 225,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned(
                            bottom: 4,
                            left: 44,
                            child: Transform.rotate(
                              angle: leg,
                              alignment: Alignment.topCenter,
                              child: _partView(a.legLeftPng, 28, 76, Colors.blueGrey.shade700, 'L-LEG'),
                            ),
                          ),
                          Positioned(
                            bottom: 4,
                            right: 44,
                            child: Transform.rotate(
                              angle: -leg,
                              alignment: Alignment.topCenter,
                              child: _partView(a.legRightPng, 28, 76, Colors.blueGrey.shade900, 'R-LEG'),
                            ),
                          ),
                          if (a.view != CharacterView.side) ...[
                            Positioned(
                              top: 86,
                              left: 10,
                              child: Transform.rotate(
                                angle: -arm,
                                alignment: Alignment.topCenter,
                                child: _partView(a.armLeftPng, 26, 68, Colors.purple.shade700, 'L-ARM'),
                              ),
                            ),
                            Positioned(
                              top: 86,
                              right: 10,
                              child: Transform.rotate(
                                angle: arm,
                                alignment: Alignment.topCenter,
                                child: _partView(a.armRightPng, 26, 68, Colors.purple.shade700, 'R-ARM'),
                              ),
                            ),
                          ],
                          Positioned(
                            top: 76,
                            child: _partView(a.bodyPng, a.view == CharacterView.side ? 56 : 84, 82, Colors.purple, 'BODY'),
                          ),
                          Positioned(
                            top: 6,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                _partView(a.headPng, 72, 70, Colors.brown.shade400, 'HEAD'),
                                if (mouthPath != null && a.view != CharacterView.back)
                                  Positioned(
                                    bottom: 8,
                                    child: Image.file(File(mouthPath), width: 32, height: 18, fit: BoxFit.contain),
                                  )
                                else if (a.view != CharacterView.back) ...[
                                  Positioned(top: 18, child: Text(blink ? '--' : 'o o', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold))),
                                  Positioned(bottom: 10, child: Text(mouthOpen ? 'O' : '-', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
                                ],
                              ],
                            ),
                          ),
                          if (a.carMode) Positioned(bottom: -4, child: _partView(null, 190, 52, Colors.redAccent, 'CAR')),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _partView(String? path, double w, double h, Color fallback, String label) {
    if (path != null) {
      return Image.file(File(path), width: w, height: h, fit: BoxFit.contain);
    }
    return Container(
      width: w,
      height: h,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fallback.withOpacity(0.85),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.black, width: 1.5),
      ),
      child: Text(label, style: const TextStyle(fontSize: 8, color: Colors.white, fontWeight: FontWeight.bold)),
    );
  }
}
