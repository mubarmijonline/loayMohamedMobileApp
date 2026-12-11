import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/design/app_back_button.dart';
import '../../core/design/layout.dart';
import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../../core/error/failures.dart';
import 'checkin.dart';
import '../../core/design/brand_loader.dart';

/// The page a scanned attendance code opens, as the website's `/attend`.
///
/// One job: say what happened. With a [token] (the QR's link) it checks in
/// on opening and shows the result: present, late, or a refusal that says
/// what to do. Without one it asks for the six-character code shown under
/// the QR, for a lesson named by [sessionId] when the Check in button sent
/// the student here.
class AttendScreen extends ConsumerStatefulWidget {
  const AttendScreen({super.key, this.token, this.sessionId});

  final String? token;
  final String? sessionId;

  @override
  ConsumerState<AttendScreen> createState() => _AttendScreenState();
}

class _AttendScreenState extends ConsumerState<AttendScreen> {
  final _code = TextEditingController();
  CheckinResult? _result;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final token = widget.token;
    if (token != null && token.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _checkIn(
          () => ref.read(checkinRepositoryProvider).withToken(token),
        ),
      );
    }
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _checkIn(Future<CheckinResult> Function() call) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await call();
      if (!mounted) return;
      setState(() => _result = r);
      ref.invalidate(openCheckinsProvider);
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = e is AppFailure ? e.message : 'Could not check in.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _done() {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
    } else {
      nav.pushReplacementNamed('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasToken = (widget.token ?? '').isNotEmpty;
    final result = _result;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        leading: const AppBackButton(onDark: false),
        leadingWidth: 64,
      ),
      body: PageScroll(
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: result != null
                  ? _ResultCard(result: result, onDone: _done)
                  : _Entry(
                      hasToken: hasToken,
                      busy: _busy,
                      error: _error,
                      sessionId: widget.sessionId,
                      controller: _code,
                      onSubmit: () => _checkIn(
                        () => ref
                            .read(checkinRepositoryProvider)
                            .withCode(_code.text),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Entry extends ConsumerWidget {
  const _Entry({
    required this.hasToken,
    required this.busy,
    required this.error,
    required this.sessionId,
    required this.controller,
    required this.onSubmit,
  });

  final bool hasToken;
  final bool busy;
  final String? error;
  final String? sessionId;
  final TextEditingController controller;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    // Which lesson the code is for: the one the button named, or the only
    // one taking attendance.
    final open = ref.watch(openCheckinsProvider).valueOrNull ?? const [];
    OpenCheckin? lesson;
    for (final r in open) {
      if (r.sessionId == sessionId) lesson = r;
    }
    if (lesson == null && open.length == 1) lesson = open.first;
    final askCode = !hasToken || error != null;
    final heading = hasToken
        ? (busy && error == null ? 'Checking you in…' : 'Attendance')
        : 'Enter the code on screen';

    return Glass(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
      child: Column(
        children: [
          Icon(Icons.qr_code_scanner_rounded, size: 56, color: t.primary),
          const SizedBox(height: 12),
          Text(heading, style: text.headlineSmall, textAlign: TextAlign.center),
          if (hasToken && busy && error == null) ...[
            const SizedBox(height: 20),
            const BrandLoader(),
          ],
          if (error != null) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: t.danger.bg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.danger.line),
              ),
              child: Text(
                error!,
                style: text.bodyMedium?.copyWith(color: t.danger.fg),
              ),
            ),
          ],
          if (askCode) ...[
            if (lesson != null) ...[
              const SizedBox(height: 16),
              Text(
                [
                  lesson.title,
                  if (lesson.className.isNotEmpty) lesson.className,
                ].join(' · '),
                textAlign: TextAlign.center,
                style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: 260,
              child: FilledButton.icon(
                key: const Key('attend-scan'),
                onPressed: busy
                    ? null
                    : () => Navigator.of(context).pushReplacementNamed('/scan'),
                icon: const Icon(Icons.qr_code_scanner_rounded),
                label: const Text('Scan the QR code'),
              ),
            ),
            const SizedBox(height: 16),
            const MutedText(
              "Or type the six-character code under the QR on your teacher's "
              'screen.',
              maxLines: 3,
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: 260,
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, _) => Column(
                  children: [
                    TextField(
                      key: const Key('attend-code'),
                      controller: controller,
                      autofocus: !hasToken,
                      textAlign: TextAlign.center,
                      textCapitalization: TextCapitalization.characters,
                      autocorrect: false,
                      enableSuggestions: false,
                      maxLength: 6,
                      inputFormatters: [_CodeFormatter()],
                      onSubmitted: (_) {
                        if (value.text.length == 6 && !busy) onSubmit();
                      },
                      style: text.headlineMedium?.copyWith(
                        letterSpacing: 8,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      decoration: const InputDecoration(
                        hintText: 'ABC123',
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed:
                            busy || value.text.length != 6 ? null : onSubmit,
                        child: busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: BrandLoader(),
                              )
                            : const Text('Check in'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CodeFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final kept = normaliseCheckinCode(newValue.text);
    return TextEditingValue(
      text: kept,
      selection: TextSelection.collapsed(offset: kept.length),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result, required this.onDone});
  final CheckinResult result;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final tone = result.isLate ? t.warning : t.success;
    final at = result.checkedInAt?.toLocal();
    final line = [
      result.sessionTitle,
      if (result.className.isNotEmpty) result.className,
      if (at != null) DateFormat.jm().format(at),
    ].join(' · ');
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: t.heroGradient),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
          child: Column(
            children: [
              Container(
                width: 84,
                height: 84,
                decoration:
                    BoxDecoration(color: tone.bg, shape: BoxShape.circle),
                child: Icon(
                  result.isLate
                      ? Icons.schedule_rounded
                      : Icons.check_circle_rounded,
                  size: 48,
                  color: tone.fg,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                result.already ? 'Already recorded' : 'Recorded',
                style: text.labelMedium?.copyWith(
                  color: t.onHeroMuted,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                "You're marked ${result.isLate ? 'late' : 'present'}",
                textAlign: TextAlign.center,
                style: text.headlineMedium?.copyWith(
                  color: t.onHero,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                line,
                textAlign: TextAlign.center,
                style: text.bodyLarge?.copyWith(color: t.onHeroMuted),
              ),
              if (result.isLate) ...[
                const SizedBox(height: 8),
                Text(
                  'Check-in opened a while before you scanned. If that is '
                  'wrong, tell your teacher.',
                  textAlign: TextAlign.center,
                  style: text.bodyMedium?.copyWith(color: t.onHeroMuted),
                ),
              ],
              const SizedBox(height: 20),
              OutlinedButton(
                onPressed: onDone,
                style: OutlinedButton.styleFrom(
                  foregroundColor: t.onHero,
                  side: BorderSide(color: t.onHeroLine),
                  shape: const StadiumBorder(),
                  minimumSize: const Size(140, 46),
                ),
                child: const Text('Done'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
