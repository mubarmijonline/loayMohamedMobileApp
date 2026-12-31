/// The website's parent portal data, as `/api/parent/...` sends it
/// (reached through the app's `/api/v1/web/` bridge). Shapes follow
/// `loay_mohamed/frontend/parent-portal/src/api.ts`; field names are the
/// server's.
library;

String _s(Object? v) => v == null ? '' : v.toString();
String? _sn(Object? v) {
  final s = v?.toString();
  return (s == null || s.isEmpty) ? null : s;
}

num? _n(Object? v) => v is num ? v : (v is String ? num.tryParse(v) : null);
int _i(Object? v) => _n(v)?.round() ?? 0;
DateTime? _d(Object? v) {
  final s = _sn(v);
  return s == null ? null : DateTime.tryParse(s);
}

List<Map<String, dynamic>> _maps(Object? v) => v is List
    ? [
        for (final e in v)
          if (e is Map) Map<String, dynamic>.from(e),
      ]
    : const [];
List<String> _strings(Object? v) => v is List
    ? [
        for (final e in v)
          if (e != null) e.toString(),
      ]
    : const [];
Map<String, dynamic>? _map(Object? v) =>
    v is Map ? Map<String, dynamic>.from(v) : null;

class ChildClass {
  const ChildClass({
    required this.id,
    required this.name,
    this.courseLine = '',
  });
  final String id;
  final String name;
  final String courseLine;

  factory ChildClass.fromJson(Map<String, dynamic> j) => ChildClass(
        id: _s(j['id']),
        name: _s(j['name']),
        courseLine: _s(j['course_line']),
      );
}

/// The child's assistant for one class: who, and their WhatsApp number.
class Contact {
  const Contact({
    required this.id,
    required this.name,
    this.phone,
    this.classId = '',
    this.className = '',
    this.shared = false,
  });
  final String id;
  final String name;
  final String? phone;
  final String classId;
  final String className;

  /// Shared with another child in the family: shown once.
  final bool shared;

  factory Contact.fromJson(Map<String, dynamic> j) => Contact(
        id: _s(j['id']),
        name: _s(j['name']),
        phone: _sn(j['phone']),
        classId: _s(j['class_id']),
        className: _s(j['class_name']),
        shared: j['shared'] == true,
      );
}

class ParentChild {
  const ParentChild({
    required this.id,
    required this.name,
    required this.firstName,
    this.avatarUrl,
    this.classes = const [],
    this.courseLine = '',
    this.contacts = const [],
  });
  final String id;
  final String name;
  final String firstName;
  final String? avatarUrl;
  final List<ChildClass> classes;
  final String courseLine;
  final List<Contact> contacts;

  factory ParentChild.fromJson(Map<String, dynamic> j) {
    final name = _s(j['name']);
    final first = _s(j['first_name']);
    return ParentChild(
      id: _s(j['id']),
      name: name,
      firstName: first.isNotEmpty ? first : name.split(' ').first,
      avatarUrl: _sn(j['avatar_url']),
      classes: [for (final c in _maps(j['classes'])) ChildClass.fromJson(c)],
      courseLine: _s(j['course_line']),
      contacts: [for (final c in _maps(j['contacts'])) Contact.fromJson(c)],
    );
  }
}

class ParentMe {
  const ParentMe({
    required this.id,
    required this.name,
    required this.phone,
    this.email = '',
    this.relation,
    this.missing = const [],
    this.children = const [],
  });
  final String id;
  final String name;
  final String phone;
  final String email;

  /// mother, father or guardian; null until the parent says.
  final String? relation;

  /// Details to ask for before anything else opens: `name`, `relation`.
  final List<String> missing;
  final List<ParentChild> children;

  factory ParentMe.fromJson(Map<String, dynamic> j) {
    final p = _map(j['parent']) ?? const {};
    return ParentMe(
      id: _s(p['id']),
      name: _s(p['name']),
      phone: _s(p['phone']),
      email: _s(p['email']),
      relation: _sn(p['relation']),
      missing: _strings(j['missing']),
      children: [for (final c in _maps(j['children'])) ParentChild.fromJson(c)],
    );
  }
}

class Score {
  const Score({required this.grade, this.max, this.percent});
  final num grade;
  final num? max;
  final num? percent;

  static Score? fromJson(Object? v) {
    final j = _map(v);
    if (j == null) return null;
    return Score(
      grade: _n(j['grade']) ?? 0,
      max: _n(j['max']),
      percent: _n(j['percent']),
    );
  }
}

