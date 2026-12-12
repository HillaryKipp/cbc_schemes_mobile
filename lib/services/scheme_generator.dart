import 'dart:math';
import 'package:uuid/uuid.dart';
import '../core/utils/calendar_utils.dart';
import '../core/utils/formatters.dart';
import '../models/grade.dart';
import '../models/subject.dart';
import '../models/strand.dart';
import '../models/reference_book.dart';
import '../models/scheme.dart';
import '../models/scheme_row.dart';
import '../models/guest_scheme.dart';
import '../models/content_bank.dart';
import '../models/term_settings.dart';
import 'curriculum_service.dart';
import 'guest_storage_service.dart';
import 'seed_data.dart';
import 'supabase_service.dart';

typedef SubStrandBank = ({
  List<LearningOutcome> outcomes,
  List<KeyInquiryQuestion> questions,
  List<LearningExperience> experiences,
  List<LearningResource> resources,
  List<AssessmentMethod> assessments,
});

class TermCapacity {
  final int termNumber; // 1, 2, 3
  final int totalLessons;
  TermCapacity({required this.termNumber, required this.totalLessons});
}

class TermSubStrandAssignment {
  final int termNumber;
  final String strandId;
  final String subStrandId;
  int allocatedLessons;
  final int lessonOffset;

  TermSubStrandAssignment({
    required this.termNumber,
    required this.strandId,
    required this.subStrandId,
    required this.allocatedLessons,
    this.lessonOffset = 0,
  });

  TermSubStrandAssignment copyWith({
    int? termNumber,
    String? strandId,
    String? subStrandId,
    int? allocatedLessons,
    int? lessonOffset,
  }) {
    return TermSubStrandAssignment(
      termNumber: termNumber ?? this.termNumber,
      strandId: strandId ?? this.strandId,
      subStrandId: subStrandId ?? this.subStrandId,
      allocatedLessons: allocatedLessons ?? this.allocatedLessons,
      lessonOffset: lessonOffset ?? this.lessonOffset,
    );
  }
}

class SchemeGenerator {
  static const _uuid = Uuid();

  /// Official 2026 Ministry Term Capacities (Term 1: 13 wks, Term 2: 14 wks, Term 3: 9 wks)
  static List<TermCapacity> getOfficial2026Capacities(int lessonsPerWeek) {
    final lpw = lessonsPerWeek > 0 ? lessonsPerWeek : 5;
    return [
      TermCapacity(termNumber: 1, totalLessons: 13 * lpw),
      TermCapacity(termNumber: 2, totalLessons: 14 * lpw),
      TermCapacity(termNumber: 3, totalLessons: 9 * lpw),
    ];
  }

  /// Pacing and progression algorithm matching web src/lib/generate.ts
  static List<String> distributeContentIds(
    List<String> itemIds,
    int lessonIndex,
    int totalLessons,
  ) {
    if (itemIds.isEmpty) return [];
    if (totalLessons <= 1 || itemIds.length == 1) return itemIds;

    final safeLesson = max(0, lessonIndex);

    // Case A: More (or equal) lessons than items (e.g. 15 lessons, 3 outcomes)
    if (totalLessons >= itemIds.length) {
      final idx = ((safeLesson / totalLessons) * itemIds.length)
          .floor()
          .clamp(0, itemIds.length - 1);
      return [itemIds[idx]];
    }

    // Case B: More items than lessons (e.g. 5 items, 2 lessons)
    final start = ((safeLesson / totalLessons) * itemIds.length)
        .floor()
        .clamp(0, itemIds.length - 1);
    final rawEnd = (((safeLesson + 1) / totalLessons) * itemIds.length).floor();
    final end = max(start + 1, rawEnd).clamp(start + 1, itemIds.length);

    if (start < end && end <= itemIds.length) {
      final slice = itemIds.sublist(start, end);
      if (slice.isNotEmpty) return slice;
    }

    return [itemIds[start.clamp(0, itemIds.length - 1)]];
  }

  /// Book-aware filtering matching web src/lib/curriculum.ts filterByBook
  static List<T> filterByBook<T>(
    List<T> items,
    String? bookId,
    String? Function(T) getBookId,
  ) {
    if (bookId == null || bookId.isEmpty) return items;
    final specific = items.where((i) => getBookId(i) == bookId).toList();
    if (specific.isNotEmpty) return specific;
    return items.where((i) => getBookId(i) == null).toList();
  }

