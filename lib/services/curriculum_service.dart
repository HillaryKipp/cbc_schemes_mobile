import 'package:flutter/foundation.dart';
import '../models/grade.dart';
import '../models/subject.dart';
import '../models/strand.dart';
import '../models/reference_book.dart';
import '../models/content_bank.dart';
import '../models/term_template.dart';
import '../models/app_settings.dart';
import 'guest_storage_service.dart';
import 'supabase_service.dart';
import 'seed_data.dart';

class CurriculumService {
  static CurriculumService? _instance;
  static CurriculumService get instance => _instance ??= CurriculumService._();

  CurriculumService._();

  final _supabase = SupabaseService.instance;
  List<Grade> _cachedGrades = [];
  AppSettings? _cachedAppSettings;

  bool _isUuid(String id) {
    return RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(id);
  }

  /// Fetch all grades
  Future<List<Grade>> getGrades() async {
    if (_supabase.isInitialized) {
      try {
        final res = await _supabase.client
            .from('grades')
            .select()
            .order('order_index', ascending: true);
        if (res.isNotEmpty) {
          _cachedGrades = (res as List).map((e) => Grade.fromJson(e as Map<String, dynamic>)).toList();
          return _cachedGrades;
        }
      } catch (e) {
        debugPrint('Error loading grades from Supabase: $e');
      }
    }
    _cachedGrades = SeedData.defaultGrades;
    return _cachedGrades;
  }

  /// Fetch subjects for a specific grade
  Future<List<Subject>> getSubjects(String gradeId, {Grade? grade}) async {
    if (_supabase.isInitialized) {
      if (_isUuid(gradeId)) {
        try {
          final res = await _supabase.client
              .from('subjects')
              .select()
              .eq('grade_id', gradeId)
              .order('order_index', ascending: true);
          return (res as List).map((e) => Subject.fromJson(e as Map<String, dynamic>)).toList();
        } catch (e) {
          debugPrint('Error loading subjects from Supabase: $e');
          return [];
        }
      }
      return [];
    }

    // Resolve grade from argument, cache, or seed data to ensure grade-level accuracy (Offline/Mock only)
    Grade? resolvedGrade = grade;
    if (resolvedGrade == null) {
      for (final g in _cachedGrades) {
        if (g.id == gradeId) {
          resolvedGrade = g;
          break;
        }
      }
    }
    if (resolvedGrade == null) {
      for (final g in SeedData.defaultGrades) {
        if (g.id == gradeId) {
          resolvedGrade = g;
          break;
        }
      }
    }

    return SeedData.getSubjectsForGrade(gradeId: gradeId, grade: resolvedGrade);
  }

  /// Fetch reference books for a subject
  Future<List<ReferenceBook>> getReferenceBooks(String subjectId) async {
    if (_supabase.isInitialized) {
      if (_isUuid(subjectId)) {
        try {
          final res = await _supabase.client
              .from('reference_books')
              .select()
              .eq('subject_id', subjectId)
              .order('name', ascending: true);
          return (res as List).map((e) => ReferenceBook.fromJson(e as Map<String, dynamic>)).toList();
        } catch (e) {
          debugPrint('Error loading reference books: $e');
          return [];
        }
      }
      return [];
    }
    final filtered = SeedData.defaultReferenceBooks.where((b) => b.subjectId == subjectId).toList();
    if (filtered.isNotEmpty) return filtered;
    return [
      ReferenceBook(
        id: 'book-$subjectId-klb',
        subjectId: subjectId,
        title: 'KLB Top Mark Curriculum Course Book',
        publisher: 'Kenya Literature Bureau (KLB)',
        edition: 'KICD Approved',
      ),
      ReferenceBook(
        id: 'book-$subjectId-oxford',
        subjectId: subjectId,
        title: 'Oxford Headstart Series',
        publisher: 'Oxford University Press',
        edition: 'KICD Approved',
      ),
      ReferenceBook(
        id: 'book-$subjectId-longhorn',
        subjectId: subjectId,
        title: 'Longhorn Active Learning Series',
        publisher: 'Longhorn Publishers',
        edition: 'KICD Approved',
      ),
    ];
  }

