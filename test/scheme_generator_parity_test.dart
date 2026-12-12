import 'package:flutter_test/flutter_test.dart';
import 'package:cbc_schemes_mobile/models/content_bank.dart';
import 'package:cbc_schemes_mobile/services/scheme_generator.dart';

void main() {
  group('SchemeGenerator web parity', () {
    test('autoDistributeSubStrandsToTerms matches web Grade 4 Math Term 1 distribution', () {
      final strands = [
        {'id': 's-numbers', 'name': 'Numbers', 'order_index': 0},
        {'id': 's-measure', 'name': 'Measurement', 'order_index': 1},
        {'id': 's-geom', 'name': 'Geometry', 'order_index': 2},
        {'id': 's-data', 'name': 'Data Handling', 'order_index': 3},
      ];

      final subStrands = [
        {'id': 'ss-wn', 'strand_id': 's-numbers', 'name': 'Whole Numbers', 'order_index': 0, 'suggested_lessons': 10},
        {'id': 'ss-add', 'strand_id': 's-numbers', 'name': 'Addition', 'order_index': 1, 'suggested_lessons': 8},
        {'id': 'ss-sub', 'strand_id': 's-numbers', 'name': 'Subtraction', 'order_index': 2, 'suggested_lessons': 8},
        {'id': 'ss-mul', 'strand_id': 's-numbers', 'name': 'Multiplication', 'order_index': 3, 'suggested_lessons': 8},
        {'id': 'ss-div', 'strand_id': 's-numbers', 'name': 'Division', 'order_index': 4, 'suggested_lessons': 8},
        {'id': 'ss-frac', 'strand_id': 's-numbers', 'name': 'Fractions', 'order_index': 5, 'suggested_lessons': 6},
        {'id': 'ss-dec', 'strand_id': 's-numbers', 'name': 'Decimals', 'order_index': 6, 'suggested_lessons': 10},
        {'id': 'ss-let', 'strand_id': 's-numbers', 'name': 'Use of Letters', 'order_index': 7, 'suggested_lessons': 6},
        {'id': 'ss-len', 'strand_id': 's-measure', 'name': 'Length', 'order_index': 0, 'suggested_lessons': 10},
        {'id': 'ss-area', 'strand_id': 's-measure', 'name': 'Area', 'order_index': 1, 'suggested_lessons': 8},
        {'id': 'ss-vol', 'strand_id': 's-measure', 'name': 'Volume', 'order_index': 2, 'suggested_lessons': 8},
        {'id': 'ss-cap', 'strand_id': 's-measure', 'name': 'Capacity', 'order_index': 3, 'suggested_lessons': 8},
        {'id': 'ss-mass', 'strand_id': 's-measure', 'name': 'Mass', 'order_index': 4, 'suggested_lessons': 8},
        {'id': 'ss-time', 'strand_id': 's-measure', 'name': 'Time', 'order_index': 5, 'suggested_lessons': 10},
        {'id': 'ss-money', 'strand_id': 's-measure', 'name': 'Money', 'order_index': 6, 'suggested_lessons': 10},
        {'id': 'ss-pos', 'strand_id': 's-geom', 'name': 'Position and Direction', 'order_index': 0, 'suggested_lessons': 6},
        {'id': 'ss-ang', 'strand_id': 's-geom', 'name': 'Angles', 'order_index': 1, 'suggested_lessons': 5},
        {'id': 'ss-plane', 'strand_id': 's-geom', 'name': 'Plane Figures', 'order_index': 2, 'suggested_lessons': 5},
        {'id': 'ss-data', 'strand_id': 's-data', 'name': 'Data', 'order_index': 0, 'suggested_lessons': 10},
      ];

      final dist = SchemeGenerator.autoDistributeSubStrandsToTerms(
        strands: strands,
        subStrands: subStrands,
        termCapacities: SchemeGenerator.getOfficial2026Capacities(5),
      );

      final t1 = dist[1]!;
      expect(t1.map((a) => a.subStrandId).toList(), [
        'ss-wn',
        'ss-add',
        'ss-sub',
        'ss-mul',
        'ss-div',
        'ss-frac',
        'ss-dec',
      ]);
      expect(t1.map((a) => a.allocatedLessons).toList(), [10, 8, 8, 8, 8, 6, 7]);
      // Every sub-strand starting in Term 1 MUST have lessonOffset == 0 (never accumulated across sub-strands!)
      expect(t1.every((a) => a.lessonOffset == 0), isTrue);

      // Decimals carries over into Term 2 with offset == 7 (3 remaining lessons)
      final t2 = dist[2]!;
      expect(t2.first.subStrandId, 'ss-dec');
      expect(t2.first.lessonOffset, 7);
      expect(t2.first.allocatedLessons, 3);
    });

    test('distributeContentIds progresses sequentially without wrapping around', () {
      final outcomes = ['o0', 'o1', 'o2', 'o3'];
      // 6 lessons for 4 outcomes (like Fractions)
      final picked = [
        for (int i = 0; i < 6; i++) SchemeGenerator.distributeContentIds(outcomes, i, 6).first,
      ];
      expect(picked, ['o0', 'o0', 'o1', 'o2', 'o2', 'o3']);

      // When lessonIndex exceeds totalLessons, clamps to last item instead of wrapping to o0
      expect(SchemeGenerator.distributeContentIds(outcomes, 10, 6), ['o3']);
    });

    test('filterByBook falls back to generic items when book has no specific items', () {
      final items = [
        LearningOutcome(id: '1', subStrandId: 'ss', referenceBookId: null, content: 'Generic'),
        LearningOutcome(id: '2', subStrandId: 'ss', referenceBookId: 'book-a', content: 'Book A'),
      ];

      final forBookA = SchemeGenerator.filterByBook(items, 'book-a', (o) => o.referenceBookId);
      expect(forBookA.map((e) => e.id).toList(), ['2']);

      final forBookB = SchemeGenerator.filterByBook(items, 'book-b', (o) => o.referenceBookId);
      expect(forBookB.map((e) => e.id).toList(), ['1']);
    });
  });
}
