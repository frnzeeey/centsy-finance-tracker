import 'package:centsy_engine/centsy_engine.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';
import '../../shared/presentation/institution_brands.dart';

/// The account form's "Bank or provider" field (redesign N2): free text
/// that suggests the institutions Centsy knows as you type, the ones that
/// fit the account's type first. A known name shows its monogram in the
/// field. Arrow keys move through the suggestions and Enter picks one.
class InstitutionField extends StatefulWidget {
  const InstitutionField({
    required this.controller,
    required this.kind,
    super.key,
  });

  final TextEditingController controller;

  /// Orders the suggestions (e-wallets first for an e-wallet).
  final AccountKind kind;

  /// Most suggestions shown at once (the list scrolls).
  static const maxListHeight = 280.0;

  @override
  State<InstitutionField> createState() => _InstitutionFieldState();
}

class _InstitutionFieldState extends State<InstitutionField> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => RawAutocomplete<InstitutionBrand>(
      textEditingController: widget.controller,
      focusNode: _focus,
      displayStringForOption: (b) => b.name,
      optionsBuilder: (value) {
        final text = value.text.trim();
        // Nothing to suggest once the field holds a known name exactly.
        if (InstitutionBrands.match(text)?.name == text) return const [];
        return InstitutionBrands.search(text, kind: widget.kind);
      },
      fieldViewBuilder: (context, controller, focus, onSubmitted) =>
          ValueListenableBuilder(
            valueListenable: controller,
            builder: (context, value, _) {
              final brand = InstitutionBrands.match(value.text);
              return TextField(
                controller: controller,
                focusNode: focus,
                maxLength: 100,
                textCapitalization: TextCapitalization.words,
                onSubmitted: (_) => onSubmitted(),
                decoration: InputDecoration(
                  labelText: 'Bank or provider (optional)',
                  prefixIcon: brand == null
                      ? null
                      : Padding(
                          padding: const EdgeInsets.all(Space.md),
                          child: BrandMonogram(
                            monogram: brand.monogram,
                            color: brand.color,
                            size: IconSizes.lg,
                          ),
                        ),
                ),
              );
            },
          ),
      optionsViewBuilder: (context, onSelected, options) => _Options(
        width: box.maxWidth,
        options: options.toList(),
        onSelected: onSelected,
      ),
    ),
  );
}

class _Options extends StatelessWidget {
  const _Options({
    required this.width,
    required this.options,
    required this.onSelected,
  });

  final double width;
  final List<InstitutionBrand> options;
  final ValueChanged<InstitutionBrand> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final highlighted = AutocompleteHighlightedOption.of(context);
    return Align(
      alignment: AlignmentDirectional.topStart,
      child: Material(
        color: c.surface,
        elevation: 4,
        borderRadius: BorderRadius.circular(Radii.md),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: width,
            maxHeight: InstitutionField.maxListHeight,
          ),
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: Space.xs),
            shrinkWrap: true,
            itemCount: options.length,
            itemBuilder: (context, i) {
              final b = options[i];
              final active = i == highlighted;
              if (active) {
                // Keep the option moved to with the arrow keys in view.
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (context.mounted) {
                    Scrollable.ensureVisible(context, alignment: 0.5);
                  }
                });
              }
              return ListTile(
                selected: active,
                selectedTileColor: c.primaryContainer,
                leading: BrandMonogram(monogram: b.monogram, color: b.color),
                title: Text(b.name),
                subtitle: Text(switch (b.type) {
                  InstitutionType.bank => 'Bank',
                  InstitutionType.ewallet => 'E-wallet',
                }),
                onTap: () => onSelected(b),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The card colour choice (redesign N2): Automatic (the institution's
/// colour, else the type's), then the [CardPalette]. One choice at a
/// time; screen readers hear each swatch's name and whether it is
/// chosen, and the line under the swatches says what Automatic gives.
class CardColorPicker extends StatelessWidget {
  const CardColorPicker({
    required this.value,
    required this.automatic,
    required this.automaticSource,
    required this.onChanged,
    super.key,
  });

  /// The chosen colour (ARGB); null: Automatic.
  final int? value;

  /// The colour Automatic gives now.
  final Color automatic;

  /// Where it comes from: "BPI's colour", "the Bank colour".
  final String automaticSource;
  final ValueChanged<int?> onChanged;

  /// Diameter of a swatch inside its 48 px target.
  static const swatchSize = 36.0;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.centsy;
    final chosen = CardPalette.byArgb(value);
    // A colour from elsewhere this version doesn't offer stays chosen.
    final unlisted = value != null && chosen == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Card colour', style: t.labelMedium),
        const SizedBox(height: Space.xs),
        Wrap(
          children: [
            _Swatch(
              color: automatic,
              label: 'Automatic',
              icon: Symbols.auto_awesome_rounded,
              selected: value == null,
              onTap: () => onChanged(null),
            ),
            if (unlisted)
              _Swatch(
                color: Color(value!),
                label: 'Current colour',
                selected: true,
                onTap: () {},
              ),
            for (final s in CardPalette.swatches)
              _Swatch(
                color: s.color,
                label: s.name,
                selected: s.color.toARGB32() == value,
                onTap: () => onChanged(s.color.toARGB32()),
              ),
          ],
        ),
        Text(
          value == null
              ? 'Automatic: $automaticSource.'
              : chosen?.name ?? 'A colour set on another device.',
          style: t.bodySmall?.copyWith(color: c.textSecondary),
        ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final ink = CardInk.on(color);
    final mark = selected ? Symbols.check_rounded : icon;
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        container: true,
        button: true,
        selected: selected,
        inMutuallyExclusiveGroup: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: InkResponse(
          onTap: onTap,
          radius: TouchTarget.min / 2,
          child: SizedBox.square(
            dimension: TouchTarget.min,
            child: Center(
              child: AnimatedContainer(
                duration: Motion.of(context, Motion.state),
                curve: Motion.curve,
                width: CardColorPicker.swatchSize,
                height: CardColorPicker.swatchSize,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  // A ring in the focus colour marks the choice (with the
                  // check, never colour alone); a hairline keeps light
                  // swatches visible on the light canvas.
                  border: Border.all(
                    color: selected ? c.primary : c.border,
                    width: selected ? 3 : 1,
                    strokeAlign: BorderSide.strokeAlignOutside,
                  ),
                ),
                child: mark == null
                    ? null
                    : Icon(mark, size: IconSizes.md, color: ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
