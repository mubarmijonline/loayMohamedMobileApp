import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loay_mohamed_elearning/features/parent/student_detail/models/quiz.dart';
import 'package:loay_mohamed_elearning/features/parent/student_detail/widgets/quiz_card.dart';

void main() {
  Future<void> pump(WidgetTester tester, Quiz quiz) => tester.pumpWidget(
        MaterialApp(home: Scaffold(body: QuizCard(item: quiz))),
      );

  Quiz quiz({required String status, DateTime? due, int? grade}) => Quiz(
        id: 'q1',
        title: 'Quiz — algebra check',
        subject: 'App Review — Sample Class',
        status: status,
        dueDate: due,
        grade: grade,
        maxGrade: grade == null ? null : 20,
      );

  testWidgets('a late quiz reads Overdue, not Upcoming', (tester) async {
    // Parent portal, 31 October 2026: the server said `late` for a quiz
    // dated 27 September, and the card said "Upcoming".
    await pump(tester, quiz(status: 'late', due: DateTime(2026, 9, 27)));
    expect(find.text('Overdue'), findsOneWidget);
    expect(find.text('Upcoming'), findsNothing);
  });

  testWidgets('an unmarked quiz past its date reads Overdue', (tester) async {
    final past = DateTime.now().subtract(const Duration(days: 2));
    await pump(tester, quiz(status: 'pending', due: past));
    expect(find.text('Overdue'), findsOneWidget);
  });

  testWidgets('a future quiz still reads Upcoming', (tester) async {
    final future = DateTime.now().add(const Duration(days: 5));
    await pump(tester, quiz(status: 'pending', due: future));
    expect(find.text('Upcoming'), findsOneWidget);
  });

  testWidgets('a marked quiz shows its score', (tester) async {
    await pump(tester, quiz(status: 'graded', grade: 17));
    expect(find.text('17 / 20'), findsOneWidget);
  });
}
