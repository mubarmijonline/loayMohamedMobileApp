import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/design/layout.dart';
import '../../../core/design/surfaces.dart';
import '../../../core/design/tokens.dart';
import '../../../core/error/failures.dart';
import '../../../core/l10n/language.dart';
import 'models.dart';
import 'repository.dart';
import 'samples.dart';
import 'widgets.dart';
import '../../../core/design/brand_loader.dart';

/// The reason sent to the website, and its words in English and Arabic.
const _reasons = [
  ('illness', 'Illness', 'مرض'),
  ('family', 'Family matter', 'ظرف عائلي'),
  ('travel', 'Travel', 'سفر'),
  ('school', 'School event', 'نشاط في المدرسة'),
  ('other', 'Other', 'سبب تاني'),
];

String _reasonLabel(BuildContext context, String reason) {
  for (final (v, en, ar) in _reasons) {
    if (v == reason) return context.tr(en, ar);
  }
  return reason;
}

(String, Tone) _status(BuildContext context, String s) {
  final t = context.tokens;
  return switch (s) {
    'present' => (context.tr('Present', 'حاضر'), t.success),
    'late' => (context.tr('Late', 'متأخر'), t.warning),
    'excused' => (context.tr('Excused', 'بعذر'), t.info),
    _ => (context.tr('Absent', 'غايب'), t.danger),
  };
}

/// Attendance, as the website's: the rate and counts, the absences the
/// parent reported (and what the team decided), extra online sessions week
/// by week, and every session.
class ParentAttendanceScreen extends ConsumerWidget {
  const ParentAttendanceScreen({super.key, required this.child, this.course});
  final ParentChild child;
  final String? course;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = (child.id, course);
    final data = ref.watch(parentAttendanceProvider(view));
    final absences = ref.watch(parentAbsencesProvider(child.id)).valueOrNull;
    return ParentPage(
      onRefresh: () async {
        ref
          ..invalidate(parentAttendanceProvider(view))
          ..invalidate(parentAbsencesProvider(child.id));
      },
      children: [
        BrandHero(
          title: context.tr('Attendance', 'الحضور'),
          subtitle: child.name,
          portrait: false,
        ),
        AsyncSection<Attendance>(
          sample: ParentSamples.attendance,
          value: data,
          onRetry: () => ref.invalidate(parentAttendanceProvider(view)),
          builder: (a) => _Body(
            child: child,
            course: course,
            attendance: a,
            absences: absences,
          ),
        ),
      ],
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({
    required this.child,
    required this.course,
    required this.attendance,
    required this.absences,
  });
  final ParentChild child;
  final String? course;
  final Attendance attendance;
  final Absences? absences;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final a = attendance;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResponsiveGrid(
          phone: 1,
          tablet: 2,
          children: [
            Glass(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MutedText(context.tr('Attendance rate', 'نسبة الحضور')),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: a.rate == null ? '-' : fmtNum(a.rate!),
                          style: text.displaySmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (a.rate != null)
                          TextSpan(
                            text: '%',
                            style: text.titleMedium
                                ?.copyWith(color: t.textSecondary),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final s in const [
                        'present',
                        'late',
                        'absent',
                        'excused',
                      ])
                        ToneChip(
                          label: '${_status(context, s).$1} '
                              '${a.counts[s] ?? 0}',
                          tone: _status(context, s).$2,
                          outlined: false,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            SectionCard(
              title: context.tr(
                'Absences you reported',
                'الغياب اللي حضرتك بلغت عنه',
              ),
              trailing: absences == null || absences!.classes.isEmpty
                  ? null
                  : FilledButton.icon(
                      onPressed: () => _report(context, ref),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(context.tr('Report', 'إبلاغ')),
                    ),
              child: absences == null || absences!.requests.isEmpty
                  ? MutedText(
                      context.tr('Nothing here yet.', 'لسه مفيش حاجة هنا.'),
                    )
                  : Column(
                      children: [
                        for (final r in absences!.requests)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        r.dates
                                            .map(_niceDate)
                                            .join(context.tr(', ', '، ')),
                                        style: text.titleSmall,
                                      ),
                                      MutedText(
                                        [
                                          r.className,
                                          _reasonLabel(context, r.reason),
                                        ]
                                            .where((s) => s.isNotEmpty)
                                            .join(' · '),
                                      ),
                                      if (r.status == 'declined' &&
                                          r.declineReason.isNotEmpty)
                                        MutedText(
                                          r.declineReason,
                                          maxLines: 3,
                                          color: t.danger.fg,
                                        ),
                                    ],
                                  ),
                                ),
                                ToneChip(
                                  label: switch (r.status) {
                                    'approved' =>
                                      context.tr('Approved', 'اتقبل'),
                                    'declined' =>
                                      context.tr('Declined', 'اترفض'),
                                    _ => context.tr('Waiting', 'مستني الرد'),
                                  },
                                  tone: switch (r.status) {
                                    'approved' => t.success,
                                    'declined' => t.danger,
                                    _ => t.neutral,
                                  },
                                  outlined: false,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
        if (a.online.isNotEmpty) ...[
          const SizedBox(height: 16),
          SectionCard(
            title: context.tr('Extra online sessions', 'حصص أونلاين إضافية'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MutedText(
                  context.tr(
                    'Optional sessions open to everyone. Missing one is not an '
                        'absence.',
                    'حصص اختيارية مفتوحة للكل، ولو فاتت حصة منهم مش بتتحسب '
                        'غياب.',
                  ),
                  maxLines: 3,
                ),
                const SizedBox(height: 8),
                for (final w in a.online)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            w.weekStart == null
                                ? w.label
                                : context.tr(
                                    'Week of ${parentDate(w.weekStart)}',
                                    'أسبوع ${parentDate(w.weekStart)}',
                                  ),
                            style: text.titleSmall,
                          ),
                        ),
                        ToneChip(
                          label: context.tr(
                            '${w.attended} of ${w.perWeek}',
                            '${w.attended} من ${w.perWeek}',
                          ),
                          tone: w.attended >= w.perWeek ? t.success : t.neutral,
                          outlined: false,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        SectionCard(
          title: context.tr('Sessions', 'الحصص'),
          child: a.sessions.isEmpty
              ? MutedText(
                  context.tr(
                    'No sessions recorded yet.',
                    'لسه مفيش حصص متسجلة.',
                  ),
                )
              : ResponsiveGrid(
                  phone: 1,
                  tablet: 2,
                  gap: 4,
                  children: [
                    for (final s in a.sessions) _SessionRow(session: s),
                  ],
                ),
        ),
      ],
    );
  }

  Future<void> _report(BuildContext context, WidgetRef ref) async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: _ReportSheet(
          child: child,
          absences: absences!,
          course: course,
        ),
      ),
    );
    if (sent == true && context.mounted) {
      ref
        ..invalidate(parentAbsencesProvider(child.id))
        ..invalidate(parentAttendanceProvider((child.id, course)));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Sent. The team will look at it and reply here.',
              'اتبعت. الفريق هيراجعه ويرد على حضرتك هنا.',
            ),
          ),
        ),
      );
    }
  }
}

