import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine/document.dart';
import '../engine/lessons.dart';
import '../engine/stroke.dart';
import '../engine/symmetry.dart';
import 'editor_controller.dart';
import 'theme.dart';

/// Superficie di disegno: gestisce penna, dita, mouse e trackpad.
class CanvasView extends StatefulWidget {
  final EditorController ctrl;
  const CanvasView({super.key, required this.ctrl});

  @override
  State<CanvasView> createState() => _CanvasViewState();
}

class _CanvasViewState extends State<CanvasView> {
  final Map<int, Offset> _touches = {};
  int? _drawPointer;
  Offset _downPos = Offset.zero;
  DateTime _downTime = DateTime.now();
  double _downMoved = 0;

  int? _panPointer;
  Offset _panLast = Offset.zero;

  bool _pinching = false;
  double _pinchDist0 = 1;
  Offset _pinchFocal0 = Offset.zero;
  double _scale0 = 1;
  DateTime _pinchTime = DateTime.now();
  bool _pinchMoved = false;

  Offset _pzLastPan = Offset.zero;
  double _pzLastScale = 1;

  EditorController get c => widget.ctrl;

  bool _isPen(PointerEvent e) =>
      e.kind == PointerDeviceKind.stylus || e.kind == PointerDeviceKind.invertedStylus;

  void _startDraw(PointerEvent e) {
    _drawPointer = e.pointer;
    _downPos = e.localPosition;
    _downTime = DateTime.now();
    _downMoved = 0;
    if (c.tool == EditorTool.brush || c.tool == EditorTool.spiro || c.tool == EditorTool.machine) {
      c.interacting.value = true;
    }
    c.beginInput(e.localPosition, c.pressureOf(e), invertedPen: e.kind == PointerDeviceKind.invertedStylus);
  }

  double _rot0 = 0, _ang0 = 0;
  Offset _docFocal0 = Offset.zero;
  bool _ruotando = false;

  void _beginPinch() {
    final pts = _touches.values.take(2).toList();
    final a = pts[0], b = pts[1];
    _pinching = true;
    _pinchDist0 = math.max(1.0, (a - b).distance);
    _pinchFocal0 = (a + b) / 2;
    _scale0 = c.scale;
    _rot0 = c.rotation;
    _ang0 = math.atan2(b.dy - a.dy, b.dx - a.dx);
    _docFocal0 = c.toDoc(_pinchFocal0);
    _ruotando = false;
    _pinchTime = DateTime.now();
    _pinchMoved = false;
  }

  void _updatePinch() {
    final pts = _touches.values.take(2).toList();
    final a = pts[0], b = pts[1];
    final dist = math.max(1.0, (a - b).distance);
    final focal = (a + b) / 2;
    if ((focal - _pinchFocal0).distance > 12 || (dist / _pinchDist0 - 1).abs() > 0.06) _pinchMoved = true;
    final ns = (_scale0 * dist / _pinchDist0).clamp(0.02, 24.0);
    var da = math.atan2(b.dy - a.dy, b.dx - a.dx) - _ang0;
    if (da > math.pi) da -= 2 * math.pi;
    if (da < -math.pi) da += 2 * math.pi;
    // la rotazione parte solo con un giro deciso: così lo zoom non storce il foglio
    if (!_ruotando && da.abs() > 0.2 && c.app.settings.rotateWithFingers) _ruotando = true;
    c.pinch(_docFocal0, focal, ns, _ruotando ? _rot0 + da : _rot0);
  }

  void _down(PointerDownEvent e) {
    if (_isPen(e)) {
      c.stylusSeen = true;
      if (_drawPointer != null) return;
      _startDraw(e);
      return;
    }
    if (e.kind == PointerDeviceKind.mouse) {
      if ((e.buttons & (kSecondaryMouseButton | kMiddleMouseButton)) != 0 ||
          HardwareKeyboard.instance.logicalKeysPressed.contains(LogicalKeyboardKey.space)) {
        _panPointer = e.pointer;
        _panLast = e.localPosition;
        return;
      }
      _startDraw(e);
      return;
    }
    // Dita (o trackpad usato come tocco)
    _touches[e.pointer] = e.localPosition;
    if (_touches.length == 2) {
      if (_drawPointer != null && !_isPenPointerActive) {
        c.cancelInput();
        c.interacting.value = false;
        _drawPointer = null;
      }
      _panPointer = null;
      _beginPinch();
    } else if (_touches.length == 1) {
      // con lo spirografo e le macchine da disegno un dito gira sempre la
      // manovella (due dita spostano e ingrandiscono il foglio)
      final macchina = c.tool == EditorTool.spiro || c.tool == EditorTool.machine;
      if ((c.penOnly && !macchina) || _drawPointer != null) {
        _panPointer = e.pointer;
        _panLast = e.localPosition;
      } else {
        _startDraw(e);
      }
    }
  }

