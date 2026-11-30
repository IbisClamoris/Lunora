import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

@immutable
class WebSearchHit {
  const WebSearchHit({
    required this.title,
    required this.url,
    this.author = '',
    this.description = '',
    this.imageUrl,
    this.pageCount,
    this.genre = '',
    this.seriesName = '',
    this.seriesNumber,
    this.sourceName = '',
  });

  final String title;
  final String url;
  final String author;
  final String description;
  final String? imageUrl;
  final int? pageCount;
  final String genre;
  final String seriesName;
  final double? seriesNumber;
  final String sourceName;
}

/// Searches structured public book catalogues on every platform.
class WebSearchController {
  bool _disposed = false;

  Future<List<WebSearchHit>> searchBooks(String query) async {
    if (_disposed) throw StateError('Book search controller is closed.');
    final normalized = query.trim().replaceAll(RegExp(r'\\s+'), ' ');
    if (normalized.isEmpty) return const [];
    return _searchBooksHttp(normalized);
  }

  Future<List<WebSearchHit>> _searchBooksHttp(String query) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12)
      ..idleTimeout = const Duration(seconds: 12)
      ..userAgent = 'Lunora/1.0 (Android; book search)';
    final results = <WebSearchHit>[];
    final seen = <String>{};
    try {
      final googleUri = Uri.https('www.googleapis.com', '/books/v1/volumes', {
        'q': query,
        'maxResults': '20',
        'printType': 'books',
      });
      try {
        final data = await _getJson(client, googleUri);
        final items = data is Map ? data['items'] : null;
        if (items is List) {
          for (final raw in items.whereType<Map>()) {
            final info = raw['volumeInfo'];
            if (info is! Map) continue;
            final title = (info['title'] ?? '').toString().trim();
            if (title.isEmpty || !_isBookTitle(title)) continue;
            final authors = info['authors'];
            final author = authors is List ? authors.join(', ') : '';
            final description = (info['description'] ?? '').toString();
            final links = raw['accessInfo'];
            final web = info['infoLink']?.toString() ??
                (links is Map ? links['webReaderLink']?.toString() : null) ??
                'https://books.google.com/books?q=${Uri.encodeQueryComponent(title)}';
            if (!seen.add(web)) continue;
            final imageLinks = info['imageLinks'];
            final image = imageLinks is Map
                ? (imageLinks['thumbnail'] ?? imageLinks['smallThumbnail'])?.toString()
                : null;
            results.add(WebSearchHit(
              title: title,
              author: author,
              url: web,
              description: _cleanDescription(description, title, author),
              imageUrl: image?.replaceFirst('http://', 'https://'),
              pageCount: (info['pageCount'] as num?)?.toInt(),
              genre: info['categories'] is List ? (info['categories'] as List).take(5).join(', ') : '',
              seriesName: '',
              sourceName: 'Google Books',
            ));
          }
        }
      } catch (error) {
        debugPrint('Google Books search failed: $error');
      }

      final openUri = Uri.https('openlibrary.org', '/search.json', {
        'q': query,
        'limit': '20',
        'fields': 'title,author_name,key,first_publish_year,cover_i',
      });
      try {
        final data = await _getJson(client, openUri);
        final docs = data is Map ? data['docs'] : null;
        if (docs is List) {
          for (final raw in docs.whereType<Map>()) {
            final title = (raw['title'] ?? '').toString().trim();
            if (title.isEmpty || !_isBookTitle(title)) continue;
            final authors = raw['author_name'];
            final author = authors is List ? authors.join(', ') : '';
            final key = (raw['key'] ?? '').toString();
            final url = key.startsWith('/works/')
                ? 'https://openlibrary.org$key'
                : 'https://openlibrary.org/search?q=${Uri.encodeQueryComponent(title)}';
            if (!seen.add(url)) continue;
            final coverId = raw['cover_i'];
            final image = coverId is num
                ? 'https://covers.openlibrary.org/b/id/${coverId.toInt()}-M.jpg'
                : null;
            final year = raw['first_publish_year'];
            results.add(WebSearchHit(
              title: title,
              author: author,
              url: url,
              description: year == null ? '' : 'Первое издание: $year',
              imageUrl: image,
              genre: raw['subject'] is List ? (raw['subject'] as List).take(5).join(', ') : '',
              sourceName: 'Open Library',
            ));
          }
        }
      } catch (error) {
        debugPrint('Open Library search failed: $error');
      }
      return results.take(30).toList();
    } finally {
      client.close(force: true);
    }
  }

  Future<dynamic> _getJson(HttpClient client, Uri uri) async {
    final request = await client.getUrl(uri).timeout(const Duration(seconds: 12));
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    request.headers.set(HttpHeaders.userAgentHeader, 'Lunora/1.0');
    final response = await request.close().timeout(const Duration(seconds: 12));
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('HTTP ${response.statusCode}', uri: uri);
    }
    final body = await response.transform(utf8.decoder).join();
    return jsonDecode(body);
  }

  ({String title, String author}) _parseBookTitle(String raw, String query) {
    var title = raw.trim();
    var author = '';

    // Сначала убираем хвосты магазинов и издательств из заголовка.
    title = title.replaceAll(RegExp(r'\s*[|]\s*.*$', caseSensitive: false), '');

    // Формат: Автор «Название книги».
    final quoted = RegExp(r'[«"]([^»"]{2,100})[»"]').firstMatch(title);
    if (quoted != null) {
      final prefix = title.substring(0, quoted.start).trim();
      title = quoted.group(1)!.trim();
      author = _cleanAuthor(prefix);
    } else {
      // Формат: Автор — Название или Название — Автор.
      final split = RegExp(r'\s+[—–]\s+').firstMatch(title);
      if (split != null) {
        final left = title.substring(0, split.start).trim();
        final right = title.substring(split.end).trim();
        final cleanLeft = _cleanAuthor(left);
        final cleanRight = _cleanAuthor(right);
        if (_looksLikeAuthorQuery(cleanLeft) && right.length >= 2) {
          author = cleanLeft;
          title = right;
        } else if (_looksLikeAuthorQuery(cleanRight) && left.length >= 2) {
          author = cleanRight;
          title = left;
        }
      }
    }

    title = title
        .replaceAll(RegExp(r'\s*[|»].*$'), '')
        .replaceAll(
          RegExp(
            r'\s+(?:купить|читать онлайн|скачать|издательство акт|литрес|лабиринт|читай-город).*$',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(RegExp(r'^(?:книга|роман)\s+', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();

    if (author.isEmpty && _looksLikeAuthorQuery(query)) {
      author = _cleanAuthor(query);
    }
    return (title: title, author: author);
  }

  String _cleanAuthor(String value) {
    var author = value.trim();
    author = author.replaceAll(RegExp(r'[|•·].*$'), '');
    author = author.replaceAll(
      RegExp(
        r'\s+(?:издательство|литрес|литрес\.ру|читай-город|лабиринт|буквоед|book24|купить|читать онлайн|скачать).*$',
        caseSensitive: false,
      ),
      '',
    );
    author = author.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
    author = author.replaceAll(RegExp(r'^[«"\s]+|[»"\s]+$'), '');
    return author;
  }

  bool _looksLikeAuthorQuery(String query) {
    return query.trim().split(RegExp(r'\s+')).length >= 2 &&
        !RegExp(
          r'книга|роман|трилогия|цикл|серия|том',
          caseSensitive: false,
        ).hasMatch(query);
  }

  bool _isBookTitle(String title) {
    return title.length >= 2 &&
        title.length <= 100 &&
        !RegExp(
          r'полный список|лучшие книги|книги автора|новинки|биография|порядок читать|как читать|гид по мирам|подборка|все книги|каталог|интернет-магазин|отзывы|рецензия|мнение:',
          caseSensitive: false,
        ).hasMatch(title);
  }

  String _cleanDescription(String value, String title, String author) {
    var text = value
        .replaceAll(RegExp(r'[\u00a0\u200b]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (text.isEmpty) return '';

    // Сниппеты с хлебными крошками и коммерческими призывами не являются
    // описанием произведения. Лучше оставить поле пустым, чем сохранить мусор.
    final commercialOrNavigation = RegExp(
      r'(^[›>]|издательство|скачать|читать онлайн|купить|интернет-магазин|доставка|отзывов на магазин|рейтинг|формат fb2|формат epub|pdf или читать|книга .* —)',
      caseSensitive: false,
    );
    if (commercialOrNavigation.hasMatch(text)) return '';

    for (final part in [title, author]) {
      if (part.isNotEmpty) {
        text = text.replaceAll(
          RegExp(RegExp.escape(part), caseSensitive: false),
          '',
        );
      }
    }

    text = text
        .replaceAll(RegExp(r'^[\s:|>›—–-]+'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (text.length < 55) return '';
    return text.length > 500 ? '${text.substring(0, 497)}…' : text;
  }

  Future<void> dispose() async { _disposed = true; }
}