String _niceDate(String ymd) {
  final d = DateTime.tryParse(ymd);
  return d == null ? ymd : DateFormat('EEE d MMM').format(d);
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({required this.session});
  final AttendanceSession session;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final (label, tone) = _status(context, session.status);
    final d = session.date?.toLocal();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 50,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: t.border),
              color: t.surface,
            ),
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  color: t.primary,
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  alignment: Alignment.center,
                  // Arabic has no short month names, so a long one shrinks
                  // to fit rather than wrapping.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      d == null ? '' : DateFormat('MMM').format(d),
                      maxLines: 1,
                      style: text.labelSmall?.copyWith(
                        color: t.onPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    d == null ? '-' : '${d.day}',
                    style:
                        text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.title.isEmpty ? session.className : session.title,
                  style: text.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                MutedText(
                  [session.className, parentDate(session.date, withDay: true)]
                      .where((s) => s.isNotEmpty)
                      .join(' · '),
                ),
              ],
            ),
          ),
          ToneChip(label: label, tone: tone, outlined: false),
        ],
      ),
    );
  }
}

/// Report an absence: the class, up to seven dates in the window the
/// website allows, a reason, a note and an optional photo.
class _ReportSheet extends ConsumerStatefulWidget {
  const _ReportSheet({
    required this.child,
    required this.absences,
    required this.course,
  });
  final ParentChild child;
  final Absences absences;
  final String? course;