  bool _penDrawing = false;
  bool get _isPenPointerActive => _penDrawing;

  void _move(PointerMoveEvent e) {
    if (e.pointer == _drawPointer) {
      _downMoved = math.max(_downMoved, (e.localPosition - _downPos).distance);
      if (_isPen(e)) _penDrawing = true;
      c.moveInput(e.localPosition, c.pressureOf(e));
      return;
    }
    if (_touches.containsKey(e.pointer)) {
      _touches[e.pointer] = e.localPosition;
      if (_pinching && _touches.length >= 2) {
        _updatePinch();
        return;
      }
    }
    if (e.pointer == _panPointer) {
      c.panBy(e.localPosition - _panLast);
      _panLast = e.localPosition;
    }
  }

  void _up(PointerUpEvent e) {
    if (e.pointer == _drawPointer) {
      final tap = _downMoved < 8 && DateTime.now().difference(_downTime).inMilliseconds < 350;
      c.endInput(e.localPosition, tap: tap);
      c.interacting.value = false;
      _drawPointer = null;
      _penDrawing = false;
    }
    final wasPinch = _pinching && _touches.containsKey(e.pointer);
    _touches.remove(e.pointer);
    if (wasPinch && _touches.length < 2) {
      _pinching = false;
      if (!_pinchMoved &&
          DateTime.now().difference(_pinchTime).inMilliseconds < 300 &&
          c.app.settings.twoFingerUndo) {
        c.undo();
      }
      _panPointer = null;
    }
    if (e.pointer == _panPointer) _panPointer = null;
  }

  void _cancel(PointerCancelEvent e) {
    if (e.pointer == _drawPointer) {
      c.cancelInput();
      c.interacting.value = false;
      _drawPointer = null;
      _penDrawing = false;
    }
    _touches.remove(e.pointer);
    if (_touches.length < 2) _pinching = false;
    if (e.pointer == _panPointer) _panPointer = null;
  }

  void _signal(PointerSignalEvent e) {
    if (e is PointerScrollEvent) {
      if (HardwareKeyboard.instance.isShiftPressed) {
        c.panBy(-e.scrollDelta);
      } else {
        c.zoomAt(e.localPosition, math.exp(-e.scrollDelta.dy / 400));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, cons) {
      c.layout(Size(cons.maxWidth, cons.maxHeight));
      return MouseRegion(
        cursor: SystemMouseCursors.precise,
        onExit: (_) => c.setHover(null),
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _down,
          onPointerMove: _move,
          onPointerUp: _up,
          onPointerCancel: _cancel,
          onPointerHover: (e) => c.setHover(e.localPosition),
          onPointerSignal: _signal,
          onPointerPanZoomStart: (e) {
            _pzLastPan = Offset.zero;
            _pzLastScale = 1;
          },
          onPointerPanZoomUpdate: (e) {
            c.panBy(e.pan - _pzLastPan);
            _pzLastPan = e.pan;
            final f = e.scale / _pzLastScale;
            _pzLastScale = e.scale;
            if ((f - 1).abs() > 1e-4) c.zoomAt(e.localPosition, f);
          },
          child: CustomPaint(
            painter: CanvasPainter(c),
            size: Size.infinite,
          ),
        ),
      );
    });
  }
}

class CanvasPainter extends CustomPainter {
  final EditorController c;
  CanvasPainter(this.c) : super(repaint: c.repaint);

