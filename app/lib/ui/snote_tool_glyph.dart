import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../canvas_engine/models/pen_config.dart';

/// Small, background-free vector glyphs for the writing tools.
class SnoteToolGlyph extends StatelessWidget {
  const SnoteToolGlyph({
    super.key,
    required this.tool,
    required this.color,
    this.size = 18,
  });

  final CanvasTool tool;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    // Keep the hand-drawn nib artwork for writing instruments, but use
    // recognizable Material icons for actions, geometry and instruments.
    if (tool.isPen ||
        tool == CanvasTool.eraser ||
        tool == CanvasTool.pixelEraser) {
      return CustomPaint(
        size: Size.square(size),
        painter: _SnoteToolGlyphPainter(tool, color),
      );
    }
    return Icon(_iconForTool(tool), size: size, color: color);
  }

  IconData _iconForTool(CanvasTool tool) {
    switch (tool) {
      case CanvasTool.lasso:
        return Icons.gesture_rounded;
      case CanvasTool.fill:
        return Icons.format_color_fill_rounded;
      case CanvasTool.line:
      case CanvasTool.dashedLine:
      case CanvasTool.dottedLine:
        return Icons.horizontal_rule_rounded;
      case CanvasTool.arrow:
      case CanvasTool.vectorArrow:
      case CanvasTool.arrowUp:
      case CanvasTool.arrowDown:
      case CanvasTool.arrowLeft:
      case CanvasTool.arrowRight:
      case CanvasTool.doubleArrow:
        return Icons.arrow_right_alt_rounded;
      case CanvasTool.rectangle:
      case CanvasTool.roundedRectangle:
      case CanvasTool.matrixGrid:
        return Icons.rectangle_outlined;
      case CanvasTool.ellipse:
      case CanvasTool.circle:
      case CanvasTool.unitCircle:
        return Icons.circle_outlined;
      case CanvasTool.triangle:
      case CanvasTool.pyramid:
        return Icons.change_history_rounded;
      case CanvasTool.diamond:
        return Icons.diamond_outlined;
      case CanvasTool.star:
        return Icons.star_outline_rounded;
      case CanvasTool.ruler:
      case CanvasTool.dimensionLine:
      case CanvasTool.divider:
        return Icons.straighten_rounded;
      case CanvasTool.compass:
      case CanvasTool.protractor:
      case CanvasTool.angle:
        return Icons.explore_outlined;
      case CanvasTool.cartesianPlane:
      case CanvasTool.coordinateAxes:
      case CanvasTool.coordinatePoint:
        return Icons.grid_4x4_rounded;
      case CanvasTool.parabola:
      case CanvasTool.sineWave:
      case CanvasTool.waveform:
      case CanvasTool.linearGraph:
      case CanvasTool.lineChart:
      case CanvasTool.areaChart:
      case CanvasTool.scatterPlot:
        return Icons.show_chart_rounded;
      case CanvasTool.histogram:
      case CanvasTool.barChart:
      case CanvasTool.pieChart:
      case CanvasTool.stackedBarChart:
      case CanvasTool.donutChart:
        return Icons.bar_chart_rounded;
      case CanvasTool.flowchartProcess:
      case CanvasTool.flowchartDecision:
      case CanvasTool.flowchartTerminator:
      case CanvasTool.flowchartInputOutput:
      case CanvasTool.flowchartDocument:
      case CanvasTool.flowchartDatabase:
      case CanvasTool.flowchartConnector:
      case CanvasTool.flowchartPreparation:
      case CanvasTool.flowchartManualInput:
      case CanvasTool.flowchartDelay:
      case CanvasTool.flowchartOffPage:
      case CanvasTool.networkGraph:
      case CanvasTool.networkNode:
      case CanvasTool.networkLink:
        return Icons.account_tree_rounded;
      case CanvasTool.tableGrid:
        return Icons.table_chart_rounded;
      case CanvasTool.checklist:
        return Icons.checklist_rounded;
      case CanvasTool.timeline:
        return Icons.timeline_rounded;
      case CanvasTool.stopwatch:
        return Icons.timer_outlined;
      case CanvasTool.thermometer:
        return Icons.device_thermostat_rounded;
      case CanvasTool.gear:
      case CanvasTool.gearTrain:
        return Icons.settings_rounded;
      case CanvasTool.magnet:
      case CanvasTool.atom:
      case CanvasTool.molecule:
      case CanvasTool.benzeneRing:
      case CanvasTool.beaker:
      case CanvasTool.testTube:
      case CanvasTool.conicalFlask:
      case CanvasTool.orbital:
      case CanvasTool.animalCell:
      case CanvasTool.plantCell:
      case CanvasTool.dnaHelix:
      case CanvasTool.neuron:
      case CanvasTool.microscope:
        return Icons.science_rounded;
      case CanvasTool.hexagon:
      case CanvasTool.octagon:
      case CanvasTool.nonagon:
      case CanvasTool.decagon:
      case CanvasTool.heptagon:
        return Icons.hexagon_outlined;
      case CanvasTool.pentagon:
      case CanvasTool.parallelogram:
      case CanvasTool.trapezoid:
        return Icons.pentagon_outlined;
      case CanvasTool.cube:
      case CanvasTool.cuboid:
      case CanvasTool.triangularPrism:
      case CanvasTool.sphere:
        return Icons.view_in_ar_outlined;
      case CanvasTool.cylinder:
      case CanvasTool.cone:
        return Icons.change_history_rounded;
      case CanvasTool.arc:
      case CanvasTool.semicircle:
      case CanvasTool.sector:
      case CanvasTool.ring:
      case CanvasTool.crescent:
        return Icons.circle_outlined;
      case CanvasTool.heart:
      case CanvasTool.heartOrgan:
        return Icons.favorite_border_rounded;
      case CanvasTool.cloud:
      case CanvasTool.cloudSymbol:
        return Icons.cloud_outlined;
      case CanvasTool.speechBubble:
      case CanvasTool.callout:
        return Icons.chat_bubble_outline_rounded;
      case CanvasTool.spring:
      case CanvasTool.waveFront:
      case CanvasTool.projectilePath:
      case CanvasTool.tangentGraph:
        return Icons.multiline_chart_rounded;
      case CanvasTool.circuitResistor:
      case CanvasTool.circuitBattery:
      case CanvasTool.capacitor:
      case CanvasTool.circuitSwitch:
      case CanvasTool.circuitLamp:
      case CanvasTool.voltageSource:
      case CanvasTool.currentSource:
      case CanvasTool.inductorSymbol:
      case CanvasTool.diodeSymbol:
      case CanvasTool.transistorSymbol:
      case CanvasTool.logicAnd:
      case CanvasTool.logicOr:
      case CanvasTool.logicNot:
      case CanvasTool.logicXor:
        return Icons.electrical_services_outlined;
      case CanvasTool.rayDiagram:
      case CanvasTool.convexLens:
      case CanvasTool.concaveLens:
      case CanvasTool.planeMirror:
      case CanvasTool.forceDiagram:
      case CanvasTool.pulley:
      case CanvasTool.lever:
      case CanvasTool.inclinedPlane:
      case CanvasTool.pendulum:
      case CanvasTool.electricField:
      case CanvasTool.magneticField:
      case CanvasTool.photonSymbol:
        return Icons.science_outlined;
      case CanvasTool.ionSymbol:
      case CanvasTool.ionicBond:
      case CanvasTool.covalentBond:
      case CanvasTool.crystalLattice:
      case CanvasTool.organicChain:
      case CanvasTool.aminoAcid:
      case CanvasTool.proteinSymbol:
        return Icons.biotech_outlined;
      case CanvasTool.leaf:
      case CanvasTool.chloroplast:
      case CanvasTool.mitochondrion:
      case CanvasTool.ribosome:
      case CanvasTool.bacteriaIcon:
      case CanvasTool.virusIcon:
      case CanvasTool.flowerIcon:
      case CanvasTool.treeIcon:
        return Icons.biotech_rounded;
      case CanvasTool.bracket:
      case CanvasTool.bracketLeft:
      case CanvasTool.bracketRight:
      case CanvasTool.braceLeft:
      case CanvasTool.braceRight:
      case CanvasTool.numberLine:
      case CanvasTool.equalsSign:
      case CanvasTool.notEqualSign:
      case CanvasTool.approximateEqual:
      case CanvasTool.greaterThanSign:
      case CanvasTool.lessThanSign:
      case CanvasTool.plusMinus:
      case CanvasTool.infinitySymbol:
      case CanvasTool.integralSymbol:
      case CanvasTool.sigmaSymbol:
      case CanvasTool.deltaSymbol:
      case CanvasTool.thetaSymbol:
      case CanvasTool.omegaSymbol:
      case CanvasTool.squareRootSymbol:
      case CanvasTool.fractionBar:
      case CanvasTool.summationSymbol:
      case CanvasTool.derivativeSymbol:
        return Icons.functions_rounded;
      case CanvasTool.documentStack:
        return Icons.description_outlined;
      case CanvasTool.databaseCylinder:
        return Icons.storage_outlined;
      case CanvasTool.serverRack:
        return Icons.dns_outlined;
      case CanvasTool.vennDiagram:
        return Icons.hub_outlined;
      case CanvasTool.wifiSymbol:
        return Icons.wifi_rounded;
      case CanvasTool.batterySymbol:
        return Icons.battery_full_rounded;
        return Icons.settings_outlined;
        return Icons.timer_outlined;
        return Icons.thermostat_outlined;
      case CanvasTool.customPolygon:
        return Icons.hexagon_outlined;
      case CanvasTool.cross:
      case CanvasTool.plus:
        return Icons.add_rounded;
      case CanvasTool.curlyBrace:
        return Icons.functions_rounded;
      case CanvasTool.cubicGraph:
      case CanvasTool.exponentialGraph:
      case CanvasTool.logarithmicGraph:
      case CanvasTool.ellipseAxes:
      case CanvasTool.vectorField:
      case CanvasTool.zigzag:
        return Icons.show_chart_rounded;
      case CanvasTool.polarGraph:
      case CanvasTool.circleGraph:
        return Icons.pie_chart_outline_rounded;
      case CanvasTool.hexagram:
      case CanvasTool.pentagram:
        return Icons.star_outline_rounded;
      case CanvasTool.curvedArrow:
        return Icons.reply_rounded;
      case CanvasTool.lightningBolt:
        return Icons.bolt_outlined;
      case CanvasTool.crescentMoon:
        return Icons.nights_stay_outlined;
      case CanvasTool.sunSymbol:
        return Icons.wb_sunny_outlined;
      case CanvasTool.doubleChevron:
        return Icons.keyboard_double_arrow_right_rounded;
      case CanvasTool.chevron:
        return Icons.chevron_right_rounded;
      case CanvasTool.groundSymbol:
        return Icons.power_rounded;
      case CanvasTool.weightSymbol:
        return Icons.fitness_center_rounded;
      case CanvasTool.atomNucleus:
      case CanvasTool.electronOrbit:
        return Icons.science_outlined;
      case CanvasTool.moleculeChain:
        return Icons.hub_outlined;
      case CanvasTool.cellMembrane:
      case CanvasTool.brainIcon:
      case CanvasTool.lungIcon:
      case CanvasTool.bloodCell:
        return Icons.biotech_outlined;
      case CanvasTool.sticker:
        return Icons.sticky_note_2_outlined;
      default:
        return tool.isShape ? Icons.category_outlined : Icons.build_outlined;
    }
  }
}

