# Loay Motawie app: functional PRD

The phone and tablet app for Mr. Loay Motawie's maths students and their
parents. It does what the website's student and parent portals do, on a phone,
and looks like them. This file says what people can do and what the app
promises. How it is built is in `PLAN.md`.

## Users and roles

| Role | Who | How they sign in |
|---|---|---|
| Student | Enrolled in one or more of Mr. Loay's courses | Email or phone, and password; can register |
| Parent | A student's parent or guardian | Phone number and a one-time code, or the login the team issued |

Staff (teacher, assistants, admins) use the website, not the app.

## What a student can do

- **Home.** A welcome with Mr. Loay's photo; their course (level, board,
  sitting, months to go); their latest exam (score, grade, change on the last
  exam); homework to do (overdue, due this week); videos watched of all; unread
  notifications; upcoming work; recent notifications. Each fact opens its page.
- **Courses.** Their courses with progress (homework, exams, videos, past
  paper videos). A course opens to its videos, homework and exams. The course
  catalogue and "request to join" stay available (see `PLAN.md`).
- **Videos.** Every lesson grouped by course and topic, in the teacher's order,
  each with a thumbnail, length, and a bar showing how much is watched
  ("46% watched", "Watched" at 90%). Filter all / unwatched / watched, search,
  list or grid. A lesson plays in the app's own player: resume where they left
  off, skip 10 s, full screen, their name drifting over the picture; no
  sharing, no screen recording.
- **Homework and exams.** Grouped Overdue, This week, Later, No due date, then
  done by month. Each opens to the paper, the due date, what to hand in, and
  after marking the score, grade, a breakdown by question, strengths,
  priorities and the marked paper. They hand in photos or a PDF, and can hand
  in again until it is marked. They read and reply to the team's comments.
- **Notifications.** A list, newest first, unread marked; mark one or all read;
  push notifications open the right page.
- **Profile.** Their details, photo, phone, password; light, dark or the
  phone's own setting; push on or off; delete the account.

Later milestones (see `PLAN.md`) add session PDFs, past paper videos,
attendance check-in, self-marking and guest exams, as the website has them.

## What a parent can do

- See each child: progress, homework and exams with marks, attendance, and
  notifications. Later milestones add exam notes, learning, absences, report
  PDFs and profile changes, as on the website.

## Screens and flows

Splash, then Login (Student / Parent) or straight in when signed in. A first
login with missing details goes to Complete profile first. Students land on
Home with a bottom bar: Home, Courses, Tasks, Inbox, Profile. Videos open the
player; homework and exams open their detail. Parents land on their children
and open a child.

## Look and feel

- The website's look: the same navy and blue brand, the same light and dark
  modes (dark is navy, not grey), the same type (Google Sans), tinted glass
  panels over a faint maths drawing on graph paper, a blue hero with Mr. Loay's
  photo heading each main page, and the same status colours (green done, amber
  to do or part-watched, red overdue, blue info).
- Works on any phone and on tablets: one column on a phone, wider layouts on a
  tablet, big touch targets (44 pt), nothing cut off by the notch or home bar.
- Readable: body text at least 4.5:1 against what is behind it in both modes.
  Anyone who asked the phone for less transparency gets solid panels.

## Rules the app enforces

- Only enrolled students see a course's lessons and work; the server decides.
- Lesson links are never shown, copied or logged.
- Signing out on one device does not sign out the others; a password change
  signs out everywhere.

## Out of scope

- Staff features (marking, class management, reports to send).
- Payments.
- Arabic layout (the website is English only for students).

## How done is verified

Each milestone in `docs/milestones/` names its check. In general:
`flutter analyze` with no errors, `flutter test` passing, screenshots of each
changed screen at phone and tablet size in both modes compared with the
website, and a run on a real iPhone before a store build.
