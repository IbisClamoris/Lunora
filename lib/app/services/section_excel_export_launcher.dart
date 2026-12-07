import 'package:flutter/material.dart';
import 'package:lunora/core/localization/lunora_localization.dart';

import '../pages/export_page.dart';
import '../../core/import_export/services/section_excel_export_service.dart';

class SectionExcelExportLauncher {
  SectionExcelExportLauncher._();

  static Future<void> open(BuildContext context, String sectionKey) async {
    try {
      final document = await SectionExcelExportService.instance.prepare(
        sectionKey,
      );
      if (!context.mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => ExportPage(document: document)),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            LunoraLocalization.text('Не удалось подготовить Excel-экспорт: $error'),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}
