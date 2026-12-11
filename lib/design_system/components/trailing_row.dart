import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';

/// [leading] with [trailing] at the end of the same line, as in a row of
/// a name and its amount; when the line is too narrow for that, [trailing]
/// goes under [leading] instead (M7.5: at 200 % text on a phone, an amount
/// squeezed its label into "Net / wor / th" and "Transport / ation").
///
/// By default [leading] takes the rest of the line, as if `Expanded`, and
/// [trailing] keeps its natural width (a name and its amount). With
/// [wrapsTrailing], [leading] keeps its natural width and [trailing] wraps
/// in the rest, lined up at the end (a label and a value that may run to
/// two lines).
///
/// The choice is measured, not guessed: the side that wraps must have room
/// for its minimum intrinsic width, which for text is its widest word.
class TrailingRow extends MultiChildRenderObjectWidget {
  TrailingRow({
    required Widget leading,
    required Widget trailing,
    this.wrapsTrailing = false,
    this.gap = Space.sm,
    this.stackedGap = 2,
    super.key,
  }) : super(children: [leading, trailing]);

  /// Whether [trailing], not [leading], takes the rest of the line.
  final bool wrapsTrailing;

  /// Between [leading] and [trailing] on one line.
  final double gap;

  /// Above [trailing] when it goes under [leading].
  final double stackedGap;

  @override
  RenderTrailingRow createRenderObject(BuildContext context) =>
      RenderTrailingRow(
        wrapsTrailing: wrapsTrailing,
        gap: gap,
        stackedGap: stackedGap,
        textDirection: Directionality.of(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderTrailingRow renderObject,
  ) => renderObject
    ..wrapsTrailing = wrapsTrailing
    ..gap = gap
    ..stackedGap = stackedGap
    ..textDirection = Directionality.of(context);
}

class _TrailingRowParentData extends ContainerBoxParentData<RenderBox> {}

/// The render object of [TrailingRow].
class RenderTrailingRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _TrailingRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _TrailingRowParentData> {
  RenderTrailingRow({
    required this._wrapsTrailing,
    required this._gap,
    required this._stackedGap,
    required this._textDirection,
  });

  bool _wrapsTrailing;
  bool get wrapsTrailing => _wrapsTrailing;
  set wrapsTrailing(bool value) {
    if (value == _wrapsTrailing) return;
    _wrapsTrailing = value;
    markNeedsLayout();
  }

  double _gap;
  double get gap => _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  double _stackedGap;
  double get stackedGap => _stackedGap;
  set stackedGap(double value) {
    if (value == _stackedGap) return;
    _stackedGap = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  /// Whether the last layout put the trailing child under the leading one.
  bool get stacked => _stacked;
  var _stacked = false;

  RenderBox get _leading => firstChild!;
  RenderBox get _trailing => lastChild!;

  /// The child that keeps its natural width on a shared line, and the one
  /// that takes the rest.
  RenderBox get _fixed => wrapsTrailing ? _leading : _trailing;
  RenderBox get _flexible => wrapsTrailing ? _trailing : _leading;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TrailingRowParentData) {
      child.parentData = _TrailingRowParentData();
    }
  }