  @override
  void paint(Canvas canvas, Size size) {
    final doc = c.doc;
    final tex = c.app.textures;
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = RadialGradient(
            radius: 1.0,
            colors: Studio.fondoTavolo,
          ).createShader(Offset.zero & size));
    canvas.save();
    c.applyView(canvas);
    final r = doc.rect;
    canvas.drawRect(
      r.shift(Offset(0, 3 / c.scale)),
      Paint()
        ..color = Studio.isLight ? const Color(0x55000000) : const Color(0x99000000)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 14 / c.scale),
    );
    canvas.clipRect(r);
    final fq = c.scale < 1 ? FilterQuality.medium : FilterQuality.low;
    final ip = Paint()..filterQuality = fq;
    final paper = doc.paperImage;
    if (paper != null) canvas.drawImage(paper, Offset.zero, ip);
    final lines = doc.linesVisible ? doc.lines : null;
    if (lines != null && doc.linePlacement == LinePlacement.below) {
      canvas.drawImage(lines, Offset.zero, ip);
    }
    for (var i = 0; i < doc.layers.length; i++) {
      final layer = doc.layers[i];
      if (doc.animazione) {
        if (c.animPlaying) {
          if (i == c.animIndex % doc.layers.length) canvas.drawImage(layer.image, Offset.zero, ip);
          continue;
        }
        if (i != doc.active) {
          // carta velina: i fotogrammi vicini in trasparenza, rossi prima e verdi dopo
          final dist = i - doc.active;
          if (dist.abs() <= doc.cipolla) {
            final a = 0.38 / dist.abs();
            final tinta = dist < 0 ? const Color(0xFFD1495B) : const Color(0xFF2A9D8F);
            canvas.saveLayer(r, Paint()..color = Color.fromRGBO(0, 0, 0, a));
            canvas.drawImage(layer.image, Offset.zero, ip);
            canvas.drawRect(r, Paint()
              ..color = tinta
              ..blendMode = BlendMode.srcATop);
            canvas.restore();
          }
          continue;
        }
      } else if (i != doc.active) {
        if (layer.visible) canvas.drawImage(layer.image, Offset.zero, layer.drawPaint..filterQuality = fq);
        continue;
      }
      // livello attivo: con i tratti in corso, fuso come gli altri
      canvas.saveLayer(
          r, doc.animazione ? Paint() : (layer.visible ? layer.drawPaint : (Paint()..color = const Color(0x00000000))));
      final reg = c.regolazioni;
      canvas.drawImage(layer.image, Offset.zero, reg == null ? ip : (Paint()
        ..filterQuality = fq
        ..colorFilter = reg.filtro));
      for (final op in List<PaintOp>.of(doc.pending)) {
        op.paint(canvas, tex);
      }
      c.floating?.paint(canvas, tex);
      final tb = c.anteprimaTimbro;
      if (tb != null) {
        if (c.symmetryActive) {
          for (final t in c.symTransforms) {
            canvas.save();
            canvas.transform(t);
            tb.paint(canvas, tex);
            canvas.restore();
          }
        } else {
          tb.paint(canvas, tex);
        }
      }
      final lotto = c.machineBatchImage;
      if (lotto != null) canvas.drawImage(lotto, Offset.zero, ip);
      for (final s in c.machineBatch) {
        drawStroke(canvas, s, tex);
      }
      final cur = c.current;
      if (cur != null) {
        if (c.tool == EditorTool.machine && c.machineRepeating) {
          for (final t in c.machine.repeatTransforms()) {
            canvas.save();
            canvas.transform(t);
            drawStroke(canvas, cur, tex);
            canvas.restore();
          }
        } else if (c.symmetryActive && c.tool == EditorTool.brush) {
          for (final t in c.symTransforms) {
            canvas.save();
            canvas.transform(t);
            drawStroke(canvas, cur, tex);
            canvas.restore();
          }
        } else {
          drawStroke(canvas, cur, tex);
        }
      }
      canvas.restore();
    }
    c.guide.disegna(canvas, r, c.scale, const Color(0xFF2E6FE0));
    if (c.symmetryActive) {
      final axis = Paint()
        ..strokeWidth = 1.5 / c.scale
        ..color = const Color(0x664A7BD9);
      for (final (a, b) in symmetryAxes(c.symmetry, r, spicchi: c.spicchi)) {
        canvas.save();
        canvas.clipRect(r);
        canvas.drawLine(a, b, axis);
        canvas.restore();
      }
      canvas.drawCircle(r.center, 5 / c.scale, Paint()..color = const Color(0x994A7BD9));
    }
    if (lines != null && doc.linePlacement == LinePlacement.above) {
      canvas.drawImage(
          lines,
          Offset.zero,
          Paint()
            ..filterQuality = fq
            ..blendMode = BlendMode.multiply);
    }
    final ref = c.ref;
    if (ref.loaded) {
      final rr = ref.fitIn(r);
      if (ref.overlay) ref.paintImage(canvas, rr, opacity: ref.opacity);
      ref.paintGrid(canvas, rr, width: 2 / c.scale);
    }
    final lesson = c.lesson;
    if (lesson != null && c.lessonGuide) {
      final op = c.lessonOpacity;
      canvas.saveLayer(r, Paint()..color = Color.fromRGBO(0, 0, 0, op));
      paintLesson(
        canvas,
        lesson,
        c.lessonStep,
        r.deflate(math.min(r.width, r.height) * 0.04),
        past: const Color(0xFF9A948C),
        current: const Color(0xFF1F6FE0),
        width: 5,
      );
      canvas.restore();
    }
    canvas.restore();

    canvas.save();
    c.applyView(canvas);
    _paintSelection(canvas);
    _paintFillDrag(canvas);
    _paintPunti(canvas);
    canvas.restore();
    if (c.tool == EditorTool.spiro && c.spiroGuideVisible) _paintSpiro(canvas);
    if (c.tool == EditorTool.machine && c.machineGuideVisible) {
      canvas.save();
      c.applyView(canvas);
      c.machine.paintGuide(canvas, 1 / c.scale, c.scale);
      c.machine.paintControls(canvas, 1 / c.scale, c.machineHandleActive, c.machineLocked);
      canvas.restore();
    }
    _paintCursor(canvas);
  }

  void _outline(Canvas canvas, Path p) {
    final w = 1 / c.scale;
    canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5 * w
          ..color = const Color(0xCCFFFFFF));
    // tratteggio
    final dash = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 * w
      ..color = const Color(0xFF2E6FE0);
    for (final m in p.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 12 * w) {
        canvas.drawPath(m.extractPath(d, math.min(d + 7 * w, m.length)), dash);
      }
    }
  }

  void _paintPunti(Canvas canvas) {
    if (c.guideOpen && c.guide.tipo.prospettiva) {
      for (final p in c.guide.punti) {
        final rr = (c.modificaPunti ? 14 : 9) / c.scale;
        canvas.drawCircle(p, rr, Paint()..color = const Color(0xFFFFFFFF));
        canvas.drawCircle(
            p,
            rr,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3 / c.scale
              ..color = const Color(0xFF2E6FE0));
        canvas.drawCircle(p, 3 / c.scale, Paint()..color = const Color(0xFF2E6FE0));
      }
    }
  }

  void _paintFillDrag(Canvas canvas) {
    final a = c.fillDragStart, b = c.fillDragEnd;
    if (a == null || b == null) return;
    final w = 1 / c.scale;
    final cols = c.coloriSfumatura() ?? [c.color];
    final line = Paint()
      ..strokeWidth = 3 * w
      ..strokeCap = StrokeCap.round
      ..shader = shaderSfumatura(TipoSfumatura.lineare, a, b, cols);
    canvas.drawLine(a, b, Paint()
      ..strokeWidth = 6 * w
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xCCFFFFFF));
    canvas.drawLine(a, b, line);
    for (final (p, col) in [(a, cols.first), (b, cols.last)]) {
      canvas.drawCircle(p, 9 * w, Paint()..color = const Color(0xFFFFFFFF));
      canvas.drawCircle(p, 6.5 * w, Paint()..color = col.withValues(alpha: 1));
    }
    if (c.sfTipo == TipoSfumatura.radiale || c.sfTipo == TipoSfumatura.conica) {
      canvas.drawCircle(
          a,
          (b - a).distance,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5 * w
            ..color = const Color(0x992E6FE0));
    }
  }

  void _paintSelection(Canvas canvas) {
    final pre = c.selectionPreview;
    if (pre != null) {
      canvas.drawPath(pre, Paint()..color = const Color(0x182E6FE0));
      _outline(canvas, pre);
    }
    final f = c.floating;
    if (f == null) return;
    final w = 1 / c.scale;
    final cs = f.corners;
    _outline(canvas, Path()..addPolygon(cs, true));
    final top = (cs[0] + cs[1]) / 2;
    final rh = f.rotationHandle(c.rotationGap);
    canvas.drawLine(top, rh, Paint()
      ..strokeWidth = 1.6 * w
      ..color = const Color(0xFF2E6FE0));
    final fill = Paint()..color = const Color(0xFFFFFFFF);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * w
      ..color = const Color(0xFF2E6FE0);
    for (final p in cs) {
      canvas.drawCircle(p, 7 * w, fill);
      canvas.drawCircle(p, 7 * w, ring);
    }
    canvas.drawCircle(rh, 9 * w, Paint()..color = const Color(0xFF2E6FE0));
    final arrow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 * w
      ..color = const Color(0xFFFFFFFF);
    canvas.drawArc(Rect.fromCircle(center: rh, radius: 4.5 * w), -2.6, 4.2, false, arrow);
  }

  static final Map<String, TextPainter> _labels = {};

  void _label(Canvas canvas, String text, Offset center, double size, Color color) {
    final key = '$text|${size.toStringAsFixed(1)}|${color.toARGB32()}';
    final tp = _labels.putIfAbsent(key, () {
      if (_labels.length > 400) _labels.clear();
      return TextPainter(
        text: TextSpan(text: text, style: TextStyle(color: color, fontSize: size, fontWeight: FontWeight.w700)),
        textDirection: TextDirection.ltr,
      )..layout();
    });
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  void _paintSpiro(Canvas canvas) {
    final rig = c.spiro;
    final tr = rig.track;
    final px = 1 / c.scale;
    final pitch = rig.pitch;
    final side = rig.side;
    canvas.save();
    c.applyView(canvas);

    // ---------------- pezzo fisso (anello, barra, ruota fissa)
    const plastic = Color(0xFF4F7BD9);
    final L = tr.length;
    final teethPath = Path();
    final steps = (L * 10).round();
    for (var i = 0; i <= steps; i++) {
      final u = i / steps * L;
      final t = tr.at(u);
      final nx = math.sin(t.theta), ny = -math.cos(t.theta);
      final amp = 0.32 * math.cos(2 * math.pi * u) * side;
      final p = rig.map(t.x + nx * amp, t.y + ny * amp);
      if (i == 0) {
        teethPath.moveTo(p.dx, p.dy);
      } else {
        teethPath.lineTo(p.dx, p.dy);
      }
    }
    teethPath.close();
    final bodyPaint = Paint()..color = plastic.withAlpha(52);
    final edgePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4 * px
      ..color = plastic.withAlpha(190);
    if (rig.fixed.inside) {
      final R = rig.fixed.teeth / (2 * math.pi);
      final outer = Path()..addOval(Rect.fromCircle(center: rig.center, radius: (R + 3.4) * pitch));
      final ring = Path.combine(PathOperation.difference, outer, teethPath);
      canvas.drawPath(ring, bodyPaint);
      canvas.drawPath(outer, edgePaint);
    } else {
      canvas.drawPath(teethPath, bodyPaint);
    }
    canvas.drawPath(teethPath, edgePaint);

    // tacche e numeri sul pezzo fisso (lato opposto alla ruota)
    final tick = Paint()
      ..strokeWidth = 1.1 * px
      ..color = plastic.withAlpha(200);
    final fontPx = pitch * 0.62;
    final showNumbers = fontPx * c.scale >= 7;
    for (var k = 0; k < rig.fixed.teeth; k++) {
      final t = tr.at(k.toDouble());
      final nx = -math.sin(t.theta) * side, ny = math.cos(t.theta) * side; // verso il corpo del pezzo
      final len = k % 8 == 0 ? 1.3 : (k % 4 == 0 ? 0.9 : 0.55);
      canvas.drawLine(rig.map(t.x + nx * 0.55, t.y + ny * 0.55), rig.map(t.x + nx * (0.55 + len), t.y + ny * (0.55 + len)),
          tick);
      if (showNumbers && k % 8 == 0) {
        _label(canvas, '$k', rig.map(t.x + nx * 2.45, t.y + ny * 2.45), fontPx, const Color(0xFF2F4F9A));
      }
    }

    // punto di contatto
    final tc = tr.at(rig.s);
    final cnx = -math.sin(tc.theta) * side, cny = math.cos(tc.theta) * side;
    final tip = rig.map(tc.x + cnx * 0.4, tc.y + cny * 0.4);
    final base1 = rig.map(tc.x + cnx * 1.3 - cny * 0.45, tc.y + cny * 1.3 + cnx * 0.45);
    final base2 = rig.map(tc.x + cnx * 1.3 + cny * 0.45, tc.y + cny * 1.3 - cnx * 0.45);
    canvas.drawPath(
        Path()
          ..moveTo(tip.dx, tip.dy)
          ..lineTo(base1.dx, base1.dy)
          ..lineTo(base2.dx, base2.dy)
          ..close(),
        Paint()..color = const Color(0xFFE53935));

    // maniglia centrale
    canvas.drawCircle(
        rig.center,
        9 * px,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * px
          ..color = plastic);
    canvas.drawLine(rig.center - Offset(14 * px, 0), rig.center + Offset(14 * px, 0), tick);
    canvas.drawLine(rig.center - Offset(0, 14 * px), rig.center + Offset(0, 14 * px), tick);

    // ---------------- ruota
    const wheelColor = Color(0xFFF08A24);
    final w = rig.wheelAt(rig.s);
    final rr = rig.r * pitch;
    final wt = rig.wheelTeeth;
    final wheelPath = Path();
    final wsteps = wt * 8;
    for (var i = 0; i <= wsteps; i++) {
      final a = w.angle + i / wsteps * 2 * math.pi;
      final rad = rr + 0.32 * pitch * math.cos(wt * (a - w.angle) + math.pi);
      final p = w.center + Offset(math.cos(a), math.sin(a)) * rad;
      if (i == 0) {
        wheelPath.moveTo(p.dx, p.dy);
      } else {
        wheelPath.lineTo(p.dx, p.dy);
      }
    }
    wheelPath.close();
    canvas.drawPath(wheelPath, Paint()..color = wheelColor.withAlpha(60));
    canvas.drawPath(
        wheelPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4 * px
          ..color = wheelColor.withAlpha(210));
    // tacche della ruota: zero (triangolo) e quarti
    final markPaint = Paint()
      ..strokeWidth = 1.6 * px
      ..color = const Color(0xFF8A4300);
    for (var q = 0; q < 4; q++) {
      final a = w.angle + q * math.pi / 2;
      final dir = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(w.center + dir * (rr - 1.4 * pitch), w.center + dir * (rr - 0.5 * pitch), markPaint);
    }
    final z = Offset(math.cos(w.angle), math.sin(w.angle));
    final zp = Offset(-z.dy, z.dx);
    final zTip = w.center + z * (rr - 0.45 * pitch);
    canvas.drawPath(
        Path()
          ..moveTo(zTip.dx, zTip.dy)
          ..lineTo((w.center + z * (rr - 1.4 * pitch) + zp * 0.45 * pitch).dx,
              (w.center + z * (rr - 1.4 * pitch) + zp * 0.45 * pitch).dy)
          ..lineTo((w.center + z * (rr - 1.4 * pitch) - zp * 0.45 * pitch).dx,
              (w.center + z * (rr - 1.4 * pitch) - zp * 0.45 * pitch).dy)
          ..close(),
        Paint()..color = const Color(0xFF8A4300));
    if (showNumbers) {
      _label(canvas, '$wt', w.center, pitch * 0.9, const Color(0xFF8A4300));
    }

    // fori a spirale, numerati e selezionabili
    final holes = rig.holes;
    final holeR = math.max(2.6 * px, 0.19 * pitch);
    final labelEvery = pitch * c.scale >= 14 ? 1 : (pitch * c.scale >= 8 ? 5 : 0);
    final sel = rig.hole.clamp(0, holes.length - 1);
    for (var i = 0; i < holes.length; i++) {
      final p = rig.holePosition(i, rig.s, w);
      final isSel = i == sel;
      canvas.drawCircle(p, holeR, Paint()..color = isSel ? const Color(0xFFD50000) : const Color(0xCCFFFFFF));
      canvas.drawCircle(
          p,
          holeR,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1 * px
            ..color = const Color(0xFF8A4300));
      if (isSel) {
        canvas.drawCircle(
            p,
            holeR * 1.8,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2 * px
              ..color = const Color(0xFFD50000));
      }
      if (labelEvery > 0 && (i % labelEvery == 0 || isSel)) {
        final a = w.angle + rig.holeAngle(i);
        final off = Offset(math.cos(a), math.sin(a)) * (holeR + pitch * 0.34);
        _label(canvas, '${i + 1}', p + off, pitch * 0.38, const Color(0xFF8A4300));
      }
    }
    canvas.restore();
  }

  void _paintCursor(Canvas canvas) {
    final h = c.hover;
    if (h == null || c.tool != EditorTool.brush) return;
    final r = math.max(2.0, c.size * c.scale / 2);
    canvas.drawCircle(
        h,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = const Color(0x99FFFFFF));
    canvas.drawCircle(
        h,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0xAA000000));
  }

  @override
  bool shouldRepaint(covariant CanvasPainter oldDelegate) => oldDelegate.c != c;
}
