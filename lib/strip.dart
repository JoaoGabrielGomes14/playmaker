part of 'main.dart';

/// The slides of a play, a move or a movement: a picture and a number each,
/// dragged into another order, with a plus that is always in sight.
class SlideStrip extends StatelessWidget {
  static const extent = 118.0;
  final ScrollController scroll;
  final int count, index;
  final Object Function(int) id;
  final Widget Function(int) picture;
  final String Function(int)? name;

  /// What a slide is drawn attention to with, or null.
  final Color? Function(int)? alarm;
  final bool Function(int)? changed;
  final ValueChanged<int> pick;
  final void Function(int from, int to)? reorder;
  final VoidCallback? add;
  final double height;
  final bool upright;
  final String empty;
  const SlideStrip({
    required this.scroll,
    required this.count,
    required this.index,
    required this.id,
    required this.picture,
    required this.pick,
    required this.add,
    this.reorder,
    this.name,
    this.alarm,
    this.changed,
    this.height = 76,
    this.upright = false,
    this.empty = '',
    super.key,
  });

  /// Brings a slide into sight once the strip has been laid out.
  static void follow(ScrollController strip, int index) {
    if (!strip.hasClients) return;
    final by = strip.position.axis == Axis.vertical ? 74.0 : extent;
    strip.animateTo(
      (index * by - strip.position.viewportDimension * .35).clamp(
        0,
        strip.position.maxScrollExtent,
      ),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  Widget _card(BuildContext c, int i) {
    final on = i == index;
    final face = Padding(
      padding: const EdgeInsets.all(3),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => pick(i),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: c.colors.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(10),
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              width: 2,
              color:
                  alarm?.call(i) ??
                  (on ? c.colors.primary : Colors.transparent),
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              name == null
                  ? picture(i)
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(26, 5, 8, 21),
                      child: picture(i),
                    ),
              Positioned(
                top: 4,
                left: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: on ? c.colors.primary : navy.withValues(alpha: .77),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(
                      color: on ? c.colors.onPrimary : white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if (changed?.call(i) ?? false)
                Positioned(
                  top: 5,
                  right: 5,
                  child: Icon(
                    I.pencil,
                    size: 11,
                    color: c.colors.onSurfaceVariant,
                  ),
                ),
              if (name case final name?)
                Positioned(
                  left: 6,
                  right: 6,
                  bottom: 3,
                  child: Text(
                    name(i),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    final drag = c.touch
        ? ReorderableDelayedDragStartListener.new
        : ReorderableDragStartListener.new;
    return drag(
      key: ObjectKey(id(i)),
      index: i,
      enabled: reorder != null,
      child: upright ? face : SizedBox(width: extent, child: face),
    );
  }

  @override
  Widget build(BuildContext c) {
    final sign = [
      Icon(I.plus, size: 20, color: c.colors.onPrimary),
      const SizedBox(width: 4, height: 1),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            c.tr('Add slide'),
            style: TextStyle(
              color: c.colors.onPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    ];
    final plus = Opacity(
      opacity: add == null ? .4 : 1,
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Tooltip(
          message: c.tr('Add slide'),
          child: Material(
            color: c.colors.primary,
            borderRadius: BorderRadius.circular(10),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: add,
              hoverColor: Colors.white24,
              focusColor: Colors.white24,
              child: SizedBox(
                width: upright ? double.infinity : 74,
                height: upright ? 40 : double.infinity,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Flex(
                    direction: upright ? Axis.horizontal : Axis.vertical,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: sign,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final slides = count == 0
        ? Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              c.tr(empty),
              style: TextStyle(color: c.colors.onSurfaceVariant),
            ),
          )
        : ReorderableListView.builder(
            shrinkWrap: true,
            scrollController: scroll,
            scrollDirection: upright ? Axis.vertical : Axis.horizontal,
            buildDefaultDragHandles: false,
            proxyDecorator: (child, _, _) =>
                Material(color: Colors.transparent, child: child),
            onReorderItem: (from, to) => reorder?.call(from, to),
            itemCount: count,
            itemExtent: upright ? 74 : extent,
            itemBuilder: _card,
          );
    final all = [Flexible(child: slides), plus];
    return upright
        ? Column(children: all)
        : SizedBox(
            height: height,
            child: Row(children: all),
          );
  }
}
