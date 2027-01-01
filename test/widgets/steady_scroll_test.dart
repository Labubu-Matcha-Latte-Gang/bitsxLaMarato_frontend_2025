// The web engine builds a node anew when its scroll actions come or go, and a
// field inside it loses the focus (see e2e/prod/demo-isolation.spec.cjs).
import 'package:bitsxlamarato_frontend_2025/widgets/steady_scroll.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a view offers scrolling whether its content fits or not',
      (tester) async {
    final semantics = tester.ensureSemantics();
    final controller = SteadyScrollController();
    addTearDown(controller.dispose);
    Future<void> pump(double height, {ScrollPhysics? physics}) async {
      await tester.pumpWidget(MaterialApp(
        home: SingleChildScrollView(
          controller: controller,
          physics: physics,
          child: SizedBox(
              height: height,
              child: const Align(
                  alignment: Alignment.topLeft, child: Text('dins'))),
        ),
      ));
      await tester.pump();
    }

    bool scrolls() {
      SemanticsNode? node = tester.getSemantics(find.text('dins'));
      while (node != null) {
        final data = node.getSemanticsData();
        if (data.hasAction(SemanticsAction.scrollUp) ||
            data.hasAction(SemanticsAction.scrollDown)) {
          return true;
        }
        node = node.parent;
      }
      return false;
    }

    await pump(100);
    expect(controller.position.maxScrollExtent, 0);
    expect(scrolls(), isTrue);
    await pump(3000);
    expect(scrolls(), isTrue);
    controller.jumpTo(500);
    // Other physics make a new position, which takes the old one over.
    await pump(3000, physics: const ClampingScrollPhysics());
    await pump(3000, physics: const NeverScrollableScrollPhysics());
    expect(controller.offset, 500);
    await pump(100);
    expect(controller.offset, 0);
    expect(scrolls(), isTrue);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}
