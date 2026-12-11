import 'package:flutter/material.dart';

import '../../../core/design/surfaces.dart';
import '../../../core/design/tokens.dart';

/// Pieces the sign-in screens share: the brand line at the top, the "Done"
/// pill above the keyboard, and the website's pill switch.

/// Our mark and the teacher's name, as the website's sign-in page heads it.
/// The mark is navy, so on a dark ground it sits on a white tile.
class AuthBrandRow extends StatelessWidget {
  const AuthBrandRow({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    // On glass: the website keeps secondary text off the bare drawing.
    return Glass(
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: t.glassSolid,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: t.glassBorder),
            ),
            child: const BrandMark(height: 36),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Mr. Loay Motawie', style: text.titleMedium),
                Text(
                  'IGCSE • CNISE Mathematics',
                  style: text.bodySmall?.copyWith(color: t.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Puts the keyboard away. The iOS number pad has no return key.
class KeyboardDonePill extends StatelessWidget {
  const KeyboardDonePill({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: t.primary,
      shape: const StadiumBorder(),
      elevation: 6,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => FocusScope.of(context).unfocus(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.keyboard_hide_rounded, color: t.onPrimary, size: 18),
                const SizedBox(width: 6),
                Text(
                  'Done',
                  style: TextStyle(
                    color: t.onPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Two or three options in a rounded well, one selected: the website's
/// sign-in tabs. [filled] paints the selected one in the primary colour (the
/// Student / Parent switch); otherwise it is a raised light chip.
class PillSwitch<T> extends StatelessWidget {
  const PillSwitch({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.filled = false,
  });

  final T value;
  final List<(T, String, IconData)> options;
  final ValueChanged<T> onChanged;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final index = options.indexWhere((o) => o.$1 == value).clamp(0, 99);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: t.surface2,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.border),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth / options.length;
          return Stack(
            children: [
              // The selected chip slides between options rather than jumping.
              AnimatedPositioned(
                duration: const Duration(milliseconds: 380),
                curve: Curves.easeOutBack,
                left: w * index,
                top: 0,
                bottom: 0,
                width: w,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: filled ? null : t.surface,
                    gradient: filled ? t.heroGradient : null,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: t.shadow1,
                  ),
                ),
              ),
              Row(
                children: [
                  for (final (v, label, icon) in options)
                    Expanded(
                      child: _PillOption(
                        label: label,
                        icon: icon,
                        selected: v == value,
                        filled: filled,
                        onTap: () => onChanged(v),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PillOption extends StatelessWidget {
  const _PillOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.filled,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final fg =
        !selected ? t.textSecondary : (filled ? t.onHero : t.selectedText);
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: selected ? 1.12 : 1,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutBack,
                child: Icon(icon, size: 18, color: fg),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 250),
                  style: (Theme.of(context).textTheme.labelLarge ??
                          const TextStyle())
                      .copyWith(color: fg),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
