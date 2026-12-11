import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/app_back_button.dart';
import '../../core/design/brand_loader.dart';
import '../../core/design/layout.dart';
import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../../core/env/app_env.dart';
import '../../core/error/error_mapper.dart';
import '../../core/error/failures.dart';
import '../../core/providers.dart';
import '../providers.dart';

/// What joining with a class registration link did.
class JoinResult {
  const JoinResult({
    required this.already,
    required this.classId,
    required this.className,
  });

  /// True when the student was in the class before.
  final bool already;
  final String classId;
  final String className;
}

/// `POST /api/v1/student/join/<token>`: joins the class of a registration
/// link (the website's /r/<token>), as opening it on the website does.
Future<JoinResult> joinWithLink(Dio dio, String token) async {
  final Response<dynamic> res;
  try {
    res = await dio.post<dynamic>(
      '${AppEnv.I.apiV1Prefix}/student/join/${Uri.encodeComponent(token)}',
    );
  } on DioException catch (e) {
    throw ErrorMapper.fromDio(e);
  }
  final body = res.data;
  final data = body is Map && body['data'] is Map
      ? Map<String, dynamic>.from(body['data'] as Map)
      : null;
  if (data == null) {
    throw const ServerFailure('The class could not be joined. Try again.');
  }
  return JoinResult(
    already: data['result'] == 'already',
    classId: (data['class_id'] ?? '').toString(),
    className: (data['class_name'] ?? 'your class').toString(),
  );
}

/// A class registration link opened in the app: joins at once, then says so
/// and offers the course.
class JoinClassScreen extends ConsumerStatefulWidget {
  const JoinClassScreen({super.key, required this.token});

  final String token;

  @override
  ConsumerState<JoinClassScreen> createState() => _JoinClassScreenState();
}

class _JoinClassScreenState extends ConsumerState<JoinClassScreen> {
  JoinResult? _result;
  String? _error;

  @override
  void initState() {
    super.initState();
    _join();
  }

  Future<void> _join() async {
    setState(() => _error = null);
    try {
      final result =
          await joinWithLink(ref.read(apiClientProvider).dio, widget.token);
      if (!mounted) return;
      // The new course shows on Home and Courses straight away.
      ref
        ..invalidate(subjectsProvider)
        ..invalidate(enrolledSubjectsProvider)
        ..invalidate(studentClassesProvider)
        ..invalidate(dashboardProvider);
      setState(() => _result = result);
    } on AppFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final result = _result;
    final error = _error;

    final Widget body;
    if (error != null) {
      body = Column(
        children: [
          ToneIcon(icon: Icons.link_off_rounded, tone: t.danger, size: 64),
          const SizedBox(height: 16),
          Text(
            "Couldn't join the class",
            style: text.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          MutedText(error, maxLines: 4),
          const SizedBox(height: 20),
          OutlinedButton(onPressed: _join, child: const Text('Try again')),
        ],
      );
    } else if (result == null) {
      body = Column(
        children: [
          const BrandLoader(size: 64),
          const SizedBox(height: 16),
          Text('Joining your class', style: text.titleMedium),
        ],
      );
    } else {
      body = Column(
        children: [
          ToneIcon(
            icon: Icons.how_to_reg_rounded,
            tone: t.success,
            size: 64,
          ),
          const SizedBox(height: 16),
          Text(
            result.already ? "You're already in" : "You're in",
            style: text.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            result.className,
            style: text.titleMedium?.copyWith(color: t.primary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: result.classId.isEmpty
                  ? null
                  : () => Navigator.of(context)
                      .pushReplacementNamed('/subjects/${result.classId}'),
              child: const Text('Open the course'),
            ),
          ),
        ],
      );
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        leading: const AppBackButton(onDark: false),
        leadingWidth: 64,
      ),
      body: PageScroll(
        children: [
          const SizedBox(height: 48),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Glass(child: body),
            ),
          ),
        ],
      ),
    );
  }
}
