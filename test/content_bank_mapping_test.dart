import 'package:flutter_test/flutter_test.dart';
import 'package:cbc_schemes_mobile/models/content_bank.dart';

void main() {
  group('Content Bank Deserialization', () {
    test('LearningOutcome parses Supabase json with text column', () {
      final json = {
        'id': '5d1e3cde-d25d-4602-a4b1-96f32e4901ce',
        'sub_strand_id': 'cc6f9901-1dbf-4570-8ca5-b3aa97bbe366',
        'reference_book_id': null,
        'text': 'Demonstrate God’s love as the Sole Creator in his/her life to promote personal relationship with Him.',
        'order_index': 0,
      };

      final outcome = LearningOutcome.fromJson(json);
      expect(outcome.id, '5d1e3cde-d25d-4602-a4b1-96f32e4901ce');
      expect(outcome.subStrandId, 'cc6f9901-1dbf-4570-8ca5-b3aa97bbe366');
      expect(outcome.content, contains('Demonstrate God’s love'));
    });

    test('KeyInquiryQuestion parses Supabase json with text column', () {
      final json = {
        'id': 'b73a9a32-b357-49d7-a5ab-cf423495ab7c',
        'sub_strand_id': 'cc6f9901-1dbf-4570-8ca5-b3aa97bbe366',
        'reference_book_id': null,
        'text': 'Who is God?',
        'order_index': 0,
      };

      final question = KeyInquiryQuestion.fromJson(json);
      expect(question.question, 'Who is God?');
    });

    test('LearningExperience parses Supabase json with text column', () {
      final json = {
        'id': '637a2527-1afb-47f3-865b-42195623c48a',
        'sub_strand_id': 'cc6f9901-1dbf-4570-8ca5-b3aa97bbe366',
        'reference_book_id': null,
        'text': 'Learners are guided to interact with a variety of relevant learning resources.',
        'order_index': 0,
      };

      final exp = LearningExperience.fromJson(json);
      expect(exp.description, contains('Learners are guided to interact'));
    });

    test('AssessmentMethod parses Supabase json with text column', () {
      final json = {
        'id': 'a7ba1629-be38-47ce-b91a-64bb12aadc6e',
        'text': 'Observation',
        'is_global': true,
        'order_index': 1,
      };

      final asm = AssessmentMethod.fromJson(json);
      expect(asm.name, 'Observation');
    });

    test('Backwards compatible with legacy content field', () {
      final outcome = LearningOutcome.fromJson({
        'id': 'legacy-1',
        'sub_strand_id': 'sub-1',
        'content': 'Legacy outcome text',
      });
      expect(outcome.content, 'Legacy outcome text');
    });
  });
}
