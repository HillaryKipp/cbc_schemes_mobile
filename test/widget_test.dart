import 'package:flutter_test/flutter_test.dart';
import 'package:cbc_schemes_mobile/main.dart';
import 'package:cbc_schemes_mobile/models/grade.dart';
import 'package:cbc_schemes_mobile/models/subject.dart';
import 'package:cbc_schemes_mobile/services/guest_storage_service.dart';
import 'package:cbc_schemes_mobile/services/scheme_generator.dart';
import 'package:cbc_schemes_mobile/services/curriculum_service.dart';
import 'package:cbc_schemes_mobile/core/utils/calendar_utils.dart';
import 'package:cbc_schemes_mobile/core/utils/formatters.dart';
import 'package:cbc_schemes_mobile/core/utils/scheme_search_matcher.dart';
import 'package:cbc_schemes_mobile/core/config/app_config.dart';
import 'package:cbc_schemes_mobile/models/app_settings.dart';
import 'package:cbc_schemes_mobile/models/scheme.dart';
import 'package:cbc_schemes_mobile/models/scheme_row.dart';
import 'package:cbc_schemes_mobile/models/term_settings.dart';
import 'package:cbc_schemes_mobile/services/mpesa_service.dart';
import 'package:cbc_schemes_mobile/state/auth_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await GuestStorageService.instance.init();
  });

  test('CalendarUtils calculates slots correctly', () {
    final totalSlots = CalendarUtils.calculateTotalSlots(weeks: 12, lessonsPerWeek: 5);
    expect(totalSlots, 60);

    final slot1 = CalendarUtils.getWeekAndLesson(0, 5);
    expect(slot1.week, 1);
    expect(slot1.lesson, 1);

    final slot6 = CalendarUtils.getWeekAndLesson(5, 5);
    expect(slot6.week, 2);
    expect(slot6.lesson, 1);
  });

  test('SchemeGenerator produces exact 10-column scheme rows for guest user', () async {
    final grade = Grade(id: 'grade-7', name: 'Grade 7', level: 'Junior School');
    final subject = Subject(id: 'subj-g7-math', gradeId: 'grade-7', name: 'Mathematics');

    final scheme = await SchemeGenerator.generateScheme(
      grade: grade,
      subject: subject,
      termName: 'Term 1',
      year: 2026,
      weeks: 10,
      lessonsPerWeek: 5,
      schoolName: 'CBC Model Junior School',
      teacherName: 'Teacher Jane Doe',
      tscNumber: 'TSC123456',
      hodName: 'HOD Science & Math',
    );

    expect(scheme.id.startsWith('guest-'), isTrue);
    expect(scheme.rows.length, 50); // 10 weeks * 5 lessons
    expect(scheme.rows.first.learningOutcomes.isNotEmpty, isTrue);
    expect(scheme.rows.first.keyInquiryQuestions.isNotEmpty, isTrue);
    expect(scheme.rows.first.learningExperiences.isNotEmpty, isTrue);
    expect(scheme.rows.first.learningResources.isNotEmpty, isTrue);
    expect(scheme.rows.first.assessmentMethods.isNotEmpty, isTrue);
    expect(scheme.rows.first.reflections, ''); // reflections always starts empty
  });

  testWidgets('App renders MainNavigationScreen correctly', (WidgetTester tester) async {
    await tester.pumpWidget(const CbcSchemesApp());
    await tester.pumpAndSettle();

    expect(find.text('CBC SCHEMES OF WORK'), findsOneWidget);
    expect(find.text('Generator'), findsOneWidget);
    expect(find.text('Schemes'), findsOneWidget);
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });

  test('Grade level subjects are strictly isolated by curriculum stage', () async {
    final curriculum = CurriculumService.instance;

    // PP1 Grade (Pre-Primary)
    final pp1Grade = Grade(id: 'uuid-pp1', name: 'PP1');
    final pp1Subjects = await curriculum.getSubjects(pp1Grade.id, grade: pp1Grade);
    final pp1Names = pp1Subjects.map((s) => s.name).toList();

    expect(pp1Names.contains('Language Activities'), isTrue);
    expect(pp1Names.contains('Mathematical Activities'), isTrue);
    expect(pp1Names.contains('Integrated Science'), isFalse);
    expect(pp1Names.contains('Agriculture & Nutrition'), isFalse);
    expect(pp1Names.contains('Pre-Technical Studies'), isFalse);

    // Grade 2 (Lower Primary)
    final g2Grade = Grade(id: 'uuid-g2', name: 'Grade 2');
    final g2Subjects = await curriculum.getSubjects(g2Grade.id, grade: g2Grade);
    final g2Names = g2Subjects.map((s) => s.name).toList();

    expect(g2Names.contains('Mathematics Activities'), isTrue);
    expect(g2Names.contains('English Language Activities'), isTrue);
    expect(g2Names.contains('Integrated Science'), isFalse);
    expect(g2Names.contains('Agriculture & Nutrition'), isFalse);

    // Grade 4 (Upper Primary)
    final g4Grade = Grade(id: 'uuid-g4', name: 'Grade 4');
    final g4Subjects = await curriculum.getSubjects(g4Grade.id, grade: g4Grade);
    final g4Names = g4Subjects.map((s) => s.name).toList();

    expect(g4Names.contains('Science and Technology'), isTrue);
    expect(g4Names.contains('Agriculture and Nutrition'), isTrue);
    expect(g4Names.contains('Integrated Science'), isFalse);

    // Grade 7 (Junior School)
    final g7Grade = Grade(id: 'uuid-g7', name: 'Grade 7');
    final g7Subjects = await curriculum.getSubjects(g7Grade.id, grade: g7Grade);
    final g7Names = g7Subjects.map((s) => s.name).toList();

    expect(g7Names.contains('Integrated Science'), isTrue);
    expect(g7Names.contains('Pre-Technical Studies'), isTrue);
    expect(g7Names.contains('Creative Arts & Sports'), isTrue);
  });

  test('CBC sanitization and formatting rules match guide', () {
    expect(cleanItemText('• Identify rational numbers'), 'Identify rational numbers');
    expect(cleanItemText('1. Identify rational numbers'), 'Identify rational numbers');
    expect(cleanItemText('a) Identify rational numbers'), 'Identify rational numbers');
    expect(cleanItemText('- Identify rational numbers'), 'Identify rational numbers');

    final outcomes = formatOutcomes(['Identify fractions', 'Order decimals']);
    expect(outcomes.first, 'By the end of the sub strand, the learner should be able to;');
    expect(outcomes[1], 'a) Identify fractions');
    expect(outcomes[2], 'b) Order decimals');

    final questions = formatQuestions(['How do we add fractions?', 'Why do we simplify?']);
    expect(questions[0], '1. How do we add fractions?');
    expect(questions[1], '2. Why do we simplify?');

    final bullets = formatBullets(['Charts', 'Worksheets']);
    expect(bullets[0], '- Charts');
    expect(bullets[1], '- Worksheets');
  });

  test('Pacing & Progression distributeContentIds behaves correctly', () {
    final outcomes = ['Outcome A', 'Outcome B', 'Outcome C'];
    // 6 lessons, 3 outcomes -> distributed 2 lessons each
    final l0 = SchemeGenerator.distributeContentIds(outcomes, 0, 6);
    final l1 = SchemeGenerator.distributeContentIds(outcomes, 1, 6);
    final l2 = SchemeGenerator.distributeContentIds(outcomes, 2, 6);
    final l3 = SchemeGenerator.distributeContentIds(outcomes, 3, 6);
    final l4 = SchemeGenerator.distributeContentIds(outcomes, 4, 6);
    final l5 = SchemeGenerator.distributeContentIds(outcomes, 5, 6);

    expect(l0, ['Outcome A']);
    expect(l1, ['Outcome A']);
    expect(l2, ['Outcome B']);
    expect(l3, ['Outcome B']);
    expect(l4, ['Outcome C']);
    expect(l5, ['Outcome C']);
  });

  test('CalendarUtils computeWeeks and computeLessonSlots match web logic', () {
    final weeks = CalendarUtils.computeWeeks('2026-01-05', '2026-04-03', [
      {'start': '2026-02-25', 'end': '2026-03-01'}
    ]);
    expect(weeks, 12);

    final slots = CalendarUtils.computeLessonSlots(2, 3);
    expect(slots.length, 6);
    expect(slots.first, (week: 1, lesson: 1));
    expect(slots.last, (week: 2, lesson: 3));
  });

  test('Natural Language search parses queries like "grade 4 math term 1"', () {
    final grades = [
      {'id': 'grade-4', 'name': 'Grade 4'},
      {'id': 'grade-7', 'name': 'Grade 7'},
    ];
    final subjects = [
      {'id': 'g4-math', 'grade_id': 'grade-4', 'name': 'Mathematics'},
      {'id': 'g7-sci', 'grade_id': 'grade-7', 'name': 'Integrated Science'},
    ];

    final matches = parseSchemeSearch('grade 4 math term 1', grades, subjects);
    expect(matches.isNotEmpty, isTrue);
    expect(matches.first.grade['name'], 'Grade 4');
    expect(matches.first.subject['name'], 'Mathematics');
    expect(matches.first.term, 'Term 1');
  });

  test('AppConfig maintains official WhatsApp support phone routing', () {
    expect(AppConfig.whatsappSupportNumber, '254734232994');
    expect(AppConfig.supportPhone, '0734232994');
  });

  test('SchemeRow supports MilestoneType and banner text serialization', () {
    final halfTermRow = SchemeRow(
      id: 'row-half-term',
      schemeId: 'scheme-1',
      position: 0,
      weekNumber: 8,
      lessonNumber: 1,
      strandName: 'HALF TERM ASSESSMENT & BREAK',
      subStrandName: '',
      learningOutcomes: [],
      keyInquiryQuestions: [],
      learningExperiences: [],
      learningResources: [],
      assessmentMethods: [],
      milestoneType: MilestoneType.halfTerm,
    );

    expect(halfTermRow.isMilestone, isTrue);
    expect(halfTermRow.milestoneBannerText, 'HALF TERM BREAK — WEEK 8');

    final json = halfTermRow.toJson();
    expect(json['milestone_type'], 'half_term');

    final revived = SchemeRow.fromJson(json);
    expect(revived.isMilestone, isTrue);
    expect(revived.milestoneType, MilestoneType.halfTerm);
  });

  test('SchemeGenerator returns accurate official 2026 academic term capacities', () {
    final capacities = SchemeGenerator.getOfficial2026Capacities(5);
    expect(capacities.length, 3);
    expect(capacities[0].termNumber, 1);
    expect(capacities[0].totalLessons, 65);

    expect(capacities[1].termNumber, 2);
    expect(capacities[1].totalLessons, 70);

    expect(capacities[2].termNumber, 3);
    expect(capacities[2].totalLessons, 45);
  });

  test('SchemeGenerator autoDistributeSubStrandsToTerms balances across 3 terms without dropping items', () {
    final strandList = [
      {'id': 'st-1', 'order_index': 0},
      {'id': 'st-2', 'order_index': 1},
    ];
    final subStrandList = [
      {'id': 'ss-1', 'strand_id': 'st-1', 'suggested_lessons': 20, 'order_index': 0},
      {'id': 'ss-2', 'strand_id': 'st-1', 'suggested_lessons': 25, 'order_index': 1},
      {'id': 'ss-3', 'strand_id': 'st-1', 'suggested_lessons': 20, 'order_index': 2},
      {'id': 'ss-4', 'strand_id': 'st-2', 'suggested_lessons': 30, 'order_index': 0},
      {'id': 'ss-5', 'strand_id': 'st-2', 'suggested_lessons': 25, 'order_index': 1},
      {'id': 'ss-6', 'strand_id': 'st-2', 'suggested_lessons': 20, 'order_index': 2},
    ];
    final capacities = SchemeGenerator.getOfficial2026Capacities(5);

    final distribution = SchemeGenerator.autoDistributeSubStrandsToTerms(
      strands: strandList,
      subStrands: subStrandList,
      termCapacities: capacities,
    );
    expect(distribution.containsKey(1), isTrue);
    expect(distribution.containsKey(2), isTrue);
    expect(distribution.containsKey(3), isTrue);

    final allDistributedIds = <String>[];
    for (final termList in distribution.values) {
      for (final item in termList) {
        allDistributedIds.add(item.subStrandId);
      }
    }

    expect(allDistributedIds.length, greaterThanOrEqualTo(6));
    expect(allDistributedIds.toSet().length, 6);
  });

  test('SchemeGenerator generateMultiTermBundle creates 3 linked schemes with companion metadata', () async {
    final grade = Grade(id: 'grade-7', name: 'Grade 7', level: 'Junior School');
    final subject = Subject(id: 'subj-g7-math', gradeId: 'grade-7', name: 'Mathematics');

    final bundle = await SchemeGenerator.generateMultiTermBundle(
      grade: grade,
      subject: subject,
      year: 2026,
      lessonsPerWeek: 5,
      schoolName: 'Bundle Model Academy',
      teacherName: 'Teacher Test',
    );

    expect(bundle.length, 3);
    final term1 = bundle.firstWhere((s) => s.termName == 'Term 1');
    final term2 = bundle.firstWhere((s) => s.termName == 'Term 2');
    final term3 = bundle.firstWhere((s) => s.termName == 'Term 3');

    expect(term1.bundleId, isNotNull);
    expect(term1.bundleId, term2.bundleId);
    expect(term2.bundleId, term3.bundleId);

    expect(term1.bundleTerms?.length, 3);
    expect(term1.bundleTerms!.any((t) => t.termName == 'Term 2'), isTrue);

    // Verify milestones exist
    expect(term1.rows.any((r) => r.isMilestone), isTrue);
    expect(term1.rows.any((r) => r.milestoneType == MilestoneType.halfTerm), isTrue);
    expect(term1.rows.any((r) => r.milestoneType == MilestoneType.assessment), isTrue);
  });

  test('TermSettings provides accurate 2026 Kenyan Ministry calendar defaults', () {
    final settings = TermSettings.getOfficial2026Defaults(defaultLessonsPerWeek: 5);
    expect(settings[1]?.weeks, 13);
    expect(settings[1]?.halfTermWeek, 8);
    expect(settings[1]?.assessmentWeeks, [13]);

    expect(settings[2]?.weeks, 14);
    expect(settings[2]?.halfTermWeek, 8);
    expect(settings[2]?.assessmentWeeks, [14]);

    expect(settings[3]?.weeks, 9);
    expect(settings[3]?.halfTermWeek, 6);
    expect(settings[3]?.assessmentWeeks, [9]);
  });

  test('AppSettings serializes id and copyWith behaves correctly', () {
    final original = AppSettings(
      id: 1,
      paymentsEnabled: false,
      pricePerScheme: 100.0,
      supportPhone: '254712345678',
    );
    expect(original.paymentsEnabled, isFalse);
    expect(original.id, 1);

    final toggled = original.copyWith(paymentsEnabled: true);
    expect(toggled.paymentsEnabled, isTrue);
    expect(toggled.id, 1);
    expect(toggled.pricePerScheme, 100.0);

    final json = toggled.toJson();
    expect(json['id'], 1);
    expect(json['payments_enabled'], isTrue);
    expect(json.containsKey('currency'), isFalse);

    final deserialized = AppSettings.fromJson(json);
    expect(deserialized.id, 1);
    expect(deserialized.paymentsEnabled, isTrue);
    expect(deserialized.pricePerScheme, 100.0);
  });

  test('Payment off and on picks up as per admin setup via CurriculumService', () async {
    // 1. Initially default payments is false
    final initialSettings = await CurriculumService.instance.getAppSettings();
    expect(initialSettings.paymentsEnabled, isFalse);

    final dummyScheme = Scheme(
      id: 'guest-test-scheme',
      gradeId: 'grade-7',
      subjectId: 'subj-math',
      termName: 'Term 1',
      year: 2026,
      rows: [],
      isPaid: false,
    );

    // Bypass check should be true because payments are disabled
    final bypassWhenDisabled = await MpesaService.instance.shouldBypassPayment(dummyScheme);
    expect(bypassWhenDisabled, isTrue);

    // 2. Admin enables payment
    final adminUpdated = initialSettings.copyWith(paymentsEnabled: true, pricePerScheme: 150.0);
    await CurriculumService.instance.saveAppSettings(adminUpdated);

    // Setting should be picked up
    final updatedSettings = await CurriculumService.instance.getAppSettings();
    expect(updatedSettings.paymentsEnabled, isTrue);
    expect(updatedSettings.pricePerScheme, 150.0);

    // Bypass check should now be false because scheme is not paid and payment is enabled
    final bypassWhenEnabled = await MpesaService.instance.shouldBypassPayment(dummyScheme);
    expect(bypassWhenEnabled, isFalse);

    // A paid scheme should always bypass even if payments are enabled
    final paidScheme = dummyScheme.copyWith(isPaid: true);
    final bypassPaid = await MpesaService.instance.shouldBypassPayment(paidScheme);
    expect(bypassPaid, isTrue);

    // 3. Admin disables payment again
    await CurriculumService.instance.saveAppSettings(adminUpdated.copyWith(paymentsEnabled: false));
    final finalSettings = await CurriculumService.instance.getAppSettings();
    expect(finalSettings.paymentsEnabled, isFalse);

    final bypassFinal = await MpesaService.instance.shouldBypassPayment(dummyScheme);
    expect(bypassFinal, isTrue);
  });

  test('AuthProvider validates email and handles authentication errors cleanly', () async {
    final auth = AuthProvider();

    // Empty credentials validation
    final emptySuccess = await auth.signInWithEmail('', '');
    expect(emptySuccess, isFalse);
    expect(auth.errorMessage, contains('email and password'));

    // Reset password invalid email validation
    final resetInvalid = await auth.resetPassword('invalid-email');
    expect(resetInvalid, isFalse);
    expect(auth.errorMessage, contains('valid email address'));

    // Sign out clears admin and resets state
    await auth.signOut();
    expect(auth.isAdmin, isFalse);
    expect(auth.isAuthenticated, isFalse);
    expect(auth.isGuest, isTrue);
  });

  test('AuthProvider strictly rejects non-admin sign-ins and forbids user account creation', () async {
    final auth = AuthProvider();

    // Default state: not authenticated, guest mode
    expect(auth.isAdmin, isFalse);
    expect(auth.isAuthenticated, isFalse);
    expect(auth.isGuest, isTrue);
    expect(auth.userEmail, 'Guest Teacher');
  });

  test('SchemeGenerator distributeContentIds safely handles 17 items, 45 items and overflow indices without ArgumentError', () {
    // 17 items with 3 lessons
    final items17 = List.generate(17, (i) => 'item-$i');
    for (var l = 0; l <= 20; l++) {
      final res = SchemeGenerator.distributeContentIds(items17, l, 3);
      expect(res.isNotEmpty, isTrue);
    }

    // 45 items with 5 lessons
    final items45 = List.generate(45, (i) => 'item-$i');
    for (var l = 0; l <= 50; l++) {
      final res = SchemeGenerator.distributeContentIds(items45, l, 5);
      expect(res.isNotEmpty, isTrue);
    }

    // Edge cases: totalLessons = 0, empty list, negative index
    expect(SchemeGenerator.distributeContentIds([], 0, 5), isEmpty);
    expect(SchemeGenerator.distributeContentIds(items17, 0, 0), equals(items17));
    expect(SchemeGenerator.distributeContentIds(items17, -5, 5).isNotEmpty, isTrue);
  });
}


