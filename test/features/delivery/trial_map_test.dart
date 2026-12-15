import 'package:flutter_template/features/delivery/presentation/widget/trial_map.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('route dashes fade out just behind the van', () {
    expect(trailFade(.2, 0), 1);
    expect(trailFade(.9, .5), 1);
    expect(trailFade(.2, .5), 0);
    final edge = trailFade(.45, .5);
    expect(edge, inExclusiveRange(0, 1));
    expect(trailFade(.40, .5), lessThan(edge));
  });
}
