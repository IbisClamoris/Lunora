import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/import_export/models/import_result.dart';
import '../../core/import_export/services/excel_service.dart';
import '../../core/import_export/services/section_excel_import_service.dart';
import '../pages/workbook_import_preview_page.dart';
import '../../core/localization/lunora_localization.dart';

/// Opens a workbook, shows its contents, and imports the selected section only
/// after the user confirms the preview.
class SectionExcelImportLauncher {
  SectionExcelImportLauncher._();

  static Future<bool> open(BuildContext context, String sectionKey) async {
    try {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xlsm'],
      );
      if (picked == null || picked.path == null || picked.path!.isEmpty) {
        return false;
      }

      final document = await ExcelService.instance.readWorkbook(File(picked.path!));
      if (!context.mounted) return false;

      final result = await Navigator.of(context).push<ImportResult>(
        MaterialPageRoute(
          builder: (_) => WorkbookImportPreviewPage<ImportResult>(
            document: document,
            title: LunoraLocalization.text('Предпросмотр импорта'),
            onImport: () => SectionExcelImportService.instance.importWorkbook(
              sectionKey: sectionKey,
              document: document,
            ),
          ),
        ),
      );
      if (!context.mounted || result == null) return false;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(LunoraLocalization.text(result.message)),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return result.success;
    } catch (error) {
      if (!context.mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            LunoraLocalization.text('Не удалось импортировать Excel: $error'),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return false;
    }
  }
}