  /// Fetch strands and sub-strands ordered by order_index
  Future<List<Strand>> getStrandsWithSubStrands(String subjectId) async {
    if (_supabase.isInitialized && _isUuid(subjectId)) {
      Object? lastError;
      for (int attempt = 0; attempt < 2; attempt++) {
        try {
          final strandsRes = await _supabase.client
              .from('strands')
              .select('*, sub_strands(*)')
              .eq('subject_id', subjectId)
              .order('order_index', ascending: true);

          return (strandsRes as List).map((strandJson) {
            final subStrandsRaw = strandJson['sub_strands'] as List<dynamic>? ?? [];
            final subStrands = subStrandsRaw
                .map((s) => SubStrand.fromJson(s as Map<String, dynamic>))
                .toList()
              ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
            return Strand.fromJson(strandJson as Map<String, dynamic>, subStrands: subStrands);
          }).toList();
        } catch (e) {
          lastError = e;
          debugPrint('Error loading strands with sub-strands (attempt ${attempt + 1}): $e');
          if (attempt == 0) {
            await Future.delayed(const Duration(milliseconds: 400));
          }
        }
      }
      throw Exception('Unable to load curriculum strands from server. Please check your internet connection and try again. ($lastError)');
    }
    final filtered = SeedData.defaultStrands.where((s) => s.subjectId == subjectId).toList();
    if (filtered.isNotEmpty) return filtered;
    return SeedData.defaultStrands;
  }

  /// Fetch all assessment methods directly from Supabase (matches web fetchAssessmentMethods)
  Future<List<AssessmentMethod>> getAssessmentMethods() async {
    if (_supabase.isInitialized) {
      for (int attempt = 0; attempt < 2; attempt++) {
        try {
          final res = await _supabase.client
              .from('assessment_methods')
              .select()
              .order('order_index', ascending: true);
          return (res as List)
              .map((e) => AssessmentMethod.fromJson(e as Map<String, dynamic>))
              .toList();
        } catch (e) {
          debugPrint('Error loading assessment methods (attempt ${attempt + 1}): $e');
          if (attempt == 0) {
            await Future.delayed(const Duration(milliseconds: 300));
          }
        }
      }
    }
    return SeedData.defaultAssessments;
  }

