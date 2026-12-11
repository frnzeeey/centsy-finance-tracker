import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every enabled button can be activated by a screen reader: a node
/// announced as a button carries a tap action.
///
/// TalkBack's double-tap (and Narrator's Enter) sends a click to the
/// focused node; Flutter runs it only if the node has a tap action. A
/// `Semantics(button: true, excludeSemantics: true)` around an InkWell
/// drops the InkWell's action with its other semantics, so the button
/// is announced but does nothing (found on a phone, M7.5: the category
/// tiles, the PIN keys and the dashboard's quick actions).
///
/// Flutter's own [labeledTapTargetGuideline] checks the reverse: that
/// tappable nodes are labelled.
const activatableButtonsGuideline = ActivatableButtonsGuideline._();

class ActivatableButtonsGuideline extends AccessibilityGuideline {
  const ActivatableButtonsGuideline._();

  @override
  String get description =>
      'Enabled buttons should have a tap action a screen reader can use';

  @override
  FutureOr<Evaluation> evaluate(WidgetTester tester) {
    var result = const Evaluation.pass();
    for (final view in tester.binding.renderViews) {
      result += _traverse(view.owner!.semanticsOwner!.rootSemanticsNode!);
    }
    return result;
  }

  Evaluation _traverse(SemanticsNode node) {
    var result = const Evaluation.pass();
    node.visitChildren((child) {
      result += _traverse(child);
      return true;
    });
    if (node.isMergedIntoParent ||
        node.isInvisible ||
        node.flagsCollection.isHidden ||
        // A DropdownMenu's field: a read-only text field flagged as a
        // button, opened by its own expand action (as Flutter's
        // labeledTapTargetGuideline, text fields are left out).
        node.flagsCollection.isTextField) {
      return result;
    }
    final data = node.getSemanticsData();
    final flags = data.flagsCollection;
    if (!flags.isButton || flags.isEnabled == ui.Tristate.isFalse) {
      return result;
    }
    if (!data.hasAction(ui.SemanticsAction.tap)) {
      result += Evaluation.fail(
        '$node ("${data.label}"): announced as a button but has no tap '
        'action, so a screen reader cannot activate it.',
      );
    }
    return result;
  }
}
