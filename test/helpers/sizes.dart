// Layout check of a widget at the window sizes the design is verified at.
import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const nsSizes = [
  Size(1440, 900),
  Size(1366, 650),
  Size(768, 1024),
  Size(390, 844),
  Size(360, 740),
  Size(844, 390),
];

/// Pumps a fresh [build] at every size of [nsSizes] and fails on any
/// FlutterError, an overflow included. [act] runs after the first frame, to
/// open a dialog or the like; [check] runs last, for expectations. The app has
/// the real theme and navigator key. Nothing waits for animations to end.
Future<void> pumpAtSizes(
  WidgetTester tester,
  Widget Function() build, {
  double textScale = 1,
  Future<void> Function()? act,
  void Function(Size size)? check,
}) async {
  addTearDown(tester.view.reset);
  for (final size in nsSizes) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      navigatorKey: NavigationService.navigatorKey,
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: app!,
      ),
      home: Material(child: build()),
    ));
    await tester.pump();
    await act?.call();
    await tester.pump(const Duration(seconds: 1));
    final error = tester.takeException();
    if (error != null) {
      fail('${size.width.toInt()}x${size.height.toInt()} at text scale '
          '$textScale: $error');
    }
    check?.call(size);
  }
  await tester.pumpWidget(const SizedBox());
}
