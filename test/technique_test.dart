import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/acting.dart';
import 'package:playmaker/model.dart';
import '../tool/review.dart' show drill;

void main() {
  test('screener faces the arriving defender and holds a wide plant', () {
    final a = Acting(drill('screen')).actors.first;
    final p = a.pose(2.7);
    expect(p.yaw, closeTo(bearingOf(const Offset(.63, -.35)), .03));
    expect((p.foot[0].sole - p.foot[1].sole).length, greaterThan(.54));
    expect(p.hips.y, lessThan(.82));
    expect((p.hand[0] - p.hand[1]).length, lessThan(.14));
    for (final i in [0, 1]) {
      expect((p.foot[i].sole - a.pose(3.2).foot[i].sole).length, lessThan(1e-5));
    }
  });
}
