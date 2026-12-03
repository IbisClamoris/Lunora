import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunora/core/localization/lunora_localization.dart';

void main() {
  test('all literal one-argument localization keys have English translations', () {
    final missing = <String>[];
    final callPattern = RegExp(
      r"LunoraLocalization[.]text[(]\s*'([^']*)'\s*[)]",
    );

    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final source = entity.readAsStringSync();
      for (final match in callPattern.allMatches(source)) {
        final key = match.group(1)!;
        if (!LunoraLocalization.hasEnglishTranslation(key)) {
          missing.add('${entity.path}: $key');
        }
      }
    }

    expect(
      missing,
      isEmpty,
      reason: 'Add English translations for these strings:\n${missing.join('\n')}',
    );
  });
}