/// How the class did on the same exam (milestone 49).
class Comparison {
  const Comparison({
    this.average,
    this.rankPosition,
    this.rankOf,
    this.highest,
    this.bands = const [],
    this.childBand,
  });
  final num? average;
  final int? rankPosition;
  final int? rankOf;
  final num? highest;

  /// Pupils per 10% band, 0-9% first.
  final List<int> bands;
  final int? childBand;

  bool get isEmpty =>
      average == null &&
      rankPosition == null &&
      highest == null &&
      bands.isEmpty;

  static Comparison? fromJson(Object? v) {
    final j = _map(v);
    if (j == null) return null;
    final rank = _map(j['rank']);
    final spread = _map(j['spread']);
    return Comparison(
      average: _n(j['average']),
      rankPosition: rank == null ? null : _i(rank['position']),
      rankOf: rank == null ? null : _i(rank['of']),
      highest: _n(j['highest']),
      bands: spread == null
          ? const []
          : [for (final b in (spread['bands'] as List? ?? const [])) _i(b)],
      childBand: spread == null ? null : _n(spread['child_band'])?.toInt(),
    );
  }
}

class Completion {
  const Completion({required this.percent, this.pagesDone, this.pagesTotal});
  final num percent;
  final int? pagesDone;
  final int? pagesTotal;

  static Completion? fromJson(Object? v) {
    final j = _map(v);
    if (j == null) return null;
    return Completion(
      percent: _n(j['percent']) ?? 0,
      pagesDone: _n(j['pages_done'])?.toInt(),
      pagesTotal: _n(j['pages_total'])?.toInt(),
    );
  }
}

/// One exam or assignment as a parent sees it.
class WorkRow {
  const WorkRow({
    required this.id,
    required this.title,
    required this.kind,
    this.className = '',
    this.courseId,
    this.guestOf,
    this.dueAt,
    this.submittedAt,
    this.states = const [],
    this.score,
    this.hasSheet = false,
    this.beingMarked = false,
    this.cheatRole,
    this.completion,
    this.value,
    this.notePreview = '',
    this.parentNote = '',
    this.comparison,
  });
  final String id;
  final String title;

  /// exam or homework.
  final String kind;
  final String className;
  final String? courseId;

  /// The group the exam was sat with, when it was not the child's own.
  final String? guestOf;
  final DateTime? dueAt;
  final DateTime? submittedAt;

  /// pending, overdue, submitted, late, graded, cheated: several at once.
  final List<String> states;
  final Score? score;
  final bool hasSheet;
  final bool beingMarked;

  /// "copied" or "gave answers", on a confirmed cheat.
  final String? cheatRole;
  final Completion? completion;

  /// The mark when published, else the completion.
  final num? value;
  final String notePreview;

  /// On the summary's latest exam only.
  final String parentNote;
  final Comparison? comparison;

  bool get isExam => kind == 'exam';
  num? get percent => score?.percent;

  factory WorkRow.fromJson(Map<String, dynamic> j) => WorkRow(
        id: _s(j['id']),
        title: _s(j['title']),
        kind: _s(j['kind']).isEmpty ? 'homework' : _s(j['kind']),
        className: _s(j['class_name']),
        courseId: _sn(j['course_id']),
        guestOf: _sn(j['guest_of']),
        dueAt: _d(j['due_at']),
        submittedAt: _d(j['submitted_at']),
        states: _strings(j['states']),
        score: Score.fromJson(j['score']),
        hasSheet: j['has_sheet'] == true,
        beingMarked: j['being_marked'] == true,
        cheatRole: _sn(j['cheat_role']),
        completion: Completion.fromJson(j['completion']),
        value: _n(j['value']),
        notePreview: _s(j['note_preview']),
        parentNote: _s(j['parent_note']),
        comparison: Comparison.fromJson(j['comparison']),
      );
}

class MarkPart {
  const MarkPart({
    required this.label,
    this.topic = '',
    required this.max,
    required this.awarded,
    this.comment = '',
  });
  final String label;
  final String topic;
  final num max;
  final num awarded;
  final String comment;

  factory MarkPart.fromJson(Map<String, dynamic> j) => MarkPart(
        label: _s(j['label']),
        topic: _s(j['topic']),
        max: _n(j['max']) ?? 0,
        awarded: _n(j['awarded']) ?? 0,
        comment: _s(j['comment']),
      );
}

class ParentMarking {
  const ParentMarking({
    this.parts = const [],
    this.strengths = const [],
    this.priorities = const [],
    this.target = '',
  });
  final List<MarkPart> parts;
  final List<String> strengths;
  final List<String> priorities;
  final String target;

