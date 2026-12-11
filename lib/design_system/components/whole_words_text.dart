import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Text that never breaks inside a word: when its longest word is wider
/// than the space it has (large text in a narrow slot), it is drawn
/// smaller until that word fits, and lines still break only between
/// words (M7.5: "Transport / ation", "Expe / nse", "Net / wor / th" at
/// 200 % text on a phone).
///
/// It answers intrinsic size questions itself, as full-size text would
/// (its minimum width is its widest word), so a [TrailingRow] moves its
/// neighbour away before the text has to shrink.
class WholeWordsText extends StatelessWidget {
  const WholeWordsText(
    this.data, {
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    super.key,
  });

  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final resolved = DefaultTextStyle.of(context).style.merge(style);
    final direction = Directionality.of(context);
    return _OwnIntrinsics(
      measure: (width) {
        final shrink = width.isFinite
            ? fitFactor(data, resolved, scaler, direction, width)
            : 1.0;
        return TextPainter(
          text: TextSpan(text: data, style: resolved),
          textScaler: shrink < 1 ? ShrunkTextScaler(scaler, shrink) : scaler,
          textDirection: direction,
          maxLines: maxLines,
        )..layout(maxWidth: width);
      },
      child: LayoutBuilder(
        builder: (context, box) {
          final shrink = box.hasBoundedWidth
              ? fitFactor(data, resolved, scaler, direction, box.maxWidth)
              : 1.0;
          return Text(
            data,
            style: style,
            textAlign: textAlign,
            maxLines: maxLines,
            overflow: overflow,
            textScaler: shrink < 1 ? ShrunkTextScaler(scaler, shrink) : null,
          );
        },
      ),
    );
  }

  /// How much [text] must shrink (1 = not at all) for its widest word to
  /// fit [width].
  @visibleForTesting
  static double fitFactor(
    String text,
    TextStyle style,
    TextScaler scaler,
    TextDirection direction,
    double width,
  ) {
    final widest = widestWord(text, style, scaler, direction);
    if (widest <= width || widest == 0) return 1;
    // A hair under, so rounding never tips the word onto two lines.
    return width / widest * 0.98;
  }

  /// The width of [text]'s widest word.
  static double widestWord(
    String text,
    TextStyle style,
    TextScaler scaler,
    TextDirection direction,
  ) {
    var widest = 0.0;
    for (final word in text.split(RegExp(r'\s+'))) {
      if (word.isEmpty) continue;
      final painter = TextPainter(
        text: TextSpan(text: word, style: style),
        textScaler: scaler,
        textDirection: direction,
        maxLines: 1,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    return widest;
  }
}

/// Lays out its child as usual but answers intrinsic sizes from [measure]
/// (a [LayoutBuilder] child cannot).
class _OwnIntrinsics extends SingleChildRenderObjectWidget {
  const _OwnIntrinsics({required this.measure, super.child});

  /// The text laid out at a width (infinite for one line).
  final TextPainter Function(double width) measure;

  @override
  _RenderOwnIntrinsics createRenderObject(BuildContext context) =>
      _RenderOwnIntrinsics(measure);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderOwnIntrinsics renderObject,
  ) => renderObject.measure = measure;
}

class _RenderOwnIntrinsics extends RenderProxyBox {
  _RenderOwnIntrinsics(this._measure);

  TextPainter Function(double width) _measure;
  set measure(TextPainter Function(double width) value) {
    _measure = value;
    markNeedsLayout();
  }

  T _with<T>(double width, T Function(TextPainter p) read) {
    final painter = _measure(width);
    final value = read(painter);
    painter.dispose();
    return value;
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _with(double.infinity, (p) => p.minIntrinsicWidth);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _with(double.infinity, (p) => p.maxIntrinsicWidth);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _with(width, (p) => p.height);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _with(width, (p) => p.height);

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    _with(constraints.maxWidth, (p) => Size(p.width, p.height)),
  );
}

/// [inner] with every drawn size multiplied by [factor]. Shrinking the
/// font size instead would not shrink the drawn text in proportion
/// where the system scales text non-linearly (Android 14+: at 200 %,
/// 12 sp draws at 24 dp but 14 sp at 26 dp).
class ShrunkTextScaler extends TextScaler {
  const ShrunkTextScaler(this.inner, this.factor);

  final TextScaler inner;
  final double factor;

  @override
  double scale(double fontSize) => inner.scale(fontSize) * factor;

  // Still required of a TextScaler; Flutter reads it only on old paths.
  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => inner.textScaleFactor * factor;

  @override
  bool operator ==(Object other) =>
      other is ShrunkTextScaler &&
      other.inner == inner &&
      other.factor == factor;

  @override
  int get hashCode => Object.hash(inner, factor);
}
