import 'package:flutter/material.dart';

import '../localization/lunora_localization.dart';
import '../navigation/lunora_navigation.dart';
import '../theme/app_theme.dart';
import 'global_search_page.dart';

class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({super.key, required this.onOpenSection});

  final ValueChanged<LunoraSection> onOpenSection;

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<LunoraPalette>()!;
    return Scaffold(
      appBar: AppBar(
        title: Text(LunoraLocalization.text('Поиск', 'Search')),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: (value) => setState(() => _query = value.trim()),
              decoration: InputDecoration(
                hintText: LunoraLocalization.text('Найти что-нибудь…', 'Search anything…'),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _controller.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _controller.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
                filled: true,
                fillColor: palette.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          Expanded(
            child: _query.isEmpty
                ? Center(
                    child: Text(
                      LunoraLocalization.text(
                        'Поиск по книгам, фильмам, рецептам и другим разделам',
                        'Search books, movies, recipes and other sections',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: palette.secondary),
                    ),
                  )
                : GlobalSearchPage(
                    key: ValueKey(_query),
                    query: _query,
                    onOpenSection: widget.onOpenSection,
                  ),
          ),
        ],
      ),
    );
  }
}
