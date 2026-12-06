import 'dart:convert';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

class BookExcelImportService {
  BookExcelImportService._();
  static final instance = BookExcelImportService._();
  static const _uuid = Uuid();

  static const fields = <String>[
    'ID','Название','Автор','Описание','Жанры','Теги','Статус','Оценка',
    'Впечатления','Начало чтения','Завершение','Всего страниц',
    'Текущая страница','Избранное','Дата создания','Дата обновления',
    'Серия / цикл','№ в серии','Формат','Источник',
  ];

  Future<int> importRecords(Transaction txn, List<Map<String,Object?>> records) async {
    final existing = await txn.query('book_entries');
    final ids = existing.map((r)=>r['id']?.toString() ?? '').toSet();
    String sig(String t,String a)=>'${t.trim().toLowerCase().replaceAll('ё','е')}|${a.trim().toLowerCase().replaceAll('ё','е')}';
    final signatures = existing.map((r)=>sig(r['title']?.toString() ?? '',r['authors']?.toString() ?? '')).toSet();
    String str(Map<String,Object?> r,String k)=>r[k]?.toString().trim() ?? '';
    Object? val(Map<String,Object?> r,String k)=>r[k];
    double? numVal(Object? v)=>v is num?v.toDouble():double.tryParse(v?.toString().replaceAll(',','.').trim() ?? '');
    int? intVal(Object? v)=>numVal(v)?.round();
    String? dateVal(Object? v) {
      if(v==null || v.toString().trim().isEmpty)return null;
      if(v is DateTime)return v.toIso8601String();
      if(v is double)return DateTime.fromMillisecondsSinceEpoch(((v-25569)*86400000).round(),isUtc:true).toLocal().toIso8601String();
      final s=v.toString().trim(), d=DateTime.tryParse(s);
      if(d!=null)return d.toIso8601String();
      final m=RegExp(r'^(\d{1,2})[./-](\d{1,2})[./-](\d{4})$').firstMatch(s);
      return m==null?null:DateTime(int.parse(m.group(3)!),int.parse(m.group(2)!),int.parse(m.group(1)!)).toIso8601String();
    }
    bool boolVal(Object? v) {
      if(v is bool)return v; if(v is num)return v!=0;
      return const ['да','true','1','yes','избранное','❤️'].contains(v?.toString().trim().toLowerCase() ?? '');
    }
    var count=0;
    for(final r in records) {
      final title=str(r,'Название'); if(title.isEmpty)continue;
      final author=str(r,'Автор'), signature=sig(title,author), sourceId=str(r,'ID');
      if((sourceId.isNotEmpty && ids.contains(sourceId)) || signatures.contains(signature))continue;
      final now=DateTime.now().toIso8601String(), id=sourceId.isNotEmpty?sourceId:_uuid.v4();
      final rawTags=val(r,'Теги');
      final tags=rawTags is List?jsonEncode(rawTags):jsonEncode(rawTags==null||rawTags.toString().trim().isEmpty?[]:rawTags.toString().split(RegExp(r'[,;]')).map((e)=>e.trim()).where((e)=>e.isNotEmpty).toList());
      final status=str(r,'Статус').toLowerCase();
      await txn.insert('book_entries',{
        'id':id,'title':title,'authors':author,'description':str(r,'Описание'),
        'cover_path':null,'genre':str(r,'Жанры'),'tags':tags,
        'status':status=='reading'||status.contains('читаю')?'reading':status=='completed'||status.contains('прочитан')?'completed':'planned',
        'rating':numVal(val(r,'Оценка')),'review':str(r,'Впечатления'),
        'started_at':dateVal(val(r,'Начало чтения')),'finished_at':dateVal(val(r,'Завершение')),
        'page_count':intVal(val(r,'Всего страниц')),'current_page':intVal(val(r,'Текущая страница'))??0,
        'is_favorite':boolVal(val(r,'Избранное'))?1:0,
        'created_at':dateVal(val(r,'Дата создания'))??now,'updated_at':dateVal(val(r,'Дата обновления'))??now,
        'series_name':str(r,'Серия / цикл'),'series_number':numVal(val(r,'№ в серии')),
        'book_format':str(r,'Формат'),'source_name':str(r,'Источник'),
      },conflictAlgorithm:ConflictAlgorithm.ignore);
      ids.add(id); signatures.add(signature); count++;
    }
    return count;
  }
}