  /// Auto-Distribution across 3 Terms matching web src/lib/generate.ts
  /// Distributes sub-strands proportionally by suggested_lessons, preserving order
  /// and splitting cleanly across term boundaries with accurate per-sub-strand lessonOffset.
  static Map<int, List<TermSubStrandAssignment>> autoDistributeSubStrandsToTerms({
    required List<Map<String, dynamic>> strands,
    required List<Map<String, dynamic>> subStrands,
    required List<TermCapacity> termCapacities,
  }) {
    final result = <int, List<TermSubStrandAssignment>>{1: [], 2: [], 3: []};

    if (strands.isEmpty || subStrands.isEmpty) return result;

    // Sort strands sequentially by order_index
    final sortedStrands = List<Map<String, dynamic>>.from(strands)
      ..sort((a, b) => ((a['order_index'] as int?) ?? 0).compareTo((b['order_index'] as int?) ?? 0));

    final ordered = <({Map<String, dynamic> strand, Map<String, dynamic> subStrand})>[];
    for (final strand in sortedStrands) {
      final sSubs = subStrands
          .where((s) => s['strand_id'] == strand['id'])
          .toList()
        ..sort((a, b) => ((a['order_index'] as int?) ?? 0).compareTo((b['order_index'] as int?) ?? 0));
      for (final ss in sSubs) {
        ordered.add((strand: strand, subStrand: ss));
      }
    }

    if (ordered.isEmpty) return result;

    final totalCurriculumLessons = ordered.fold<int>(
      0,
      (sum, entry) => sum + max(1, int.tryParse(entry.subStrand['suggested_lessons']?.toString() ?? '1') ?? 1),
    );

    final capMap = {for (var c in termCapacities) c.termNumber: max(1, c.totalLessons)};
    final cap1 = capMap[1] ?? 65;
    final cap2 = capMap[2] ?? 70;
    final cap3 = capMap[3] ?? 45;
    final totalCap = cap1 + cap2 + cap3;

    final target1 = max(1, ((cap1 / totalCap) * totalCurriculumLessons).round());
    final target2 = max(1, ((cap2 / totalCap) * totalCurriculumLessons).round());
    final target3 = max(1, totalCurriculumLessons - target1 - target2);
    final termTargets = {1: target1, 2: target2, 3: target3};

    var currentTermNum = 1;
    var remainingInCurrentTerm = termTargets[1]!;

    for (final entry in ordered) {
      final totalLessons = max(1, int.tryParse(entry.subStrand['suggested_lessons']?.toString() ?? '1') ?? 1);
      var lessonsToPlace = totalLessons;
      var offset = 0;

      while (lessonsToPlace > 0) {
        if (remainingInCurrentTerm <= 0) {
          if (currentTermNum < 3) {
            currentTermNum += 1;
            remainingInCurrentTerm = termTargets[currentTermNum]!;
          } else {
            // Append remainder to Term 3
            result[3]!.add(TermSubStrandAssignment(
              termNumber: 3,
              strandId: entry.strand['id'] as String,
              subStrandId: entry.subStrand['id'] as String,
              allocatedLessons: lessonsToPlace,
              lessonOffset: offset,
            ));
            break;
          }
        }

        final canTake = min(lessonsToPlace, remainingInCurrentTerm);
        result[currentTermNum]!.add(TermSubStrandAssignment(
          termNumber: currentTermNum,
          strandId: entry.strand['id'] as String,
          subStrandId: entry.subStrand['id'] as String,
          allocatedLessons: canTake,
          lessonOffset: offset,
        ));

        lessonsToPlace -= canTake;
        remainingInCurrentTerm -= canTake;
        offset += canTake;
      }
    }

    return result;
  }

