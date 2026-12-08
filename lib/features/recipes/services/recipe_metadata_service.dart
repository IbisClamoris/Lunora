import 'dart:convert';
import 'dart:io';

import 'package:html/parser.dart' as html_parser;
import 'package:path/path.dart' as p;

import '../../../core/storage/storage_service.dart';

class RecipeSearchResult {
  final String title;
  final String url;
  final String? imageUrl;
  final String snippet;
  final String sourceName;
  final String? mealDbId;

  const RecipeSearchResult({
    required this.title,
    required this.url,
    this.imageUrl,
    this.snippet = '',
    required this.sourceName,
    this.mealDbId,
  });
}

class ImportedRecipeIngredient {
  final String name;
  final double? quantity;
  final String unit;
  final String notes;

  const ImportedRecipeIngredient({
    required this.name,
    this.quantity,
    this.unit = '',
    this.notes = '',
  });
}

class RecipeImportData {
  final String title;
  final String description;
  final String instructions;
  final List<ImportedRecipeIngredient> ingredients;
  final int servings;
  final int? prepTimeMinutes;
  final int? cookTimeMinutes;
  final String sourceUrl;
  final String sourceName;
  final String? coverPath;

  const RecipeImportData({
    required this.title,
    this.description = '',
    this.instructions = '',
    this.ingredients = const [],
    this.servings = 2,
    this.prepTimeMinutes,
    this.cookTimeMinutes,
    required this.sourceUrl,
    required this.sourceName,
    this.coverPath,
  });
}

class RecipeMetadataService {
  RecipeMetadataService._();
  static final instance = RecipeMetadataService._();

