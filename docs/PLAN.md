# Plan: bring the app up to the website (2026-12-10)

The app (build 1.0.5+14, in App Review) was built against an older website.
The website has gained many student and parent features since. This plan lists
the gap and the order to close it.

Sources compared:
- App: `lib/` (89 Dart files), `MOBILE_API_ENDPOINTS.txt`.
- Website: `frontend/student-portal`, `frontend/parent-portal`, backend
  blueprints `mobile_api` + `parent` (the `/api/v1` the app uses),
  `student_v2/api.py` (`/api/student`, web student), `parent_web`
  (`/api/parent`, web parent), `docs/PRD.md`.

## How the app talks to the server

- The app uses `/api/v1` with a Bearer token. The web portals use
  `/api/student` and `/api/parent` with a cookie session.
- Most new website features exist only on the web APIs. Each one needs a
  `/api/v1` twin in the backend (`mobile_api` or `parent` blueprint) before the
  app can use it. The twin should call the same service code the web route
  uses, so the two never drift.
- Decision: extend `/api/v1`, do not open the cookie APIs to Bearer tokens.
  Same pattern the app already uses; keeps web CSRF rules untouched.

## Student gap

| # | Website feature | Web API | /api/v1 | App |
|---|---|---|---|---|
| S1 | Session PDFs library (`/pdfs`), thumbnails, open file | yes | no | no |
| S2 | Past Paper Videos, own list and own completion (milestone 61) | yes | partial (`kind`) | no |
| S3 | Attendance QR check-in (`/attend`, open check-in banner) | yes | no | no |
| S4 | Exams page apart from homework; grade letter (A* to U, 9 to 3); marking breakdown (parts, strengths, priorities, target); marking progress | yes | partial (no grade letter, no progress) | partial |
| S5 | Self-marking (mark own paper, ask for a go) | yes | no | no |
| S6 | Comments on an assignment, replies, delete own reply | yes | yes | models only, no screen |
| S7 | Upload in pieces with progress; remove one submitted file | yes | upload yes, remove no | no (single upload) |
| S8 | Classes list with per-class progress (homework, quiz, video, past paper); "awaiting approval" classes | yes | to verify | partial |
| S9 | Guest exams (sitting another group's exam) | yes | partial | no |
| S10 | Homework pages done (completion for unmarked homework) | yes | yes | to verify |
| S11 | Profile: email change, parent name, grades, classes, member since | yes | partial | partial |
| S12 | Player: 1080p phone copy fallback, cover with class and topic | yes | partial | to verify |
| S13 | Video and PDF delivery from R2 (milestone 75): signed one-hour link, old Drive proxy as automatic fallback | yes (`r2_mirror.video_redirect`, `pdf_redirect`) | no: `/api/v1/student/content/<id>/drive-stream` still proxies every byte through the server | no |

## Parent gap

The app's parent side has one child screen with assignments, quizzes,
attendance, progress and notifications. The web parent portal has:

| # | Website feature | Web API | /api/v1 | App |
|---|---|---|---|---|
| P1 | Home summary per child, comparisons (milestone 49) | yes | no | partial |
| P2 | Exams list and detail: grade, teacher's note to parent, marked paper PDF | yes | no | no |
| P3 | Homework list and detail, homework sheet | yes | partial | partial |
| P4 | Learning: lessons watched, session PDFs | yes | no | no |
| P5 | Attendance and absences; parent reports an absence | yes | partial (read) | partial (read) |
| P6 | Report PDFs (weekly/monthly) | yes | list only | no |
| P7 | Parent profile: change password, change phone | yes | no | no |

## Dead code to remove

- Cloudflare Stream calls (`/api/student/classes/<id>/videos`,
  `/api/student/videos/<id>/playback|progress`, `/api/security/event`): these
  routes do not exist on the server, and the server never sends the "video"
  push that opened that screen. Removed in milestone 01. Bunny and Cloudflare
  Stream are unused. Video lives on Google Drive and is delivered from a
  Cloudflare R2 copy through signed links, with the Drive proxy as fallback
  (S13). R2 stays.
- Not dead, kept: the Subjects screen is the class catalogue, and "request to
  join" still works end to end (admin has a page for it), though no request
  has ever been made (0 in the database on 2026-12-10). Whether to keep it is
  the owner's call; the website students join through registration forms.

## Milestones (delivery order)

Each milestone = backend `/api/v1` twin + tests in loay_mohamed, then the app
screen + widget test here. Files in `docs/milestones/`. One store build at
the end, after build 14 clears review.

1. `01-cleanup` - done (uncommitted): Cloudflare Stream code removed.
2. `02-r2-delivery` - done (uncommitted): S13, see its milestone file.
3. `03-exams-and-marking` - S4, S6, S9: exams tab, grade letters, breakdown, comments.
4. `04-uploads` - S7: upload in pieces, remove a file.
5. `05-pdfs-and-past-papers` - S1, S2.
6. `06-attendance-checkin` - S3.
7. `07-self-marking` - S5.
8. `08-classes-and-profile` - S8, S10, S11, S12.
9. `09-parent-exams-homework` - P2, P3.
10. `10-parent-learning-attendance` - P1, P4, P5.
11. `11-parent-reports-profile` - P6, P7.
12. `12-ui-revamp` - asked 2026-12-10: the whole app redesigned to look like
    the website (its palette, type and components; responsive phone and
    tablet; easier to use). Starts with a functional `docs/PRD.md` and a
    design pass. Ordering against 03-11 to agree with the owner: doing the
    look first means the new screens are built once, in the new style.
13. `13-iphone-xtool` - asked 2026-12-10: build and install on the owner's
    iPhone with xtool. Needs: xtool installed on this Linux machine, an Apple
    ID for signing, the iPhone paired (USB or network). To verify then.

## Open items to verify before each milestone

- Exact response shapes of the web routes (read the route, not the TS type).
- Whether `/api/v1/student/classes` already returns progress counts.
- Backend changes go live only on restart; follow the restart-when-idle rule.