  /// Generation Engine matching web src/lib/generate.ts
  static Future<Scheme> generateScheme({
    required Grade grade,
    required Subject subject,
    ReferenceBook? referenceBook,
    required String termName,
    required int year,
    required int weeks,
    required int lessonsPerWeek,
    String pacingMode = 'progressive', // 'progressive' (default) or 'comprehensive'
    int? halfTermWeek, // null if disabled
    bool halfTermExplicitlySet = false,
    List<int>? assessmentWeeks, // defaults to [weeks] (last week of term)
    List<TermSubStrandAssignment>? assignedSubStrands,
    List<Strand>? preloadedStrands,
    String? bundleId,
    List<BundleTermInfo>? bundleTerms,
    String? schoolName,
    String? teacherName,
    String? tscNumber,
    String? hodName,
  }) async {
    final curriculum = CurriculumService.instance;
    final lpw = lessonsPerWeek > 0 ? lessonsPerWeek : 5;
    final totalSlots = CalendarUtils.calculateTotalSlots(weeks: weeks, lessonsPerWeek: lpw);

    final termNumber = termName.toLowerCase().contains('3')
        ? 3
        : (termName.toLowerCase().contains('2') ? 2 : 1);

    // Default milestone weeks matching Kenyan Academic Calendar & web generate.ts
    final rawHalfTerm = halfTermExplicitlySet
        ? halfTermWeek
        : (halfTermWeek ?? (termNumber == 3 ? 6 : 8));
    final resolvedHalfTermWeek =
        (rawHalfTerm != null && rawHalfTerm >= 1 && rawHalfTerm <= weeks) ? rawHalfTerm : null;
    final validAssessmentWeeks = (assessmentWeeks ?? [weeks])
        .where((w) => w >= 1 && w <= weeks)
        .toList();
    final resolvedAssessmentWeeks = validAssessmentWeeks.isNotEmpty ? validAssessmentWeeks : [weeks];

    // 1. Resolve strands & sub-strands (use preloaded if available, else fetch from Supabase)
    final strands = (preloadedStrands != null && preloadedStrands.isNotEmpty)
        ? preloadedStrands
        : await curriculum.getStrandsWithSubStrands(subject.id);

    // Build fast lookup maps for strand & sub-strand resolution
    final strandById = {for (final s in strands) s.id: s};
    final subStrandById = <String, SubStrand>{};
    for (final s in strands) {
      for (final ss in s.subStrands) {
        subStrandById[ss.id] = ss;
      }
    }

    // Build slot list
    final slots = CalendarUtils.computeLessonSlots(weeks, lpw);

    // Count regular teaching slots (excluding half-term and assessment weeks)
    final regularSlotsCount = slots.where((s) =>
      s.week != resolvedHalfTermWeek && !resolvedAssessmentWeeks.contains(s.week)
    ).length;

    // Determine sub-strands to include (matches web buildSchemeRows)
    final rawPlanEntries = <({
      Strand strand,
      SubStrand subStrand,
      int allocatedLessons,
      int offset,
      int totalSubStrandLessons,
    })>[];

    if (assignedSubStrands != null && assignedSubStrands.isNotEmpty) {
      for (final assign in assignedSubStrands) {
        final strand = strandById[assign.strandId];
        final subStrand = subStrandById[assign.subStrandId];
        if (strand == null || subStrand == null) {
          continue;
        }
        final totalSub = max(1, subStrand.suggestedLessons > 0 ? subStrand.suggestedLessons : assign.allocatedLessons);
        rawPlanEntries.add((
          strand: strand,
          subStrand: subStrand,
          allocatedLessons: max(1, assign.allocatedLessons),
          offset: assign.lessonOffset,
          totalSubStrandLessons: totalSub,
        ));
      }
    } else if (strands.isNotEmpty) {
      // Auto-distribute across 3 terms matching web when no custom assignments passed
      final strandsMap = strands.map((s) => s.toJson()).toList();
      final subStrandsMap = <Map<String, dynamic>>[
        for (final s in strands)
          for (final ss in s.subStrands) ss.toJson(),
      ];
      final defaultCaps = [
        TermCapacity(termNumber: 1, totalLessons: termNumber == 1 ? slots.length : 65),
        TermCapacity(termNumber: 2, totalLessons: termNumber == 2 ? slots.length : 70),
        TermCapacity(termNumber: 3, totalLessons: termNumber == 3 ? slots.length : 45),
      ];
      final distributed = autoDistributeSubStrandsToTerms(
        strands: strandsMap,
        subStrands: subStrandsMap,
        termCapacities: defaultCaps,
      );
      final termAssigns = distributed[termNumber] ?? [];
      for (final assign in termAssigns) {
        final strand = strandById[assign.strandId];
        final subStrand = subStrandById[assign.subStrandId];
        if (strand == null || subStrand == null) continue;
        final totalSub = max(1, subStrand.suggestedLessons > 0 ? subStrand.suggestedLessons : assign.allocatedLessons);
        rawPlanEntries.add((
          strand: strand,
          subStrand: subStrand,
          allocatedLessons: max(1, assign.allocatedLessons),
          offset: assign.lessonOffset,
          totalSubStrandLessons: totalSub,
        ));
      }
    }

    // Fallback to offline seed strands ONLY if Supabase is not initialized
    if (rawPlanEntries.isEmpty && !SupabaseService.instance.isInitialized) {
      final fallbackStrands = SeedData.defaultStrands;
      for (final strand in fallbackStrands) {
        for (final subStrand in strand.subStrands) {
          final suggested = max(1, subStrand.suggestedLessons > 0 ? subStrand.suggestedLessons : 4);
          rawPlanEntries.add((
            strand: strand,
            subStrand: subStrand,
            allocatedLessons: suggested,
            offset: 0,
            totalSubStrandLessons: suggested,
          ));
        }
      }
    }

    // Section 5.3: Zero Blank Slots & Proportional Scaling (matches web buildSchemeRows)
    var scaledPlanEntries = rawPlanEntries;
    final initialLessonsSum = rawPlanEntries.fold<int>(0, (s, e) => s + e.allocatedLessons);

    if (initialLessonsSum > 0 && regularSlotsCount > 0) {
      var assignedSum = 0;
      final tempScaled = <({
        Strand strand,
        SubStrand subStrand,
        int allocatedLessons,
        int offset,
        int totalSubStrandLessons,
      })>[];

      for (final e in rawPlanEntries) {
        final proportional = ((e.allocatedLessons / initialLessonsSum) * regularSlotsCount).round().clamp(1, 999);
        assignedSum += proportional;
        tempScaled.add((
          strand: e.strand,
          subStrand: e.subStrand,
          allocatedLessons: proportional,
          offset: e.offset,
          totalSubStrandLessons: e.totalSubStrandLessons,
        ));
      }

      var diff = regularSlotsCount - assignedSum;
      var ptr = 0;
      while (diff != 0 && tempScaled.isNotEmpty) {
        final cur = tempScaled[ptr % tempScaled.length];
        if (diff > 0) {
          tempScaled[ptr % tempScaled.length] = (
            strand: cur.strand,
            subStrand: cur.subStrand,
            allocatedLessons: cur.allocatedLessons + 1,
            offset: cur.offset,
            totalSubStrandLessons: cur.totalSubStrandLessons,
          );
          diff -= 1;
        } else if (cur.allocatedLessons > 1) {
          tempScaled[ptr % tempScaled.length] = (
            strand: cur.strand,
            subStrand: cur.subStrand,
            allocatedLessons: cur.allocatedLessons - 1,
            offset: cur.offset,
            totalSubStrandLessons: cur.totalSubStrandLessons,
          );
          diff += 1;
        }
        ptr += 1;
        if (ptr > 500) break;
      }
      scaledPlanEntries = tempScaled;
    }

    // 2. Bulk-fetch content banks & global assessment methods in 5 parallel queries (matches web!)
    final allSubStrandIds = scaledPlanEntries.map((e) => e.subStrand.id).toSet().toList();
    final bulkBank = await curriculum.getBulkContentBankForSubStrands(allSubStrandIds);

    final globalAssessments = bulkBank.assessments.where((a) => a.isGlobal).take(3).toList();
    final List<String> defaultAssessmentIds = globalAssessments.map((a) => a.id).toList();
    final List<String> defaultAssessmentNames = globalAssessments.map((a) => a.name).toList();

    if (defaultAssessmentNames.isEmpty) {
      defaultAssessmentNames.addAll([
        'Observation',
        'Oral questions',
        'Written exercises',
      ]);
    }

    final List<SchemeRow> generatedRows = [];
    var planEntryIndex = 0;
    var lessonInCurrentSubStrand = 0;

    for (int slotIdx = 0; slotIdx < totalSlots; slotIdx++) {
      final slotInfo = CalendarUtils.getWeekAndLesson(slotIdx, lpw);
      final isHalfTerm = resolvedHalfTermWeek != null && slotInfo.week == resolvedHalfTermWeek;
      final isAssessment = resolvedAssessmentWeeks.contains(slotInfo.week);

      // 1. Combined Mid-Term Break + Assessment Week (matches web)
      if (isHalfTerm && isAssessment) {
        generatedRows.add(
          SchemeRow(
            id: 'guest-${_uuid.v4()}-r$slotIdx',
            weekNumber: slotInfo.week,
            lessonNumber: slotInfo.lesson,
            strandId: null,
            subStrandId: null,
            customStrand: 'MID-TERM & ASSESSMENT',
            customSubStrand: 'MID-TERM & ASSESSMENT',
            strandName: 'MID-TERM & ASSESSMENT',
            subStrandName: 'MID-TERM & ASSESSMENT',
            learningOutcomeIds: [],
            keyInquiryQuestionIds: [],
            learningExperienceIds: [],
            learningResourceIds: [],
            assessmentMethodIds: [],
            learningOutcomes: ['MID-TERM & ASSESSMENT'],
            keyInquiryQuestions: ['MID-TERM & ASSESSMENT'],
            learningExperiences: ['MID-TERM & ASSESSMENT'],
            learningResources: ['MID-TERM & ASSESSMENT'],
            assessmentMethods: ['MID-TERM & ASSESSMENT'],
            reflections: 'MID-TERM & ASSESSMENT',
            position: slotIdx,
            milestoneType: MilestoneType.halfTerm,
          ),
        );
        continue;
      }

      // 2. Half Term Week (matches web)
      if (isHalfTerm) {
        generatedRows.add(
          SchemeRow(
            id: 'guest-${_uuid.v4()}-r$slotIdx',
            weekNumber: slotInfo.week,
            lessonNumber: slotInfo.lesson,
            strandId: null,
            subStrandId: null,
            customStrand: 'MID-TERM',
            customSubStrand: 'MID-TERM',
            strandName: 'MID-TERM',
            subStrandName: 'MID-TERM',
            learningOutcomeIds: [],
            keyInquiryQuestionIds: [],
            learningExperienceIds: [],
            learningResourceIds: [],
            assessmentMethodIds: [],
            learningOutcomes: ['MID-TERM'],
            keyInquiryQuestions: ['MID-TERM'],
            learningExperiences: ['MID-TERM'],
            learningResources: ['MID-TERM'],
            assessmentMethods: ['MID-TERM'],
            reflections: 'MID-TERM',
            position: slotIdx,
            milestoneType: MilestoneType.halfTerm,
          ),
        );
        continue;
      }

      // 3. Assessment Week (matches web)
      if (isAssessment) {
        generatedRows.add(
          SchemeRow(
            id: 'guest-${_uuid.v4()}-r$slotIdx',
            weekNumber: slotInfo.week,
            lessonNumber: slotInfo.lesson,
            strandId: null,
            subStrandId: null,
            customStrand: 'ASSESSMENT',
            customSubStrand: 'ASSESSMENT',
            strandName: 'ASSESSMENT',
            subStrandName: 'ASSESSMENT',
            learningOutcomeIds: [],
            keyInquiryQuestionIds: [],
            learningExperienceIds: [],
            learningResourceIds: [],
            assessmentMethodIds: [],
            learningOutcomes: ['ASSESSMENT'],
            keyInquiryQuestions: ['ASSESSMENT'],
            learningExperiences: ['ASSESSMENT'],
            learningResources: ['ASSESSMENT'],
            assessmentMethods: ['ASSESSMENT'],
            reflections: 'ASSESSMENT',
            position: slotIdx,
            milestoneType: MilestoneType.assessment,
          ),
        );
        continue;
      }

      // 4. Regular Teaching Slot
      if (scaledPlanEntries.isEmpty) {
        generatedRows.add(
          SchemeRow(
            id: 'guest-${_uuid.v4()}-r$slotIdx',
            weekNumber: slotInfo.week,
            lessonNumber: slotInfo.lesson,
            strandId: null,
            subStrandId: null,
            customStrand: 'REVISION',
            customSubStrand: 'PRACTICE & REVISION',
            strandName: 'REVISION',
            subStrandName: 'PRACTICE & REVISION',
            learningOutcomeIds: [],
            keyInquiryQuestionIds: [],
            learningExperienceIds: [],
            learningResourceIds: [],
            assessmentMethodIds: defaultAssessmentIds,
            learningOutcomes: formatOutcomes(['REVISION']),
            keyInquiryQuestions: formatQuestions(['REVISION']),
            learningExperiences: formatBullets(['Collaborative problem solving and remedial exercises.']),
            learningResources: formatBullets(['Reference books, practice worksheets']),
            assessmentMethods: formatBullets(defaultAssessmentNames),
            reflections: '',
            position: slotIdx,
          ),
        );
        continue;
      }

      // Advance to next entry if needed
      while (planEntryIndex < scaledPlanEntries.length &&
          lessonInCurrentSubStrand >= scaledPlanEntries[planEntryIndex].allocatedLessons) {
        planEntryIndex++;
        lessonInCurrentSubStrand = 0;
      }

      // If we reached the end of entries, wrap around smoothly
      if (planEntryIndex >= scaledPlanEntries.length) {
        planEntryIndex = 0;
        lessonInCurrentSubStrand = 0;
      }

      final currentEntry = scaledPlanEntries[planEntryIndex];

      final strand = currentEntry.strand;
      final subStrand = currentEntry.subStrand;
      final totalLessonsForSub = currentEntry.totalSubStrandLessons;
      final effectiveLessonIdx = currentEntry.offset + lessonInCurrentSubStrand;

      final outcomes = filterByBook<LearningOutcome>(
        bulkBank.outcomesBySubStrand[subStrand.id] ?? const [],
        referenceBook?.id,
        (o) => o.referenceBookId,
      );
      final questions = filterByBook<KeyInquiryQuestion>(
        bulkBank.questionsBySubStrand[subStrand.id] ?? const [],
        referenceBook?.id,
        (q) => q.referenceBookId,
      );
      final experiences = filterByBook<LearningExperience>(
        bulkBank.experiencesBySubStrand[subStrand.id] ?? const [],
        referenceBook?.id,
        (e) => e.referenceBookId,
      );
      final resources = filterByBook<LearningResource>(
        bulkBank.resourcesBySubStrand[subStrand.id] ?? const [],
        referenceBook?.id,
        (r) => r.referenceBookId,
      );

      final resourceIds = resources.map((r) => r.id).toList();
      final resourceTexts = formatBullets(resources.map((r) => r.title).toList());

      List<String> rowOutcomeIds;
      List<String> rawOutcomeTexts;
      List<String> rowQuestionIds;
      List<String> rawQuestionTexts;
      List<String> rowExperienceIds;
      List<String> rawExperienceTexts;

      if (pacingMode == 'progressive') {
        final outcomeIdxs = distributeContentIds(
          List.generate(outcomes.length, (i) => i.toString()),
          effectiveLessonIdx,
          max(1, totalLessonsForSub),
        );
        final pickedOutcomes = outcomeIdxs.map((s) => outcomes[int.parse(s)]).toList();
        rowOutcomeIds = pickedOutcomes.map((o) => o.id).toList();
        rawOutcomeTexts = pickedOutcomes.map((o) => o.content).toList();

        final questionIdxs = distributeContentIds(
          List.generate(questions.length, (i) => i.toString()),
          effectiveLessonIdx,
          max(1, totalLessonsForSub),
        );
        final pickedQuestions = questionIdxs.map((s) => questions[int.parse(s)]).toList();
        rowQuestionIds = pickedQuestions.map((q) => q.id).toList();
        rawQuestionTexts = pickedQuestions.map((q) => q.question).toList();

        final expIdxs = distributeContentIds(
          List.generate(experiences.length, (i) => i.toString()),
          effectiveLessonIdx,
          max(1, totalLessonsForSub),
        );
        final pickedExp = expIdxs.map((s) => experiences[int.parse(s)]).toList();
        rowExperienceIds = pickedExp.map((e) => e.id).toList();
        rawExperienceTexts = pickedExp.map((e) => e.description).toList();
      } else {
        rowOutcomeIds = outcomes.map((o) => o.id).toList();
        rawOutcomeTexts = outcomes.map((o) => o.content).toList();

        rowQuestionIds = questions.map((q) => q.id).toList();
        rawQuestionTexts = questions.map((q) => q.question).toList();

        rowExperienceIds = experiences.map((e) => e.id).toList();
        rawExperienceTexts = experiences.map((e) => e.description).toList();
      }

      final row = SchemeRow(
        id: 'guest-${_uuid.v4()}-r$slotIdx',
        weekNumber: slotInfo.week,
        lessonNumber: slotInfo.lesson,
        strandId: strand.id,
        subStrandId: subStrand.id,
        strandName: strand.name,
        subStrandName: subStrand.name,
        learningOutcomeIds: rowOutcomeIds,
        keyInquiryQuestionIds: rowQuestionIds,
        learningExperienceIds: rowExperienceIds,
        learningResourceIds: resourceIds,
        assessmentMethodIds: defaultAssessmentIds,
        learningOutcomes: formatOutcomes(rawOutcomeTexts),
        keyInquiryQuestions: formatQuestions(rawQuestionTexts),
        learningExperiences: formatBullets(rawExperienceTexts),
        learningResources: resourceTexts,
        assessmentMethods: formatBullets(defaultAssessmentNames),
        reflections: '',
        position: slotIdx,
      );

      generatedRows.add(row);
      lessonInCurrentSubStrand++;
    }

    // Cache teacher profile
    await GuestStorageService.instance.saveTeacherProfile(
      schoolName: schoolName,
      teacherName: teacherName,
      tscNumber: tscNumber,
      hodName: hodName,
    );

    final supabase = SupabaseService.instance;

    // 5. Authenticated flow: Insert directly to Postgres
    if (supabase.isAuthenticated && supabase.currentUser != null) {
      try {
        final userId = supabase.currentUser!.id;
        final schemeRes = await supabase.client.from('schemes').insert({
          'user_id': userId,
          'grade_id': grade.id,
          'subject_id': subject.id,
          'reference_book_id': referenceBook?.id,
          'term_name': termName,
          'year': year,
          'school_name': schoolName,
          'teacher_name': teacherName,
          'tsc_number': tscNumber,
          'hod_name': hodName,
          'is_paid': false,
          if (bundleId != null) 'bundle_id': bundleId,
        }).select().single();

        final createdSchemeId = schemeRes['id'] as String;
        final rowsToInsert = generatedRows.map((r) => r.toPostgresPayload(createdSchemeId)).toList();

        if (rowsToInsert.isNotEmpty) {
          await supabase.client.from('scheme_rows').insert(rowsToInsert);
        }

        return Scheme.fromJson(schemeRes, rows: generatedRows).copyWith(
          bundleId: bundleId,
          bundleTerms: bundleTerms,
        );
      } catch (e) {
        // Fallback to guest storage if cloud insert fails
      }
    }

    // Guest Flow: Store in local GuestStorageService
    final guestId = 'guest-${_uuid.v4()}';
    final guestScheme = GuestScheme(
      id: guestId,
      createdAt: DateTime.now().toIso8601String(),
      gradeId: grade.id,
      subjectId: subject.id,
      referenceBookId: referenceBook?.id,
      termName: termName,
      year: year,
      schoolName: schoolName,
      teacherName: teacherName,
      tscNumber: tscNumber,
      hodName: hodName,
      isPaid: false,
      bundleId: bundleId,
      bundleTerms: bundleTerms,
      gradeName: grade.name,
      subjectName: subject.name,
      referenceBookTitle: referenceBook?.title,
      rows: generatedRows.map(GuestRow.fromSchemeRow).toList(),
    );

    await GuestStorageService.instance.saveGuestScheme(guestScheme);
    return guestScheme.toScheme();
  }

