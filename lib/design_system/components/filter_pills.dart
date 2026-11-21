import 'package:material_ui/material_ui.dart';

import '../tokens.dart';

/// A single-choice row of filter pills ("All · Expenses · Income").
/// Reads as a filter, not an input: the active pill is filled with the
/// primary colour and its label bolder (never colour alone). Scrolls
/// sideways when the labels do not fit.
class FilterPills<T> extends StatelessWidget {
  const FilterPills({
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    super.key,
  });

  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: Space.sm,
        children: [
          for (final v in values)
            ChoiceChip(
              label: Text(labelOf(v)),
              selected: v == selected,
              showCheckmark: false,
              shape: const StadiumBorder(),
              side: BorderSide.none,
              backgroundColor: c.surfaceMuted,
              selectedColor: c.primary,
              labelStyle: t.labelLarge?.copyWith(
                color: v == selected ? c.onPrimary : c.textPrimary,
                fontWeight: v == selected ? FontWeight.w600 : FontWeight.w500,
              ),
              onSelected: (_) => onSelected(v),
            ),
        ],
      ),
    );
  }
}
