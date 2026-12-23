import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:karmaa_client/approvals_repository.dart';
import 'package:karmaa_client/approvals_screen.dart';

void main() {
  testWidgets('separates pending approvals from history', (tester) async {
    final repository = _FakeApprovalsRepository(
      approvals: [
        _approval(id: 'pending', title: 'Review design'),
        _approval(id: 'history', title: 'Old deliverable', status: 'approved'),
      ],
    );

    await tester.pumpWidget(_app(repository, const ApprovalsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Review design'), findsOneWidget);
    expect(find.text('Old deliverable'), findsNothing);
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();

    expect(find.text('Old deliverable'), findsOneWidget);
    expect(find.text('Review design'), findsNothing);
  });

  testWidgets('approval list shows an error and retries', (tester) async {
    final repository = _FakeApprovalsRepository()..failFetchCount = 1;

    await tester.pumpWidget(_app(repository, const ApprovalsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Approvals load nahi ho sakin'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Abhi koi pending approval nahi'), findsOneWidget);
    expect(repository.fetchCount, 2);
  });

  testWidgets('requires a change comment and sends new comments', (
    tester,
  ) async {
    final repository = _FakeApprovalsRepository(
      approval: _approval(id: 'approval-1', title: 'Review design'),
    );
    final router = _detailRouter();

    await tester.pumpWidget(_app(repository, _RouterHost(router: router)));
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Changes chahiye'));
    await tester.pump();
    expect(find.text('Changes ke liye comment zaruri hai.'), findsOneWidget);
    expect(repository.lastDecision, isNull);

    await tester.enterText(find.byType(TextField), 'Please adjust the logo');
    await tester.tap(find.text('Comment bhejein'));
    await tester.pumpAndSettle();

    expect(repository.lastComment, 'Please adjust the logo');
    expect(find.text('Please adjust the logo'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    router.dispose();
  });

  testWidgets('approval requires confirmation and sends the allowed decision', (
    tester,
  ) async {
    final repository = _FakeApprovalsRepository(
      approval: _approval(id: 'approval-1', title: 'Review design'),
    );
    final router = _detailRouter();

    await tester.pumpWidget(_app(repository, _RouterHost(router: router)));
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(find.text('Approval confirm karein'), findsOneWidget);
    expect(repository.lastDecision, isNull);

    await tester.tap(find.text('Approve').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(repository.lastDecision, 'approved');
    expect(repository.lastDecisionComment, isNull);
    expect(find.text('Home'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    router.dispose();
  });

  testWidgets('changes request sends the required decision and comment', (
    tester,
  ) async {
    final repository = _FakeApprovalsRepository(
      approval: _approval(id: 'approval-1', title: 'Review design'),
    );
    final router = _detailRouter();

    await tester.pumpWidget(_app(repository, _RouterHost(router: router)));
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Please revise this');
    await tester.tap(find.text('Changes chahiye'));
    await tester.pumpAndSettle();

    expect(repository.lastDecision, 'changes_requested');
    expect(repository.lastDecisionComment, 'Please revise this');
    expect(find.text('Home'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    router.dispose();
  });

  testWidgets('shows an explicit message when an approval update fails', (
    tester,
  ) async {
    final repository = _FakeApprovalsRepository(
      approval: _approval(id: 'approval-1', title: 'Review design'),
    )..failDecision = true;
    final router = _detailRouter();

    await tester.pumpWidget(_app(repository, _RouterHost(router: router)));
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Please revise this');
    await tester.tap(find.text('Changes chahiye'));
    await tester.pumpAndSettle();

    expect(
      find.text('Approval update nahi ho saka. Dobara koshish karein.'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Changes chahiye'),
          )
          .onPressed,
      isNotNull,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    router.dispose();
  });
}

ClientApproval _approval({
  String? id,
  String? title,
  String? status = 'pending',
}) {
  return ClientApproval(
    id: id,
    businessId: 'business-1',
    serviceId: 'service-1',
    taskId: 'task-1',
    title: title,
    description: 'Approval details',
    status: status,
    clientComment: null,
    decidedAt: null,
    createdAt: DateTime(2026, 12, 1),
    updatedAt: null,
  );
}

Widget _app(ApprovalsRepository repository, Widget child) {
  return ProviderScope(
    overrides: [approvalsRepositoryProvider.overrideWithValue(repository)],
    child: MaterialApp(home: child),
  );
}

GoRouter _detailRouter() {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Scaffold(
          body: TextButton(
            onPressed: () => context.push('/approvals/approval-1'),
            child: const Text('Home'),
          ),
        ),
      ),
      GoRoute(
        path: '/approvals/:approvalId',
        builder: (context, state) => ApprovalDetailScreen(
          approvalId: state.pathParameters['approvalId']!,
        ),
      ),
    ],
  );
}

class _RouterHost extends StatelessWidget {
  const _RouterHost({required this.router});

  final GoRouter router;

  @override
  Widget build(BuildContext context) =>
      MaterialApp.router(routerConfig: router);
}

class _FakeApprovalsRepository implements ApprovalsRepository {
  _FakeApprovalsRepository({this.approvals = const [], this.approval});

  final List<ClientApproval> approvals;
  final ClientApproval? approval;
  final List<ClientComment> comments = [];
  int failFetchCount = 0;
  int fetchCount = 0;
  bool failDecision = false;
  String? lastDecision;
  String? lastDecisionComment;
  String? lastComment;

  @override
  Future<void> addComment({
    required ClientApproval approval,
    required String body,
  }) async {
    lastComment = body;
    comments.add(
      ClientComment(
        id: 'comment-${comments.length}',
        businessId: approval.businessId,
        serviceId: approval.serviceId,
        taskId: approval.taskId,
        approvalId: approval.id,
        authorType: 'client',
        authorId: 'client-1',
        body: body,
        createdAt: DateTime(2026, 12, 2),
      ),
    );
  }

  @override
  Future<List<ClientApproval>> fetchApprovals() async {
    fetchCount++;
    if (fetchCount <= failFetchCount) throw Exception('request failed');
    return approvals;
  }

  @override
  Future<ClientApproval?> fetchApproval(String id) async => approval;

  @override
  Future<List<ClientComment>> fetchComments(String approvalId) async =>
      comments;

  @override
  Future<void> decideApproval({
    required String approvalId,
    required String decision,
    required String? comment,
  }) async {
    lastDecision = decision;
    lastDecisionComment = comment;
    if (failDecision) throw Exception('request failed');
  }
}