  /// Bulk-fetch Content Banks for multiple SubStrands in 5 parallel queries (matches web fetchContent)
  Future<({
    Map<String, List<LearningOutcome>> outcomesBySubStrand,
    Map<String, List<KeyInquiryQuestion>> questionsBySubStrand,
    Map<String, List<LearningExperience>> experiencesBySubStrand,
    Map<String, List<LearningResource>> resourcesBySubStrand,
    List<AssessmentMethod> assessments,
  })> getBulkContentBankForSubStrands(List<String> subStrandIds) async {
    final uniqueIds = subStrandIds.toSet().toList();
    final outcomesMap = <String, List<LearningOutcome>>{
      for (final id in uniqueIds) id: [],
    };
    final questionsMap = <String, List<KeyInquiryQuestion>>{
      for (final id in uniqueIds) id: [],
    };
    final experiencesMap = <String, List<LearningExperience>>{
      for (final id in uniqueIds) id: [],
    };
    final resourcesMap = <String, List<LearningResource>>{
      for (final id in uniqueIds) id: [],
    };

    if (uniqueIds.isEmpty) {
      final assessments = await getAssessmentMethods();
      return (
        outcomesBySubStrand: outcomesMap,
        questionsBySubStrand: questionsMap,
        experiencesBySubStrand: experiencesMap,
        resourcesBySubStrand: resourcesMap,
        assessments: assessments,
      );
    }

    final uuidIds = uniqueIds.where(_isUuid).toList();
    if (_supabase.isInitialized && uuidIds.isNotEmpty) {
      Object? lastError;
      for (int attempt = 0; attempt < 2; attempt++) {
        try {
          final results = await Future.wait([
            _supabase.client
                .from('learning_outcomes')
                .select()
                .inFilter('sub_strand_id', uuidIds)
                .order('order_index', ascending: true),
            _supabase.client
                .from('key_inquiry_questions')
                .select()
                .inFilter('sub_strand_id', uuidIds)
                .order('order_index', ascending: true),
            _supabase.client
                .from('learning_experiences')
                .select()
                .inFilter('sub_strand_id', uuidIds)
                .order('order_index', ascending: true),
            _supabase.client
                .from('learning_resources')
                .select()
                .inFilter('sub_strand_id', uuidIds)
                .order('order_index', ascending: true),
            _supabase.client
                .from('assessment_methods')
                .select()
                .order('order_index', ascending: true),
          ]);

          for (final item in (results[0] as List)) {
            final o = LearningOutcome.fromJson(item as Map<String, dynamic>);
            outcomesMap.putIfAbsent(o.subStrandId, () => []).add(o);
          }
          for (final item in (results[1] as List)) {
            final q = KeyInquiryQuestion.fromJson(item as Map<String, dynamic>);
            questionsMap.putIfAbsent(q.subStrandId, () => []).add(q);
          }
          for (final item in (results[2] as List)) {
            final ex = LearningExperience.fromJson(item as Map<String, dynamic>);
            experiencesMap.putIfAbsent(ex.subStrandId, () => []).add(ex);
          }
          for (final item in (results[3] as List)) {
            final r = LearningResource.fromJson(item as Map<String, dynamic>);
            resourcesMap.putIfAbsent(r.subStrandId, () => []).add(r);
          }
          final dbAssessments = (results[4] as List)
              .map((e) => AssessmentMethod.fromJson(e as Map<String, dynamic>))
              .toList();

          return (
            outcomesBySubStrand: outcomesMap,
            questionsBySubStrand: questionsMap,
            experiencesBySubStrand: experiencesMap,
            resourcesBySubStrand: resourcesMap,
            assessments: dbAssessments.isNotEmpty ? dbAssessments : SeedData.defaultAssessments,
          );
        } catch (e) {
          lastError = e;
          debugPrint('Error bulk-loading content bank from Supabase (attempt ${attempt + 1}): $e');
          if (attempt == 0) {
            await Future.delayed(const Duration(milliseconds: 400));
          }
        }
      }
      throw Exception('Unable to load curriculum content from server. Please check your internet connection and try again. ($lastError)');
    }

    // Offline / Seed Fallback only
    for (final id in uniqueIds) {
      outcomesMap[id] = SeedData.defaultOutcomes.where((o) => o.subStrandId == id).toList();
      questionsMap[id] = SeedData.defaultQuestions.where((q) => q.subStrandId == id).toList();
      experiencesMap[id] = SeedData.defaultExperiences.where((e) => e.subStrandId == id).toList();
      resourcesMap[id] = SeedData.defaultResources.where((r) => r.subStrandId == id).toList();
    }
    return (
      outcomesBySubStrand: outcomesMap,
      questionsBySubStrand: questionsMap,
      experiencesBySubStrand: experiencesMap,
      resourcesBySubStrand: resourcesMap,
      assessments: SeedData.defaultAssessments,
    );
  }

  /// Fetch Content Banks for a given SubStrand
  Future<({
    List<LearningOutcome> outcomes,
    List<KeyInquiryQuestion> questions,
    List<LearningExperience> experiences,
    List<LearningResource> resources,
    List<AssessmentMethod> assessments,
  })> getContentBankForSubStrand({
    required String subStrandId,
    String? referenceBookId,
  }) async {
    if (_supabase.isInitialized && _isUuid(subStrandId)) {
      try {
        final outcomesFuture = _supabase.client
            .from('learning_outcomes')
            .select()
            .eq('sub_strand_id', subStrandId)
            .order('order_index', ascending: true);
        final questionsFuture = _supabase.client
            .from('key_inquiry_questions')
            .select()
            .eq('sub_strand_id', subStrandId)
            .order('order_index', ascending: true);
        final expFuture = _supabase.client
            .from('learning_experiences')
            .select()
            .eq('sub_strand_id', subStrandId)
            .order('order_index', ascending: true);
        final resFuture = _supabase.client
            .from('learning_resources')
            .select()
            .eq('sub_strand_id', subStrandId)
            .order('order_index', ascending: true);
        final asmFuture = _supabase.client
            .from('assessment_methods')
            .select()
            .order('order_index', ascending: true);

        final results = await Future.wait([
          outcomesFuture,
          questionsFuture,
          expFuture,
          resFuture,
          asmFuture,
        ]);

        final dbOutcomes = (results[0] as List)
            .map((e) => LearningOutcome.fromJson(e as Map<String, dynamic>))
            .toList();
        final dbQuestions = (results[1] as List)
            .map((e) => KeyInquiryQuestion.fromJson(e as Map<String, dynamic>))
            .toList();
        final dbExperiences = (results[2] as List)
            .map((e) => LearningExperience.fromJson(e as Map<String, dynamic>))
            .toList();
        final dbResources = (results[3] as List)
            .map((e) => LearningResource.fromJson(e as Map<String, dynamic>))
            .toList();
        final dbAssessments = (results[4] as List)
            .map((e) => AssessmentMethod.fromJson(e as Map<String, dynamic>))
            .toList();

        return (
          outcomes: dbOutcomes,
          questions: dbQuestions,
          experiences: dbExperiences,
          resources: dbResources,
          assessments: dbAssessments.isNotEmpty ? dbAssessments : SeedData.defaultAssessments,
        );
      } catch (e) {
        debugPrint('Error loading sub-strand content bank from Supabase: $e');
        rethrow;
      }
    }

    // Offline / Seed Fallback
    final outcomes = SeedData.defaultOutcomes.where((o) => o.subStrandId == subStrandId).toList();
    final questions = SeedData.defaultQuestions.where((q) => q.subStrandId == subStrandId).toList();
    final experiences = SeedData.defaultExperiences.where((e) => e.subStrandId == subStrandId).toList();
    final resources = SeedData.defaultResources.where((r) => r.subStrandId == subStrandId).toList();
    final assessments = await getAssessmentMethods();

    return (
      outcomes: outcomes,
      questions: questions,
      experiences: experiences,
      resources: resources,
      assessments: assessments,
    );
  }

