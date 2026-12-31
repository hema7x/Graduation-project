import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import 'common.dart';

/// A choice above a list. [value] gives what an item has, to compare it with the chosen option.
class ListFilter {
  const ListFilter(this.all, this.options, this.value);

  final String all;
  final Map<String, String> options;
  final Object? Function(dynamic item) value;
}

/// A list with a search box and filters above it.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key, required this.load, required this.hint, required this.textOf, required this.empty, required this.itemBuilder, this.filters = const [], this.top, this.where});

  final Future<List<dynamic>> Function() load;
  final String hint;

  /// What the search box looks in.
  final String Function(dynamic item) textOf;
  final String empty;
  final Widget Function(BuildContext context, dynamic item, Future<void> Function() reload) itemBuilder;
  final List<ListFilter> filters;

  /// Shown above the search box.
  final Widget? top;
  final bool Function(dynamic item)? where;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  String _search = '';
  late final _chosen = List.filled(widget.filters.length, '');

  bool _matches(dynamic item) =>
      (widget.where?.call(item) ?? true) &&
      [for (final (i, filter) in widget.filters.indexed) _chosen[i].isEmpty || filter.value(item) == _chosen[i]].every((ok) => ok) &&
      widget.textOf(item).toLowerCase().contains(_search.trim().toLowerCase());

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                ?widget.top,
                TextField(
                  onChanged: (value) => setState(() => _search = value),
                  decoration: InputDecoration(hintText: widget.hint, prefixIcon: const Icon(Icons.search)),
                ),
                for (var i = 0; i < widget.filters.length; i += 2)
                  Row(
                    spacing: 10,
                    children: [
                      for (var j = i; j < i + 2 && j < widget.filters.length; j++) Expanded(child: _filter(j)),
                    ],
                  ),
              ],
            ),
          ),
          Expanded(
            child: DataPage<List<dynamic>>(
              load: widget.load,
              builder: (context, items, reload) => MoreList(
                items: items.where(_matches).toList(),
                empty: widget.empty,
                itemBuilder: (item) => widget.itemBuilder(context, item, reload),
              ),
            ),
          ),
        ],
      );

  Widget _filter(int index) {
    final filter = widget.filters[index];
    return DropdownButtonFormField<String>(
      initialValue: _chosen[index],
      isExpanded: true,
      decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
      items: [
        DropdownMenuItem(value: '', child: Text(filter.all, overflow: TextOverflow.ellipsis)),
        for (final option in filter.options.entries)
          DropdownMenuItem(value: option.key, child: Text(option.value, overflow: TextOverflow.ellipsis)),
      ],
      onChanged: (value) => setState(() => _chosen[index] = value!),
    );
  }
}

/// Shows the first items, and a button for the rest.
class MoreList extends StatefulWidget {
  const MoreList({super.key, required this.items, required this.empty, required this.itemBuilder});

  final List<dynamic> items;
  final String empty;
  final Widget Function(dynamic item) itemBuilder;

  @override
  State<MoreList> createState() => _MoreListState();
}

class _MoreListState extends State<MoreList> {
  static const _step = 20;
  int _shown = _step;

  @override
  Widget build(BuildContext context) {
    final count = widget.items.length;
    if (count == 0) {
      return AppCard(
        padding: const EdgeInsets.all(40),
        child: SizedBox(
          width: double.infinity,
          child: Text(widget.empty, textAlign: TextAlign.center, style: TextStyle(color: Palette.of(context).muted)),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        for (final item in widget.items.take(_shown)) widget.itemBuilder(item),
        if (count > _shown)
          OutlinedButton(
            onPressed: () => setState(() => _shown += _step),
            child: Text('${t('Show more', 'عرض المزيد')} ($_shown / $count)'),
          ),
      ],
    );
  }
}