  /// Multi-Term Academic Bundle Generation (generateMultiTermBundle) Section 5.5
  /// Generates Term 1, Term 2, and Term 3 in a single batch linked by a shared bundleId
  static Future<List<Scheme>> generateMultiTermBundle({
    required Grade grade,
    required Subject subject,
    ReferenceBook? referenceBook,
    required int year,
    required int lessonsPerWeek,
    String pacingMode = 'progressive',
    Map<int, List<TermSubStrandAssignment>>? customAssignments,
    Map<int, TermSettings>? customTermSettings,
    List<Strand>? preloadedStrands,
    String? schoolName,
    String? teacherName,
    String? tscNumber,
    String? hodName,
  }) async {
    final curriculum = CurriculumService.instance;
    final lpw = lessonsPerWeek > 0 ? lessonsPerWeek : 5;
    final sharedBundleId = 'bundle-${_uuid.v4()}';

    // Load strands once for the whole bundle
    final strands = (preloadedStrands != null && preloadedStrands.isNotEmpty)
        ? preloadedStrands
        : await curriculum.getStrandsWithSubStrands(subject.id);

    // 1. Resolve sub-strand distribution
    Map<int, List<TermSubStrandAssignment>> distribution;
    if (customAssignments != null && customAssignments.isNotEmpty) {
      distribution = customAssignments;
    } else {
      final strandsMap = strands.map((s) => s.toJson()).toList();
      final subStrandsMap = <Map<String, dynamic>>[];
      for (final s in strands) {
        for (final ss in s.subStrands) {
          subStrandsMap.add(ss.toJson());
        }
      }
      final capacities = getOfficial2026Capacities(lpw);
      distribution = autoDistributeSubStrandsToTerms(
        strands: strandsMap,
        subStrands: subStrandsMap,
        termCapacities: capacities,
      );
    }

    final t1Settings = customTermSettings?[1];
    final t2Settings = customTermSettings?[2];
    final t3Settings = customTermSettings?[3];

    // Placeholder bundle terms info
    final bundleTerms = [
      BundleTermInfo(termNumber: 1, schemeId: '', termName: 'Term 1'),
      BundleTermInfo(termNumber: 2, schemeId: '', termName: 'Term 2'),
      BundleTermInfo(termNumber: 3, schemeId: '', termName: 'Term 3'),
    ];

    // 4. Generate Term 1
    final t1Weeks = t1Settings?.weeks ?? 13;
    final t1Lpw = t1Settings?.lessonsPerWeek ?? lpw;
    final term1Scheme = await generateScheme(
      grade: grade,
      subject: subject,
      referenceBook: referenceBook,
      termName: 'Term 1',
      year: year,
      weeks: t1Weeks,
      lessonsPerWeek: t1Lpw,
      pacingMode: pacingMode,
      halfTermWeek: t1Settings != null ? (t1Settings.includeHalfTerm ? t1Settings.halfTermWeek : null) : 8,
      halfTermExplicitlySet: t1Settings != null,
      assessmentWeeks: t1Settings?.assessmentWeeks ?? [t1Weeks],
      assignedSubStrands: distribution[1] ?? [],
      preloadedStrands: strands,
      bundleId: sharedBundleId,
      bundleTerms: bundleTerms,
      schoolName: schoolName,
      teacherName: teacherName,
      tscNumber: tscNumber,
      hodName: hodName,
    );

    // 5. Generate Term 2
    final t2Weeks = t2Settings?.weeks ?? 14;
    final t2Lpw = t2Settings?.lessonsPerWeek ?? lpw;
    final term2Scheme = await generateScheme(
      grade: grade,
      subject: subject,
      referenceBook: referenceBook,
      termName: 'Term 2',
      year: year,
      weeks: t2Weeks,
      lessonsPerWeek: t2Lpw,
      pacingMode: pacingMode,
      halfTermWeek: t2Settings != null ? (t2Settings.includeHalfTerm ? t2Settings.halfTermWeek : null) : 8,
      halfTermExplicitlySet: t2Settings != null,
      assessmentWeeks: t2Settings?.assessmentWeeks ?? [t2Weeks],
      assignedSubStrands: distribution[2] ?? [],
      preloadedStrands: strands,
      bundleId: sharedBundleId,
      bundleTerms: bundleTerms,
      schoolName: schoolName,
      teacherName: teacherName,
      tscNumber: tscNumber,
      hodName: hodName,
    );

    // 6. Generate Term 3
    final t3Weeks = t3Settings?.weeks ?? 9;
    final t3Lpw = t3Settings?.lessonsPerWeek ?? lpw;
    final term3Scheme = await generateScheme(
      grade: grade,
      subject: subject,
      referenceBook: referenceBook,
      termName: 'Term 3',
      year: year,
      weeks: t3Weeks,
      lessonsPerWeek: t3Lpw,
      pacingMode: pacingMode,
      halfTermWeek: t3Settings != null ? (t3Settings.includeHalfTerm ? t3Settings.halfTermWeek : null) : 6,
      halfTermExplicitlySet: t3Settings != null,
      assessmentWeeks: t3Settings?.assessmentWeeks ?? [t3Weeks],
      assignedSubStrands: distribution[3] ?? [],
      preloadedStrands: strands,
      bundleId: sharedBundleId,
      bundleTerms: bundleTerms,
      schoolName: schoolName,
      teacherName: teacherName,
      tscNumber: tscNumber,
      hodName: hodName,
    );

    // 7. Update companion scheme IDs in bundleTerms
    final completedBundleTerms = [
      BundleTermInfo(termNumber: 1, schemeId: term1Scheme.id, termName: 'Term 1'),
      BundleTermInfo(termNumber: 2, schemeId: term2Scheme.id, termName: 'Term 2'),
      BundleTermInfo(termNumber: 3, schemeId: term3Scheme.id, termName: 'Term 3'),
    ];

    final updated1 = term1Scheme.copyWith(bundleTerms: completedBundleTerms);
    final updated2 = term2Scheme.copyWith(bundleTerms: completedBundleTerms);
    final updated3 = term3Scheme.copyWith(bundleTerms: completedBundleTerms);

    // Save updated bundleTerms in local storage
    if (term1Scheme.id.startsWith('guest-')) {
      await GuestStorageService.instance.saveGuestScheme(updated1.toGuestScheme());
    }
    if (term2Scheme.id.startsWith('guest-')) {
      await GuestStorageService.instance.saveGuestScheme(updated2.toGuestScheme());
    }
    if (term3Scheme.id.startsWith('guest-')) {
      await GuestStorageService.instance.saveGuestScheme(updated3.toGuestScheme());
    }

    return [updated1, updated2, updated3];
  }
}
