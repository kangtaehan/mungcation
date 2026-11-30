import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/models/walk_data.dart';
import 'walking_reroute_test.dart' show mountWalk;

void main() {
  for (final returnOnly in [false, true]) {
    testWidgets(
      'return leg warnings appear only when part of the planned course (returnOnly: $returnOnly)',
      (tester) async {
        final walk = await mountWalk(tester);
        final outward = WalkingRoute(
          '가는 길',
          500,
          400,
          [walk.home, walk.destination.location],
          ['보행로를 따라 이동'],
        );
        final returning = WalkingRoute(
          '돌아오는 길',
          550,
          420,
          [walk.destination.location, walk.home],
          ['자동차전용도로 구간'],
        );
        walk.page.routes = [outward];
        walk.page.returnRoutes = [returning];
        walk.page.routeIsReturnOnly = returnOnly;
        walk.session.changed();
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('산책 정보 펼치기'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.textContaining('편도'),
          180,
          scrollable: find
              .descendant(
                of: find.byKey(const ValueKey('walk-details-list')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(
          find.text('피해야 할 도로 감지'),
          returnOnly ? findsNothing : findsOneWidget,
        );
        if (returnOnly) expect(find.text('안전 정보 부족'), findsOneWidget);
        expect(find.text('안전 정보가 많은 경로'), findsNothing);
      },
    );
  }
}