  /// The flexible child's width when both share a line [width] wide, or
  /// null when they do not fit.
  double? _shared(double width) {
    final room =
        width -
        math.min(_fixed.getMaxIntrinsicWidth(double.infinity), width) -
        gap;
    return room >= _flexible.getMinIntrinsicWidth(double.infinity)
        ? room
        : null;
  }

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    _leading.getMinIntrinsicWidth(double.infinity),
    _trailing.getMinIntrinsicWidth(double.infinity),
  );

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _leading.getMaxIntrinsicWidth(double.infinity) +
      gap +
      _trailing.getMaxIntrinsicWidth(double.infinity);

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) {
    if (!width.isFinite) {
      return math.max(
        _leading.getMaxIntrinsicHeight(double.infinity),
        _trailing.getMaxIntrinsicHeight(double.infinity),
      );
    }
    final room = _shared(width);
    if (room != null) {
      return math.max(
        _flexible.getMaxIntrinsicHeight(room),
        _fixed.getMaxIntrinsicHeight(width - room - gap),
      );
    }
    return _leading.getMaxIntrinsicHeight(width) +
        stackedGap +
        _trailing.getMaxIntrinsicHeight(width);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _layout(constraints, dry: true);

  @override
  void performLayout() => size = _layout(constraints, dry: false);

  Size _layout(BoxConstraints constraints, {required bool dry}) {
    Size lay(RenderBox child, BoxConstraints c) {
      if (dry) return child.getDryLayout(c);
      child.layout(c, parentUsesSize: true);
      return child.size;
    }

    final width = constraints.maxWidth.isFinite
        ? constraints.maxWidth
        : computeMaxIntrinsicWidth(double.infinity);
    final fixed = lay(_fixed, BoxConstraints(maxWidth: width));
    final room = width - fixed.width - gap;
    final rtl = textDirection == TextDirection.rtl;
    if (room >= _flexible.getMinIntrinsicWidth(double.infinity)) {
      // Both on one line: leading at the start, trailing at the end.
      final flexible = lay(
        _flexible,
        wrapsTrailing
            ? BoxConstraints(maxWidth: room)
            : BoxConstraints.tightFor(width: room),
      );
      final (leading, trailing) = wrapsTrailing
          ? (fixed, flexible)
          : (flexible, fixed);
      final height = math.max(leading.height, trailing.height);
      if (!dry) {
        _stacked = false;
        // A name and its amount are centred on the line; a label and a
        // value that may wrap start at its top.
        double top(Size s) => wrapsTrailing ? 0 : (height - s.height) / 2;
        _place(_leading, Offset(rtl ? width - leading.width : 0, top(leading)));
        _place(
          _trailing,
          Offset(rtl ? 0 : width - trailing.width, top(trailing)),
        );
      }
      return constraints.constrain(Size(width, height));
    }
    // One under the other, both at the start.
    final leading = wrapsTrailing
        ? fixed
        : lay(_leading, BoxConstraints.tightFor(width: width));
    final trailing = wrapsTrailing
        ? lay(_trailing, BoxConstraints(maxWidth: width))
        : fixed;
    if (!dry) {
      _stacked = true;
      _place(_leading, Offset(rtl ? width - leading.width : 0, 0));
      _place(
        _trailing,
        Offset(rtl ? width - trailing.width : 0, leading.height + stackedGap),
      );
    }
    return constraints.constrain(
      Size(width, leading.height + stackedGap + trailing.height),
    );
  }

  void _place(RenderBox child, Offset offset) =>
      (child.parentData! as _TrailingRowParentData).offset = offset;

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToFirstActualBaseline(baseline);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// Marks a one-line child that shortens itself with an ellipsis (a
/// `Text` with `maxLines: 1`). Such text reports its whole length as its
/// minimum width, so a [TrailingRow] would move its neighbour under it for
/// no reason (M7.5: "SM Supermarket" lost its amount to the next line at
/// normal text size). It reports the width of its first word instead:
/// the rest may shorten to "…", but with no room for even that word
/// ("Sal…", "Tran…" at 200 % text on a 360 dp phone, M7.5) the
/// neighbour moves under it.
class Ellipsizes extends SingleChildRenderObjectWidget {
  const Ellipsizes({required Widget super.child, super.key});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderEllipsizes();
}

class _RenderEllipsizes extends RenderProxyBox {
  @override
  double computeMinIntrinsicWidth(double height) {
    final p = child;
    if (p is! RenderParagraph) return 0;
    final words = p.text.toPlainText().trim().split(RegExp(r'\s+'));
    final span = p.text;
    final painter = TextPainter(
      text: TextSpan(
        text: words.first,
        style: span is TextSpan ? span.style : null,
      ),
      textScaler: p.textScaler,
      textDirection: p.textDirection,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return math.min(width, p.getMinIntrinsicWidth(height));
  }
}