  static ParentMarking? fromJson(Object? v) {
    final j = _map(v);
    if (j == null) return null;
    return ParentMarking(
      parts: [for (final p in _maps(j['parts'])) MarkPart.fromJson(p)],
      strengths: _strings(j['strengths']),
      priorities: _strings(j['priorities']),
      target: _s(j['target']),
    );
  }
}

class TeamComment {
  const TeamComment({
    required this.id,
    required this.text,
    required this.authorName,
    this.createdAt,
    this.replies = const [],
  });
  final String id;
  final String text;
  final String authorName;
  final DateTime? createdAt;
  final List<TeamComment> replies;

  factory TeamComment.fromJson(Map<String, dynamic> j) => TeamComment(
        id: _s(j['id']),
        text: _s(j['text']),
        authorName: _s(j['author_name']),
        createdAt: _d(j['created_at']),
        replies: [for (final r in _maps(j['replies'])) TeamComment.fromJson(r)],
      );
}

class WorkDetail {
  const WorkDetail({
    required this.row,
    this.description = '',
    this.released = false,
    this.parentNote = '',
    this.feedback = '',
    this.marking,
    this.paperUrl,
    this.sheetUrl,
    this.comments = const [],
    this.comparison,
  });
  final WorkRow row;
  final String description;
  final bool released;

  /// The teacher's note written for the parent.
  final String parentNote;
  final String feedback;
  final ParentMarking? marking;

  /// The marked paper, once published.
  final String? paperUrl;
  final String? sheetUrl;
  final List<TeamComment> comments;
  final Comparison? comparison;

  factory WorkDetail.fromJson(Map<String, dynamic> j) => WorkDetail(
        row: WorkRow.fromJson(j),
        description: _s(j['description']),
        released: j['released'] == true,
        parentNote: _s(j['parent_note']),
        feedback: _s(j['feedback']),
        marking: ParentMarking.fromJson(j['marking']),
        paperUrl: _sn(j['paper_url']),
        sheetUrl: _sn(j['sheet_url']),
        comments: [
          for (final c in _maps(j['comments'])) TeamComment.fromJson(c),
        ],
        comparison: Comparison.fromJson(j['comparison']),
      );
}

class Lesson {
  const Lesson({
    required this.id,
    required this.title,
    this.group = '',
    this.className = '',
    this.durationSeconds = 0,
    this.percent = 0,
    this.watched = false,
    this.lastWatchedAt,
    this.thumbnailUrl = '',
    this.addedAt,
  });
  final String id;
  final String title;
  final String group;
  final String className;
  final int durationSeconds;
  final num percent;
  final bool watched;
  final DateTime? lastWatchedAt;
  final String thumbnailUrl;
  final DateTime? addedAt;

  factory Lesson.fromJson(Map<String, dynamic> j) => Lesson(
        id: _s(j['id']),
        title: _s(j['title']),
        group: _s(j['group']),
        className: _s(j['class_name']),
        durationSeconds: _i(j['duration_seconds']),
        percent: _n(j['percent']) ?? 0,
        watched: j['watched'] == true,
        lastWatchedAt: _d(j['last_watched_at']),
        thumbnailUrl: _s(j['thumbnail_url']),
        addedAt: _d(j['added_at']),
      );
}

/// A session PDF or an assignment sheet: something to open.
class PortalFile {
  const PortalFile({
    required this.id,
    required this.title,
    this.className = '',
    this.group = '',
    this.at,
    required this.fileUrl,
    this.thumbnailUrl,
  });
  final String id;
  final String title;
  final String className;
  final String group;

  /// When it was added (PDF) or is due (sheet).
  final DateTime? at;
  final String fileUrl;
  final String? thumbnailUrl;

  factory PortalFile.fromJson(Map<String, dynamic> j) => PortalFile(
        id: _s(j['id']),
        title: _s(j['title']),
        className: _s(j['class_name']),
        group: _s(j['group']),
        at: _d(j['added_at'] ?? j['due_at']),
        fileUrl: _s(j['file_url']),
        thumbnailUrl: _sn(j['thumbnail_url']),
      );
}

class Learning {
  const Learning({
    this.lessons = const [],
    this.pastPapers = const [],
    this.sessionPdfs = const [],
    this.sheets = const [],
  });
  final List<Lesson> lessons;
  final List<Lesson> pastPapers;
  final List<PortalFile> sessionPdfs;
  final List<PortalFile> sheets;