  /// Fetch Term Templates
  Future<List<TermTemplate>> getTermTemplates() async {
    if (_supabase.isInitialized) {
      try {
        final res = await _supabase.client
            .from('term_templates')
            .select()
            .order('year', ascending: false);
        if (res.isNotEmpty) {
          return (res as List).map((e) => TermTemplate.fromJson(e as Map<String, dynamic>)).toList();
        }
      } catch (e) {
        debugPrint('Error loading term templates: $e');
      }
    }
    return SeedData.defaultTermTemplates;
  }

  /// Fetch App Settings (payments, ads, pricing)
  /// Prioritizes explicit admin local setup over stale cloud reads
  Future<AppSettings> getAppSettings({bool forceCloud = false}) async {
    // 1. In-memory cache hit
    if (!forceCloud && _cachedAppSettings != null) {
      return _cachedAppSettings!;
    }

    final localCached = GuestStorageService.instance.getAppSettings();
    final hasOverride = GuestStorageService.instance.hasLocalAppSettingsOverride();

    // 2. If an admin explicitly configured settings on this device, prioritize local setup
    if (!forceCloud && hasOverride && localCached != null) {
      _cachedAppSettings = localCached;
      return localCached;
    }

    // 3. Query Supabase cloud
    if (_supabase.isInitialized) {
      try {
        final res = await _supabase.client
            .from('app_settings')
            .select()
            .limit(1)
            .maybeSingle();
        if (res != null) {
          final cloudSettings = AppSettings.fromJson(res);
          final localUpdated = GuestStorageService.instance.getAppSettingsUpdatedAt();
          final cloudUpdated = res['updated_at'] != null ? DateTime.tryParse(res['updated_at'].toString()) : null;

          // If local override exists and is newer than cloud updated_at, retain local
          if (hasOverride && localCached != null && localUpdated != null && cloudUpdated != null && localUpdated.isAfter(cloudUpdated)) {
            _cachedAppSettings = localCached;
            return localCached;
          }

          // Otherwise adopt cloud settings
          await GuestStorageService.instance.saveAppSettings(cloudSettings, isLocalAdminOverride: false);
          _cachedAppSettings = cloudSettings;
          return cloudSettings;
        }
      } catch (e) {
        debugPrint('Error loading app settings from Supabase: $e');
      }
    }

    // Fallback to locally cached admin setup
    if (localCached != null) {
      _cachedAppSettings = localCached;
      return localCached;
    }

    _cachedAppSettings = SeedData.defaultAppSettings;
    return SeedData.defaultAppSettings;
  }

  // -------------------------------------------------------------
  // ADMIN CRUD OPERATIONS (Authenticated Supabase / Local Fallback)
  // -------------------------------------------------------------

  /// Create or Update Grade
  Future<bool> saveGrade(Grade grade) async {
    if (_supabase.isInitialized && _supabase.isAuthenticated) {
      try {
        await _supabase.client.from('grades').upsert(grade.toJson());
        return true;
      } catch (e) {
        debugPrint('Error saving grade: $e');
        rethrow;
      }
    }
    return false;
  }

