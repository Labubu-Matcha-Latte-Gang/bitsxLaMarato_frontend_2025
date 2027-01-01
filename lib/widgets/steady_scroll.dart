// Keeps the focus of a field while the page around it starts or stops
// scrolling.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// For a scroll view that holds a text field. On the web a node with scroll
/// actions is another kind of element than one without: when a shorter result
/// or the phone's keyboard changes that, the engine builds the element anew,
/// which blurs the field in it and closes the keyboard. With this controller
/// the view always offers one scroll action, which does nothing when
/// everything fits.
class SteadyScrollController extends ScrollController {
  @override
  ScrollPosition createScrollPosition(ScrollPhysics physics,
          ScrollContext context, ScrollPosition? oldPosition) =>
      super.createScrollPosition(physics, _Steady(context), oldPosition);
}

class _Steady implements ScrollContext {
  const _Steady(this._context);

  final ScrollContext _context;

  @override
  void setSemanticsActions(Set<SemanticsAction> actions) =>
      _context.setSemanticsActions(actions.isNotEmpty
          ? actions
          : {
              axisDirectionToAxis(axisDirection) == Axis.vertical
                  ? SemanticsAction.scrollUp
                  : SemanticsAction.scrollLeft
            });

  @override
  BuildContext? get notificationContext => _context.notificationContext;
  @override
  BuildContext get storageContext => _context.storageContext;
  @override
  TickerProvider get vsync => _context.vsync;
  @override
  AxisDirection get axisDirection => _context.axisDirection;
  @override
  double get devicePixelRatio => _context.devicePixelRatio;
  @override
  void setIgnorePointer(bool value) => _context.setIgnorePointer(value);
  // Without a drag to hand them to, the view drops its scroll actions.
  @override
  void setCanDrag(bool value) => _context.setCanDrag(true);
  @override
  void saveOffset(double offset) => _context.saveOffset(offset);

  // A position takes over an older one only in the same context.
  @override
  bool operator ==(Object other) =>
      other is _Steady && other._context == _context;
  @override
  int get hashCode => _context.hashCode;
}