  factory Learning.fromJson(Map<String, dynamic> j) => Learning(
        lessons: [for (final l in _maps(j['lessons'])) Lesson.fromJson(l)],
        pastPapers: [
          for (final l in _maps(j['past_papers'])) Lesson.fromJson(l),
        ],
        sessionPdfs: [
          for (final p in _maps(j['session_pdfs'])) PortalFile.fromJson(p),
        ],
        sheets: [for (final s in _maps(j['sheets'])) PortalFile.fromJson(s)],
      );
}

class TrendPoint {
  const TrendPoint({
    required this.id,
    required this.title,
    required this.percent,
    this.classAverage,
  });
  final String id;
  final String title;
  final num percent;
  final num? classAverage;

  factory TrendPoint.fromJson(Map<String, dynamic> j) => TrendPoint(
        id: _s(j['id']),
        title: _s(j['title']),
        percent: _n(j['percent']) ?? 0,
        classAverage: _n(j['class_average']),
      );
}

/// Missed homework in a row (milestone 56).
class MissedStreak {
  const MissedStreak({
    required this.count,
    this.className = '',
    this.missed = const [],
  });
  final int count;
  final String className;

  /// (title, due) of each missed one.
  final List<(String, DateTime?)> missed;

  static MissedStreak? fromJson(Object? v) {
    final j = _map(v);
    if (j == null) return null;
    return MissedStreak(
      count: _i(j['count']),
      className: _s(j['class_name']),
      missed: [
        for (final m in _maps(j['missed'])) (_s(m['title']), _d(m['due_at'])),
      ],
    );
  }
}

/// Extra online sessions in one week (milestone 53).
class OnlineWeek {
  const OnlineWeek({
    this.weekStart,
    this.label = '',
    required this.attended,
    required this.perWeek,
  });
  final DateTime? weekStart;
  final String label;
  final int attended;
  final int perWeek;

  static OnlineWeek? fromJson(Object? v) {
    final j = _map(v);
    if (j == null) return null;
    return OnlineWeek(
      weekStart: _d(j['week_start']),
      label: _s(j['label']),
      attended: _i(j['attended']),
      perWeek: _i(j['per_week']),
    );
  }
}

class Summary {
  const Summary({
    this.examsAverage,
    this.examsMarked = 0,
    this.homeworkAverage,
    this.homeworkHandedIn = 0,
    this.homeworkDue = 0,
    this.attendanceRate,
    this.attendanceCounts = const {},
    this.onlineThisWeek,
    this.lessonsWatched = 0,
    this.lessonsTotal = 0,
    this.examTrend = const [],
    this.latestExam,
    this.comingUp = const [],
    this.latestPdfs = const [],
    this.latestVideos = const [],
    this.contacts = const [],
    this.missedStreak,
  });
  final num? examsAverage;
  final int examsMarked;
  final num? homeworkAverage;
  final int homeworkHandedIn;
  final int homeworkDue;
  final num? attendanceRate;
  final Map<String, int> attendanceCounts;
  final OnlineWeek? onlineThisWeek;
  final int lessonsWatched;
  final int lessonsTotal;
  final List<TrendPoint> examTrend;
  final WorkRow? latestExam;
  final List<WorkRow> comingUp;
  final List<PortalFile> latestPdfs;
  final List<Lesson> latestVideos;
  final List<Contact> contacts;
  final MissedStreak? missedStreak;

  factory Summary.fromJson(Map<String, dynamic> j) {
    final exams = _map(j['exams']) ?? const {};
    final hw = _map(j['homework']) ?? const {};
    final att = _map(j['attendance']) ?? const {};
    final lessons = _map(j['lessons']) ?? const {};
    final counts = _map(att['counts']) ?? const {};
    final latest = _map(j['latest_exam']);
    return Summary(
      examsAverage: _n(exams['average']),
      examsMarked: _i(exams['marked']),
      homeworkAverage: _n(hw['average']),
      homeworkHandedIn: _i(hw['handed_in']),
      homeworkDue: _i(hw['due']),
      attendanceRate: _n(att['rate']),
      attendanceCounts: {for (final e in counts.entries) e.key: _i(e.value)},
      onlineThisWeek: OnlineWeek.fromJson(att['online_this_week']),
      lessonsWatched: _i(lessons['watched']),
      lessonsTotal: _i(lessons['total']),
      examTrend: [
        for (final p in _maps(j['exam_trend'])) TrendPoint.fromJson(p),
      ],
      latestExam: latest == null ? null : WorkRow.fromJson(latest),
      comingUp: [for (final r in _maps(j['coming_up'])) WorkRow.fromJson(r)],
      latestPdfs: [
        for (final p in _maps(j['latest_pdfs'])) PortalFile.fromJson(p),
      ],
      latestVideos: [
        for (final l in _maps(j['latest_videos'])) Lesson.fromJson(l),
      ],
      contacts: [for (final c in _maps(j['contacts'])) Contact.fromJson(c)],
      missedStreak: MissedStreak.fromJson(j['missed_streak']),
    );
  }
}

