import 'package:better_fullstack_app/quest/mobile_frame.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('desktop web preview keeps the Swapify frame measurements', (
    tester,
  ) async {
    const body = Key('body');
    final mediaSize = ValueNotifier<Size?>(null);
    addTearDown(mediaSize.dispose);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 950);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    Widget buildFrame(bool isWeb) => MaterialApp(
      home: MobileFrame(
        isWeb: isWeb,
        child: Builder(
          builder: (context) {
            mediaSize.value = MediaQuery.sizeOf(context);
            return const ColoredBox(key: body, color: Colors.white);
          },
        ),
      ),
    );

    await tester.pumpWidget(buildFrame(true));
    expect(tester.getSize(find.byKey(body)), const Size(390, 844));
    expect(mediaSize.value, const Size(390, 844));
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is ClipRRect &&
            widget.borderRadius == BorderRadius.circular(26),
      ),
      findsOneWidget,
    );

    await tester.pumpWidget(buildFrame(false));
    expect(tester.getSize(find.byKey(body)), const Size(1200, 950));
  });
}