class _SnoteToolGlyphPainter extends CustomPainter {
  const _SnoteToolGlyphPainter(this.tool, this.color);

  final CanvasTool tool;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width, size.height) / 24;
    canvas.save();
    canvas.translate((size.width - 24 * scale) / 2, (size.height - 24 * scale) / 2);
    canvas.scale(scale);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final fill = Paint()
      ..color = color.withValues(alpha: .16)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    void line(Offset a, Offset b, [Paint? paint]) => canvas.drawLine(a, b, paint ?? stroke);
    void polygon(List<Offset> points, {bool filled = false}) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final point in points.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      path.close();
      canvas.drawPath(path, filled ? fill : stroke);
      if (filled) canvas.drawPath(path, stroke);
    }

    switch (tool) {
      case CanvasTool.fountain:
        polygon(const <Offset>[
          Offset(12, 2.5), Offset(5.5, 14), Offset(12, 21.5), Offset(18.5, 14),
        ], filled: true);
        line(const Offset(12, 4), const Offset(12, 19));
        canvas.drawCircle(const Offset(12, 11), 1.25, fill);
        line(const Offset(8, 15), const Offset(16, 15));
        break;
      case CanvasTool.ballpoint:
        canvas.save();
        canvas.translate(12, 12);
        canvas.rotate(-math.pi / 4);
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(8, -7, 8, 15), const Radius.circular(2.5)),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(8, -7, 8, 15), const Radius.circular(2.5)),
          stroke,
        );
        polygon(const <Offset>[Offset(8, 8), Offset(16, 8), Offset(12, 13)]);
        line(const Offset(10.5, -7), const Offset(10.5, -9));
        line(const Offset(13.5, -7), const Offset(13.5, -9));
        canvas.restore();
        break;
      case CanvasTool.pencil:
        canvas.save();
        canvas.translate(12, 12);
        canvas.rotate(-math.pi / 4);
        polygon(const <Offset>[
          Offset(12, -10), Offset(16, -6), Offset(16, 7), Offset(12, 12),
          Offset(8, 7), Offset(8, -6),
        ], filled: true);
        line(const Offset(8, -6), const Offset(16, -6));
        line(const Offset(8, 7), const Offset(16, 7));
        canvas.restore();
        break;
      case CanvasTool.highlighter:
        canvas.save();
        canvas.translate(12, 12);
        canvas.rotate(-math.pi / 4);
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(6, -9, 12, 15), const Radius.circular(2)),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(6, -9, 12, 15), const Radius.circular(2)),
          stroke,
        );
        line(const Offset(6, 2), const Offset(18, 2));
        polygon(const <Offset>[Offset(6, 6), Offset(18, 6), Offset(15, 10), Offset(9, 10)]);
        canvas.restore();
        break;
      case CanvasTool.marker:
        canvas.save();
        canvas.translate(12, 12);
        canvas.rotate(-math.pi / 4);
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(7, -9, 10, 18), const Radius.circular(3)),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(7, -9, 10, 18), const Radius.circular(3)),
          stroke,
        );
        line(const Offset(7, 4), const Offset(17, 4));
        canvas.restore();
        break;
      case CanvasTool.brush:
        line(const Offset(6, 18), const Offset(16, 8));
        line(const Offset(4, 20), const Offset(8, 16));
        polygon(const <Offset>[Offset(15, 8), Offset(18, 3), Offset(21, 6), Offset(17, 11)], filled: true);
        canvas.drawCircle(const Offset(5, 19), 1.4, fill);
        break;
      case CanvasTool.eraser:
      case CanvasTool.pixelEraser:
        canvas.save();
        canvas.translate(12, 12);
        canvas.rotate(-math.pi / 4);
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(5, -7, 14, 14), const Radius.circular(2.5)),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(5, -7, 14, 14), const Radius.circular(2.5)),
          stroke,
        );
        line(const Offset(12, -7), const Offset(12, 7));
        if (tool == CanvasTool.pixelEraser) {
          canvas.drawRect(const Rect.fromLTWH(6.5, -5.5, 2, 2), stroke);
          canvas.drawRect(const Rect.fromLTWH(15, 2.5, 2, 2), stroke);
        }
        canvas.restore();
        break;
      default:
        canvas.drawCircle(const Offset(12, 12), 8, stroke);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SnoteToolGlyphPainter oldDelegate) =>
      oldDelegate.tool != tool || oldDelegate.color != color;
}