class AttendanceSession {
  const AttendanceSession({
    required this.id,
    this.date,
    this.title = '',
    this.className = '',
    required this.status,
  });
  final String id;
  final DateTime? date;
  final String title;
  final String className;

  /// present, late, absent or excused.
  final String status;

  factory AttendanceSession.fromJson(Map<String, dynamic> j) =>
      AttendanceSession(
        id: _s(j['id']),
        date: _d(j['date']),
        title: _s(j['title']),
        className: _s(j['class_name']),
        status: _s(j['status']).isEmpty ? 'absent' : _s(j['status']),
      );
}

class Attendance {
  const Attendance({
    this.sessions = const [],
    this.counts = const {},
    this.rate,
    this.online = const [],
  });
  final List<AttendanceSession> sessions;
  final Map<String, int> counts;
  final num? rate;
  final List<OnlineWeek> online;

  factory Attendance.fromJson(Map<String, dynamic> j) {
    final counts = _map(j['counts']) ?? const {};
    return Attendance(
      sessions: [
        for (final s in _maps(j['sessions'])) AttendanceSession.fromJson(s),
      ],
      counts: {for (final e in counts.entries) e.key: _i(e.value)},
      rate: _n(j['rate']),
      online: [
        for (final w in _maps(j['online'])) OnlineWeek.fromJson(w),
      ].whereType<OnlineWeek>().toList(),
    );
  }
}

class AbsenceRequest {
  const AbsenceRequest({
    required this.id,
    this.className = '',
    this.dates = const [],
    this.reason = '',
    this.note = '',
    required this.status,
    this.declineReason = '',
    this.createdAt,
  });
  final String id;
  final String className;

  /// YYYY-MM-DD, as the parent chose them.
  final List<String> dates;
  final String reason;
  final String note;

  /// pending, approved or declined.
  final String status;
  final String declineReason;
  final DateTime? createdAt;

  factory AbsenceRequest.fromJson(Map<String, dynamic> j) => AbsenceRequest(
        id: _s(j['id']),
        className: _s(j['class_name']),
        dates: _strings(j['dates']),
        reason: _s(j['reason']),
        note: _s(j['note']),
        status: _s(j['status']).isEmpty ? 'pending' : _s(j['status']),
        declineReason: _s(j['decline_reason']),
        createdAt: _d(j['created_at']),
      );
}

class Absences {
  const Absences({
    this.requests = const [],
    this.classes = const [],
    required this.minDate,
    this.maxDate,
  });
  final List<AbsenceRequest> requests;

  /// (id, name) of the classes an absence can be reported for.
  final List<(String, String)> classes;
  final DateTime minDate;
  final DateTime? maxDate;

  factory Absences.fromJson(Map<String, dynamic> j) => Absences(
        requests: [
          for (final r in _maps(j['requests'])) AbsenceRequest.fromJson(r),
        ],
        classes: [
          for (final c in _maps(j['classes'])) (_s(c['id']), _s(c['name'])),
        ],
        minDate: _d(j['min_date']) ??
            DateTime.now().subtract(const Duration(days: 7)),
        maxDate: _d(j['max_date']),
      );
}

class Notice {
  const Notice({
    required this.id,
    required this.title,
    this.message = '',
    this.titleAr = '',
    this.messageAr = '',
    this.workId = '',
    this.createdAt,
  });
  final String id;
  final String title;
  final String message;

  /// Empty on the notices sent before parents had their own (2027).
  final String titleAr;
  final String messageAr;

  /// The homework or exam it is about; empty when it is about none.
  final String workId;
  final DateTime? createdAt;

  factory Notice.fromJson(Map<String, dynamic> j) => Notice(
        id: _s(j['id']),
        title: _s(j['title']),
        message: _s(j['message']),
        titleAr: _s(j['title_ar']),
        messageAr: _s(j['message_ar']),
        workId: _s(j['assignment_id']),
        createdAt: _d(j['created_at']),
      );
}