  final HttpClient _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 15)
    ..userAgent =
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/120 Safari/537.36';

  Future<List<RecipeSearchResult>> search(String query) async {
    final clean = query.trim().replaceAll(RegExp(r'\\s+'), ' ');
    if (clean.isEmpty) return const [];

    // Structured recipe catalog first. Search engines remain as secondary
    // discovery sources, but no longer determine whether search works at all.
    final batches = await Future.wait([
      _searchTheMealDb(clean),
      _searchWithBingRss(clean),
      _searchWithHttp(clean),
      _searchWithDuckDuckGo(clean),
    ]);
    final unique = <String, RecipeSearchResult>{};
    for (final result in batches.expand((items) => items)) {
      final key = result.mealDbId != null
          ? 'themealdb:${result.mealDbId}'
          : result.url.toLowerCase().replaceFirst(RegExp(r'/$'), '');
      unique.putIfAbsent(key, () => result);
    }
    final results = unique.values.toList()
      ..sort((a, b) => _scoreRecipeResult(b, clean).compareTo(_scoreRecipeResult(a, clean)));
    return results.take(30).toList();
  }

  String _mealDbQuery(String query) {
    final normalized = query.toLowerCase().replaceAll('ё', 'е').trim();
    const translations = <String, String>{
      'сырники': 'cheese pancakes',
      'сырник': 'cheese pancakes',
      'борщ': 'borscht',
      'блины': 'pancakes',
      'блинчики': 'pancakes',
      'оладьи': 'pancakes',
      'пельмени': 'dumplings',
      'вареники': 'dumplings',
      'котлеты': 'meatballs',
      'котлета': 'meatballs',
      'пирог': 'pie',
      'пирожки': 'pastry',
      'салат': 'salad',
      'суп': 'soup',
      'курица': 'chicken',
      'говядина': 'beef',
      'свинина': 'pork',
      'рыба': 'fish',
      'картошка': 'potato',
      'картофель': 'potato',
      'макароны': 'pasta',
      'паста': 'pasta',
      'пицца': 'pizza',
      'омлет': 'omelette',
      'каша': 'porridge',
      'печенье': 'cookies',
      'торт': 'cake',
      'десерт': 'dessert',
    };
    return translations[normalized] ?? normalized;
  }

  Future<List<RecipeSearchResult>> _searchTheMealDb(String query) async {
    final translated = _mealDbQuery(query);
    final uri = Uri.https('www.themealdb.com', '/api/json/v1/1/search.php', {
      's': translated,
    });
    try {
      final request = await _client.getUrl(uri).timeout(const Duration(seconds: 12));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(const Duration(seconds: 15));
      if (response.statusCode != HttpStatus.ok) {
        stderr.writeln('TheMealDB search HTTP ${response.statusCode}');
        return const [];
      }
      final bytes = await response.fold<List<int>>([], (a, b) => a..addAll(b));
      if (bytes.isEmpty || bytes.length > 4 * 1024 * 1024) return const [];
      final decoded = jsonDecode(utf8.decode(bytes, allowMalformed: true));
      final meals = decoded is Map ? decoded['meals'] : null;
      if (meals is! List) return const [];
      final results = <RecipeSearchResult>[];
      for (final item in meals) {
        if (item is! Map) continue;
        final id = item['idMeal']?.toString();
        final title = _cleanText(item['strMeal']?.toString() ?? '');
        if (id == null || title.isEmpty) continue;
        results.add(RecipeSearchResult(
          title: title,
          url: 'https://www.themealdb.com/meal/$id',
          imageUrl: item['strMealThumb']?.toString(),
          snippet: _cleanText(item['strCategory']?.toString() ?? ''),
          sourceName: 'TheMealDB',
          mealDbId: id,
        ));
      }
      return results;
    } catch (error) {
      stderr.writeln('TheMealDB search failed: $error');
      return const [];
    }
  }

  Future<Map<String, dynamic>?> _lookupTheMealDb(String id) async {
    final uri = Uri.https('www.themealdb.com', '/api/json/v1/1/lookup.php', {
      'i': id,
    });
    final request = await _client.getUrl(uri).timeout(const Duration(seconds: 12));
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    final response = await request.close().timeout(const Duration(seconds: 15));
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('TheMealDB HTTP ${response.statusCode}', uri: uri);
    }
    final bytes = await response.fold<List<int>>([], (a, b) => a..addAll(b));
    if (bytes.isEmpty || bytes.length > 4 * 1024 * 1024) return null;
    final decoded = jsonDecode(utf8.decode(bytes, allowMalformed: true));
    final meals = decoded is Map ? decoded['meals'] : null;
    if (meals is! List || meals.isEmpty || meals.first is! Map) return null;
    return Map<String, dynamic>.from(meals.first as Map);
  }

  int _scoreRecipeResult(RecipeSearchResult result, String query) {
    final title = result.title.toLowerCase().replaceAll('ё', 'е');
    final terms = query.toLowerCase().replaceAll('ё', 'е')
        .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
        .where((word) => word.length > 2);
    var score = 0;
    for (final term in terms) {
      if (title.contains(term)) score += 3;
      if (result.snippet.toLowerCase().contains(term)) score++;
    }
    if (RegExp(r'рецепт|recipe', caseSensitive: false).hasMatch(title)) score++;
    return score;
  }

  Future<List<RecipeSearchResult>> _searchWithBingRss(String query) async {
    final uri = Uri.https('www.bing.com', '/search', {
      'q': '$query рецепт',
      'format': 'rss',
      'count': '30',
      'setlang': 'ru',
    });
    try {
      final request = await _client.getUrl(uri).timeout(const Duration(seconds: 15));
      request.headers.set(HttpHeaders.acceptHeader, 'application/rss+xml,application/xml,text/xml');
      request.headers.set(HttpHeaders.acceptLanguageHeader, 'ru-RU,ru;q=0.9,en;q=0.7');
      final response = await request.close().timeout(const Duration(seconds: 20));
      if (response.statusCode != HttpStatus.ok) return const [];
      final bytes = await response.fold<List<int>>([], (a, b) => a..addAll(b));
      if (bytes.isEmpty || bytes.length > 8 * 1024 * 1024) return const [];
      final document = html_parser.parse(utf8.decode(bytes, allowMalformed: true));
      final results = <RecipeSearchResult>[];
      final seen = <String>{};
      for (final item in document.querySelectorAll('item')) {
        final title = _cleanText(item.querySelector('title')?.text ?? '');
        final href = item.querySelector('link')?.text.trim() ?? '';
        final parsed = Uri.tryParse(href);
        if (title.length < 4 || parsed == null ||
            !{'http', 'https'}.contains(parsed.scheme)) continue;
        final host = parsed.host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
        if (host.contains('bing.com') || !seen.add(parsed.toString())) continue;
        final snippet = _cleanText(item.querySelector('description')?.text ?? '');
        results.add(RecipeSearchResult(
          title: title,
          url: parsed.toString(),
          snippet: snippet,
          sourceName: host,
        ));
        if (results.length >= 25) break;
      }
      return results;
    } catch (error) {
      stderr.writeln('Recipe Bing RSS search failed: $error');
      return const [];
    }
  }

  Future<List<RecipeSearchResult>> _searchWithHttp(String query) async {
    final searchText = '"$query" рецепт пошагово';
    final uri = Uri.https('yandex.ru', '/search/', {'text': searchText});
    try {
      final request = await _client.getUrl(uri).timeout(
        const Duration(seconds: 15),
      );
      request.headers.set(
        HttpHeaders.acceptHeader,
        'text/html,application/xhtml+xml',
      );
      request.headers.set(
        HttpHeaders.acceptLanguageHeader,
        'ru-RU,ru;q=0.9,en;q=0.7',
      );
      final response = await request.close().timeout(
        const Duration(seconds: 20),
      );
      if (response.statusCode < 200 || response.statusCode >= 400) {
        return const [];
      }
      final bytes = await response.fold<List<int>>([], (a, b) => a..addAll(b));
      if (bytes.isEmpty || bytes.length > 8 * 1024 * 1024) return const [];
      final document = html_parser.parse(
        utf8.decode(bytes, allowMalformed: true),
      );
      final cards = document.querySelectorAll(
        'li.serp-item, .serp-item, [data-cid], article',
      );
      final candidates = cards.isNotEmpty
          ? cards
          : document.querySelectorAll('a[href]');
      final tokens = query
          .toLowerCase()
          .replaceAll('ё', 'е')
          .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
          .where((token) => token.length > 2)
          .toList();
      final seen = <String>{};
      final results = <RecipeSearchResult>[];
      for (final card in candidates) {
        final link = card.localName == 'a'
            ? card
            : card.querySelector('h2 a[href], h3 a[href], a[href]');
        if (link == null) continue;
        final href = link.attributes['href']?.trim() ?? '';
        final parsed = _resolveSearchResultUrl(uri, href);
        if (parsed == null ||
            !{'http', 'https'}.contains(parsed.scheme)) continue;
        final host = parsed.host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
        if (!host.contains('.') ||
            RegExp(r'yandex\.|google\.|bing\.|duckduckgo\.').hasMatch(host) ||
            !seen.add(parsed.toString())) continue;
        final title = _cleanText(link.text);
        if (title.length < 4 || title.length > 180) continue;
        final cardText = _cleanText(card.text);
        if (RegExp(r'реклама|войти|настройки|быстрый ответ', caseSensitive: false)
            .hasMatch(cardText)) continue;
        final normalized = title.toLowerCase().replaceAll('ё', 'е');
        final matched = tokens.where(normalized.contains).length;
        final required = tokens.length <= 1 ? 1 : (tokens.length * 0.6).ceil();
        if (matched < required ||
            !RegExp(r'рецепт|приготов|ингредиент|блюдо', caseSensitive: false)
                .hasMatch('$title $cardText')) continue;
        final image = card.querySelector('img');
        final imageUrl = image?.attributes['src'] ??
            image?.attributes['data-src'];
        results.add(RecipeSearchResult(
          title: title,
          url: parsed.toString(),
          snippet: cardText.replaceFirst(title, '').trim(),
          imageUrl: imageUrl == null ? null : _absoluteUrl(uri, imageUrl),
          sourceName: host,
        ));
        if (results.length >= 30) break;
      }
      return results;
    } catch (error) {
      stderr.writeln('Recipe HTTP search failed: $error');
      return const [];
    }
  }

  Future<List<RecipeSearchResult>> _searchWithDuckDuckGo(String query) async {
    final uri = Uri.https('html.duckduckgo.com', '/html/', {'q': '$query рецепт'});
    try {
      final request = await _client.getUrl(uri).timeout(const Duration(seconds: 15));
      request.headers.set(HttpHeaders.acceptHeader, 'text/html,application/xhtml+xml');
      request.headers.set(HttpHeaders.acceptLanguageHeader, 'ru-RU,ru;q=0.9,en;q=0.7');
      final response = await request.close().timeout(const Duration(seconds: 20));
      if (response.statusCode < 200 || response.statusCode >= 400) return const [];
      final bytes = await response.fold<List<int>>([], (a, b) => a..addAll(b));
      if (bytes.isEmpty || bytes.length > 8 * 1024 * 1024) return const [];
      final document = html_parser.parse(utf8.decode(bytes, allowMalformed: true));
      final results = <RecipeSearchResult>[];
      final seen = <String>{};
      for (final card in document.querySelectorAll('.result, .web-result')) {
        final link = card.querySelector('.result__a, a.result__a, h2 a[href]');
        if (link == null) continue;
        final title = _cleanText(link.text);
        final href = link.attributes['href'] ?? '';
        final parsed = _resolveSearchResultUrl(uri, href);
        if (title.length < 4 || parsed == null || !parsed.hasScheme ||
            !{'http', 'https'}.contains(parsed.scheme)) continue;
        if (parsed.host.contains('duckduckgo.com') || !seen.add(parsed.toString())) continue;
        final snippet = _cleanText(card.querySelector('.result__snippet')?.text ?? '');
        if (!RegExp(r'рецепт|приготов|ингредиент|блюдо', caseSensitive: false)
            .hasMatch('$title $snippet')) continue;
        final image = card.querySelector('img');
        final imageUrl = image?.attributes['src'];
        results.add(RecipeSearchResult(
          title: title,
          url: parsed.toString(),
          snippet: snippet,
          imageUrl: imageUrl == null ? null : _absoluteUrl(uri, imageUrl),
          sourceName: parsed.host.replaceFirst(RegExp(r'^www\.'), ''),
        ));
        if (results.length >= 25) break;
      }
      return results;
    } catch (error) {
      stderr.writeln('Recipe DuckDuckGo search failed: $error');
      return const [];
    }
  }

  Future<RecipeImportData> importRecipe(RecipeSearchResult result) async {
    if (result.mealDbId != null) {
      final meal = await _lookupTheMealDb(result.mealDbId!);
      if (meal == null) {
        throw Exception('TheMealDB не вернул подробности рецепта');
      }
      final ingredients = <ImportedRecipeIngredient>[];
      for (var index = 1; index <= 20; index++) {
        final name = _cleanText(meal['strIngredient$index']?.toString() ?? '');
        final measure = _cleanText(meal['strMeasure$index']?.toString() ?? '');
        if (name.isEmpty) continue;
        ingredients.add(ImportedRecipeIngredient(
          name: name,
          notes: measure,
        ));
      }
      final instructions = _cleanText(
        (meal['strInstructions']?.toString() ?? '').replaceAll('\\r\\n', '\\n'),
      );
      if (ingredients.isEmpty || instructions.isEmpty) {
        throw Exception('В каталоге нет полного состава или инструкции для этого блюда');
      }
      return RecipeImportData(
        title: _cleanText(meal['strMeal']?.toString() ?? result.title),
        description: [
          meal['strCategory']?.toString(),
          meal['strArea']?.toString(),
        ].whereType<String>().where((value) => value.trim().isNotEmpty).join(' • '),
        instructions: instructions,
        ingredients: ingredients,
        servings: 2,
        sourceUrl: result.url,
        sourceName: 'TheMealDB',
        coverPath: await _downloadImage(meal['strMealThumb']?.toString()),
      );
    }
    final uri = Uri.parse(result.url);
    final document = await _getDocument(uri);
    final recipe = _findRecipeJsonLdInDocument(document);
    if (recipe == null) {
      final description =
          document
              .querySelector('meta[property="og:description"]')
              ?.attributes['content'] ??
          document
              .querySelector('meta[name="description"]')
              ?.attributes['content'] ??
          result.snippet;
      final title =
          document
              .querySelector('meta[property="og:title"]')
              ?.attributes['content'] ??
          document.querySelector('title')?.text ??
          result.title;
      final imageUrl = document
          .querySelector('meta[property="og:image"]')
          ?.attributes['content'];
      return RecipeImportData(
        title: _cleanText(title),
        description: _cleanText(description),
        sourceUrl: result.url,
        sourceName: result.sourceName,
        coverPath: await _downloadImage(
          imageUrl == null ? result.imageUrl : _absoluteUrl(uri, imageUrl),
        ),
      );
    }

    final ingredients = <ImportedRecipeIngredient>[];
    final rawIngredients = recipe['recipeIngredient'];
    if (rawIngredients is List) {
      for (final item in rawIngredients) {
        final parsed = _parseIngredient(item.toString());
        if (parsed.name.isNotEmpty) ingredients.add(parsed);
      }
    }

    final instructions = _extractInstructions(recipe['recipeInstructions']);
    final imageUrl =
        _extractImage(recipe['image']) ??
        document
            .querySelector('meta[property="og:image"]')
            ?.attributes['content'];
    final description =
        recipe['description']?.toString() ??
        document
            .querySelector('meta[property="og:description"]')
            ?.attributes['content'] ??
        '';

    return RecipeImportData(
      title: _cleanText(recipe['name']?.toString() ?? result.title),
      description: _cleanText(description),
      instructions: instructions,
      ingredients: ingredients,
      servings: _parseServings(recipe['recipeYield']),
      prepTimeMinutes: _parseDuration(recipe['prepTime']?.toString()),
      cookTimeMinutes: _parseDuration(recipe['cookTime']?.toString()),
      sourceUrl: result.url,
      sourceName: result.sourceName,
      coverPath: await _downloadImage(
        imageUrl == null ? null : _absoluteUrl(uri, imageUrl),
      ),
    );
  }

  Map<String, dynamic>? _findRecipeJsonLd(dynamic node) {
    if (node is List) {
      for (final item in node) {
        final found = _findRecipeJsonLd(item);
        if (found != null) return found;
      }
    } else if (node is Map) {
      final map = Map<String, dynamic>.from(node);
      final type = map['@type'];
      if ((type == 'Recipe') || (type is List && type.contains('Recipe'))) {
        return map;
      }
      final graph = map['@graph'];
      if (graph != null) {
        final found = _findRecipeJsonLd(graph);
        if (found != null) return found;
      }
      for (final value in map.values) {
        if (value is Map || value is List) {
          final found = _findRecipeJsonLd(value);
          if (found != null) return found;
        }
      }
    }
    return null;
  }

  Map<String, dynamic>? _findRecipeJsonLdInDocument(dynamic document) {
    for (final script in document.querySelectorAll(
      'script[type="application/ld+json"]',
    )) {
      final raw = script.text.trim();
      if (raw.isEmpty) continue;
      try {
        final decoded = jsonDecode(raw);
        final found = _findRecipeJsonLd(decoded);
        if (found != null) return found;
      } catch (_) {}
    }
    return null;
  }

  String _extractInstructions(dynamic value) {
    final parts = <String>[];
    void visit(dynamic item) {
      if (item is String) {
        if (item.trim().isNotEmpty) parts.add(item.trim());
      } else if (item is List) {
        for (final child in item) {
          visit(child);
        }
      } else if (item is Map) {
        final text = item['text'] ?? item['name'];
        if (text != null && text.toString().trim().isNotEmpty) {
          parts.add(text.toString().trim());
        } else if (item['itemListElement'] != null) {
          visit(item['itemListElement']);
        }
      }
    }

    visit(value);
    return parts
        .asMap()
        .entries
        .map((e) => '${e.key + 1}. ${e.value}')
        .join('\n\n');
  }

  String? _extractImage(dynamic value) {
    if (value is String) return value;
    if (value is List && value.isNotEmpty) return _extractImage(value.first);
    if (value is Map) {
      return value['url']?.toString() ?? value['contentUrl']?.toString();
    }
    return null;
  }

  ImportedRecipeIngredient _parseIngredient(String raw) {
    final text = _cleanText(raw);
    final match = RegExp(r'^([\d\s.,/½¼¾⅓⅔]+)\s*([^\d]+?)?\s+(.+)$')
        .firstMatch(text);
    if (match == null) return ImportedRecipeIngredient(name: text);
    final quantity = _parseQuantity(match.group(1) ?? '');
    final unit = (match.group(2) ?? '').trim();
    final name = (match.group(3) ?? '').trim();
    if (name.isEmpty) return ImportedRecipeIngredient(name: text);
    return ImportedRecipeIngredient(name: name, quantity: quantity, unit: unit);
  }

  double? _parseQuantity(String value) {
    final text = value.trim().replaceAll(',', '.');
    if (text.contains('/')) {
      final parts = text.split('/');
      if (parts.length == 2) {
        final a = double.tryParse(parts[0].trim());
        final b = double.tryParse(parts[1].trim());
        if (a != null && b != null && b != 0) return a / b;
      }
    }
    return double.tryParse(text);
  }

  int _parseServings(dynamic value) {
    final text = value is List ? value.join(' ') : value?.toString() ?? '';
    final match = RegExp(r'\d+').firstMatch(text);
    if (match == null) return 2;
    final parsed = int.tryParse(match.group(0)!) ?? 2;
    if (parsed < 1) return 1;
    if (parsed > 100) return 100;
    return parsed;
  }

  int? _parseDuration(String? value) {
    if (value == null) return null;
    final match = RegExp(r'P(?:(\d+)D)?T?(?:(\d+)H)?(?:(\d+)M)?')
        .firstMatch(value);
    if (match == null) return null;
    final days = int.tryParse(match.group(1) ?? '0') ?? 0;
    final hours = int.tryParse(match.group(2) ?? '0') ?? 0;
    final minutes = int.tryParse(match.group(3) ?? '0') ?? 0;
    final total = days * 1440 + hours * 60 + minutes;
    return total > 0 ? total : null;
  }

  Future<String?> _downloadImage(String? url) async {
    if (url == null || url.isEmpty) return null;
    try {
      final uri = Uri.parse(url);
      final request = await _client
          .getUrl(uri)
          .timeout(const Duration(seconds: 12));
      request.headers.set(HttpHeaders.acceptHeader, 'image/*');
      final response = await request.close().timeout(
        const Duration(seconds: 20),
      );
      if (response.statusCode != 200) return null;
      final bytes = await response.fold<List<int>>([], (a, b) => a..addAll(b));
      if (bytes.isEmpty || bytes.length > 12 * 1024 * 1024) return null;
      final directory = await StorageService.instance.coversDirectory;
      final extension = p.extension(uri.path).toLowerCase();
      final safeExtension =
          ['.jpg', '.jpeg', '.png', '.webp'].contains(extension)
          ? extension
          : '.jpg';
      final file = File(
        p.join(
          directory.path,
          'recipe_${DateTime.now().microsecondsSinceEpoch}$safeExtension',
        ),
      );
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } catch (_) {
      return null;
    }
  }

  Future<dynamic> _getDocument(Uri uri) async {
    final request = await _client
        .getUrl(uri)
        .timeout(const Duration(seconds: 15));
    request.headers.set(
      HttpHeaders.acceptHeader,
      'text/html,application/xhtml+xml',
    );
    request.headers.set(
      HttpHeaders.acceptLanguageHeader,
      'ru-RU,ru;q=0.9,en;q=0.7',
    );
    final response = await request.close().timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 400) {
      throw HttpException('Сайт вернул HTTP ${response.statusCode}', uri: uri);
    }
    final bytes = await response.fold<List<int>>([], (a, b) => a..addAll(b));
    final body = utf8.decode(bytes, allowMalformed: true);
    return html_parser.parse(body);
  }

  Uri? _resolveSearchResultUrl(Uri base, String rawHref) {
    final href = rawHref.trim();
    if (href.isEmpty || href.startsWith('#') || href.startsWith('javascript:')) {
      return null;
    }
    final parsedHref = Uri.tryParse(href);
    if (parsedHref == null) return null;
    var resolved = base.resolveUri(parsedHref);
    // DuckDuckGo and some other engines wrap destinations in redirect URLs.
    final destination = resolved.queryParameters['uddg'] ??
        resolved.queryParameters['url'] ??
        resolved.queryParameters['target'];
    if (destination != null && destination.isNotEmpty) {
      final decoded = Uri.tryParse(destination);
      if (decoded != null && decoded.hasScheme &&
          {'http', 'https'}.contains(decoded.scheme)) {
        resolved = decoded;
      }
    }
    if (!{'http', 'https'}.contains(resolved.scheme) || resolved.host.isEmpty) {
      return null;
    }
    return resolved;
  }

  String _absoluteUrl(Uri base, String value) {
    final parsed = Uri.tryParse(value);
    if (parsed == null) return value;
    return parsed.hasScheme ? value : base.resolveUri(parsed).toString();
  }

  String _cleanText(String value) =>
      value.replaceAll(RegExp(r'\s+'), ' ').replaceAll('&nbsp;', ' ').trim();
}
