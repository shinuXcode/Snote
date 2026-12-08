import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snote/canvas_engine/models/pen_config.dart';
import 'package:snote/ui/snote_tool_glyph.dart';

void main() {
  testWidgets('writing tool glyphs render as background-free vector icons', (tester) async {
    const tools = <CanvasTool>[
      CanvasTool.ballpoint,
      CanvasTool.fountain,
      CanvasTool.pencil,
      CanvasTool.highlighter,
      CanvasTool.marker,
      CanvasTool.brush,
      CanvasTool.eraser,
      CanvasTool.pixelEraser,
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Wrap(
            children: tools
                .map((tool) => SnoteToolGlyph(
                      tool: tool,
                      color: Colors.black,
                      size: 24,
                    ))
                .toList(),
          ),
        ),
      ),
    );

    expect(find.byType(SnoteToolGlyph), findsNWidgets(tools.length));
    expect(
      find.descendant(
        of: find.byType(SnoteToolGlyph),
        matching: find.byType(CustomPaint),
      ),
      findsNWidgets(tools.length),
    );
  });

  testWidgets('shape and action tools use recognizable Material icons', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Wrap(
            children: [
              SnoteToolGlyph(
                tool: CanvasTool.lasso,
                color: Colors.black,
                size: 24,
              ),
              SnoteToolGlyph(
                tool: CanvasTool.rectangle,
                color: Colors.black,
                size: 24,
              ),
              SnoteToolGlyph(
                tool: CanvasTool.ruler,
                color: Colors.black,
                size: 24,
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.gesture_rounded), findsOneWidget);
    expect(find.byIcon(Icons.rectangle_outlined), findsOneWidget);
    expect(find.byIcon(Icons.straighten_rounded), findsOneWidget);
  });
}