  /// Delete Grade
  Future<bool> deleteGrade(String gradeId) async {
    if (_supabase.isInitialized && _supabase.isAuthenticated) {
      try {
        await _supabase.client.from('grades').delete().eq('id', gradeId);
        return true;
      } catch (e) {
        debugPrint('Error deleting grade: $e');
        rethrow;
      }
    }
    return false;
  }

  /// Create or Update Subject
  Future<bool> saveSubject(Subject subject) async {
    if (_supabase.isInitialized && _supabase.isAuthenticated) {
      try {
        await _supabase.client.from('subjects').upsert(subject.toJson());
        return true;
      } catch (e) {
        debugPrint('Error saving subject: $e');
        rethrow;
      }
    }
    return false;
  }

  /// Delete Subject
  Future<bool> deleteSubject(String subjectId) async {
    if (_supabase.isInitialized && _supabase.isAuthenticated) {
      try {
        await _supabase.client.from('subjects').delete().eq('id', subjectId);
        return true;
      } catch (e) {
        debugPrint('Error deleting subject: $e');
        rethrow;
      }
    }
    return false;
  }

  /// Create or Update Strand
  Future<bool> saveStrand(Strand strand) async {
    if (_supabase.isInitialized && _supabase.isAuthenticated) {
      try {
        await _supabase.client.from('strands').upsert(strand.toJson());
        return true;
      } catch (e) {
        debugPrint('Error saving strand: $e');
        rethrow;
      }
    }
    return false;
  }

  /// Delete Strand
  Future<bool> deleteStrand(String strandId) async {
    if (_supabase.isInitialized && _supabase.isAuthenticated) {
      try {
        await _supabase.client.from('strands').delete().eq('id', strandId);
        return true;
      } catch (e) {
        debugPrint('Error deleting strand: $e');
        rethrow;
      }
    }
    return false;
  }

  /// Create or Update SubStrand
  Future<bool> saveSubStrand(SubStrand subStrand) async {
    if (_supabase.isInitialized && _supabase.isAuthenticated) {
      try {
        await _supabase.client.from('sub_strands').upsert(subStrand.toJson());
        return true;
      } catch (e) {
        debugPrint('Error saving sub_strand: $e');
        rethrow;
      }
    }
    return false;
  }

  /// Delete SubStrand
  Future<bool> deleteSubStrand(String subStrandId) async {
    if (_supabase.isInitialized && _supabase.isAuthenticated) {
      try {
        await _supabase.client.from('sub_strands').delete().eq('id', subStrandId);
        return true;
      } catch (e) {
        debugPrint('Error deleting sub_strand: $e');
        rethrow;
      }
    }
    return false;
  }

  /// Save App Settings (locally and sync to Supabase cloud if permitted)
  Future<bool> saveAppSettings(AppSettings settings) async {
    // 1. Immediately cache in memory and local storage as authoritative admin configuration
    _cachedAppSettings = settings;
    await GuestStorageService.instance.saveAppSettings(settings, isLocalAdminOverride: true);

    // 2. Persist to Supabase if available
    if (_supabase.isInitialized) {
      if (!_supabase.isAuthenticated) {
        debugPrint('Admin is not signed in online. App settings updated in local storage only.');
        return true;
      }

      try {
        final payload = settings.toJson();
        payload.remove('currency');
        payload['updated_at'] = DateTime.now().toUtc().toIso8601String();

        final existing = await _supabase.client.from('app_settings').select().limit(1).maybeSingle();
        if (existing != null) {
          // Keep only columns that genuinely exist in Supabase schema
          final validColumns = (existing as Map<String, dynamic>).keys.toSet();
          payload.removeWhere((key, _) => !validColumns.contains(key));

          final id = existing['id'];
          if (id != null) {
            payload.remove('id');
            await _supabase.client.from('app_settings').update(payload).eq('id', id);
          } else {
            await _supabase.client.from('app_settings').update(payload);
          }
        } else {
          if (settings.id != null) {
            payload['id'] = settings.id;
          }
          await _supabase.client.from('app_settings').insert(payload);
        }
        return true;
      } catch (e) {
        debugPrint('Note: Supabase cloud app_settings sync skipped ($e). Local admin settings remain active.');
        return true;
      }
    }
    return true;
  }
}