  @override
  ConsumerState<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<_ReportSheet> {
  late String _class = widget.absences.classes
      .firstWhere(
        (c) => c.$1 == widget.course,
        orElse: () => widget.absences.classes.first,
      )
      .$1;
  late final List<DateTime> _dates = [_firstDate()];
  String _reason = 'illness';
  final _note = TextEditingController();
  File? _photo;
  String? _error;
  bool _busy = false;

  DateTime _firstDate() {
    final today = DateUtils.dateOnly(DateTime.now());
    final min = DateUtils.dateOnly(widget.absences.minDate);
    return today.isBefore(min) ? min : today;
  }

  DateTime get _last =>
      widget.absences.maxDate ?? DateTime.now().add(const Duration(days: 365));

  Future<void> _pick(int i) async {
    final d = await showDatePicker(
      context: context,
      initialDate: _dates[i],
      firstDate: DateUtils.dateOnly(widget.absences.minDate),
      lastDate: _last,
    );
    if (d != null) setState(() => _dates[i] = d);
  }

  Future<void> _choosePhoto() async {
    final r = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'heic', 'pdf'],
    );
    final path = r?.files.single.path;
    if (path != null) setState(() => _photo = File(path));
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(parentPortalProvider).reportAbsence(
            widget.child.id,
            classId: _class,
            dates: [
              for (final d in _dates) DateFormat('yyyy-MM-dd').format(d),
            ],
            reason: _reason,
            note: _note.text.trim(),
            photo: _photo,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (e) {
      if (!mounted) return;
      setState(
        () => _error = e is AppFailure
            ? context.trMessage(e.message)
            : context.tr(
                'This could not be sent. Try again.',
                'حصلت مشكلة ومتبعتش. حاول تاني.',
              ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.tr('Report an absence', 'إبلاغ عن غياب'),
              style: text.titleLarge,
            ),
            const SizedBox(height: 16),
            if (widget.absences.classes.length > 1) ...[
              DropdownButtonFormField<String>(
                initialValue: _class,
                decoration: InputDecoration(
                  labelText: context.tr('Class', 'الكورس'),
                ),
                items: [
                  for (final (id, name) in widget.absences.classes)
                    DropdownMenuItem(value: id, child: Text(name)),
                ],
                onChanged: (v) => setState(() => _class = v ?? _class),
              ),
              const SizedBox(height: 14),
            ],
            MutedText(context.tr('Date or dates', 'أيام الغياب')),
            const SizedBox(height: 6),
            for (final (i, d) in _dates.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pick(i),
                        icon: const Icon(Icons.event_outlined),
                        label: Text(DateFormat('EEE d MMM y').format(d)),
                      ),
                    ),
                    if (_dates.length > 1)
                      IconButton(
                        tooltip: context.tr('Remove this date', 'شيل اليوم ده'),
                        onPressed: () => setState(() => _dates.removeAt(i)),
                        icon: const Icon(Icons.close_rounded),
                      ),
                  ],
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: MutedText(
                    context.tr(
                      'Any coming date, or up to 7 days back.',
                      'أي يوم جاي، أو لحد 7 أيام فاتوا.',
                    ),
                    maxLines: 2,
                  ),
                ),
                if (_dates.length < 7)
                  TextButton.icon(
                    onPressed: () => setState(() => _dates.add(_firstDate())),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(context.tr('Add another date', 'ضيف يوم تاني')),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _reason,
              decoration: InputDecoration(
                labelText: context.tr('Reason', 'السبب'),
              ),
              items: [
                for (final (v, en, ar) in _reasons)
                  DropdownMenuItem(value: v, child: Text(context.tr(en, ar))),
              ],
              onChanged: (v) => setState(() => _reason = v ?? _reason),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _note,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: context.tr('Note (optional)', 'ملاحظة (اختياري)'),
              ),
            ),
            MutedText(
              context.tr(
                "Photo, e.g. a doctor's note (optional)",
                'صورة، زي تقرير الدكتور (اختياري)',
              ),
            ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: _choosePhoto,
              icon: const Icon(Icons.attach_file_rounded),
              label: Text(
                _photo == null
                    ? context.tr('Choose photo', 'اختار صورة')
                    : _photo!.uri.pathSegments.last,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: text.bodyMedium?.copyWith(color: t.danger.fg),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _busy || _class.isEmpty ? null : _send,
              child: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: BrandLoader(),
                    )
                  : Text(context.tr('Send', 'إرسال')),
            ),
          ],
        ),
      ),
    );
  }
}
