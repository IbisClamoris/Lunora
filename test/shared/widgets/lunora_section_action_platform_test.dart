import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lunora/shared/widgets/lunora_section_action.dart';
import 'package:lunora/shared/widgets/lunora_section_header.dart';

void main() {
  testWidgets(
    'Android section actions have 48dp touch targets on compact screens',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.android),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(14),
              child: LunoraSectionHeader(
                title: 'Мои рецепты',
                subtitle: 'Коллекция блюд',
                icon: Icons.restaurant_menu,
                actions: [
                  LunoraSectionAction(
                    label: 'Поиск',
                    icon: Icons.search,
                    onPressed: () {},
                  ),
                  LunoraSectionAction(
                    label: 'Добавить',
                    icon: Icons.add,
                    onPressed: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      final buttons = find.byType(OutlinedButton);
      expect(buttons, findsNWidgets(2));
      for (var index = 0; index < 2; index++) {
        expect(
          tester.getSize(buttons.at(index)).height,
          greaterThanOrEqualTo(48),
        );
      }
    },
  );

  testWidgets('Windows section actions retain their compact desktop size', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.windows),
        home: Scaffold(
          body: LunoraSectionAction(
            label: 'Добавить',
            icon: Icons.add,
            onPressed: () {},
          ),
        ),
      ),
    );

    expect(tester.getSize(find.byType(OutlinedButton)).height, lessThan(48));
  });
}
