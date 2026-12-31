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

**Update 2026-12-11: the bridge.** Instead of a hand-written /api/v1 twin per
feature, the server's `/api/v1/web/<path>` runs the website's own route
(`/api/student/<path>` for a student, `/api/parent/<path>` for a parent) as
the token's user (loay_mohamed 11ca5226). The app's `WebApi`
(lib/core/network/web_api.dart) uses it. The notes below describe the plan
before that and are kept for the record.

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
| S12 | Player: 1080p phone copy fallback, light copy for a weak line, cover with class and topic | yes | yes | yes (2026-12-31, milestone 02) |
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

1. `01-cleanup` - done 05b2d2c: Cloudflare Stream code removed.
2. `02-r2-delivery` - done 05b2d2c (server fbf5ef12): S13, see its milestone file.
3. `03-ui-revamp` - built (see its file) - asked 2026-12-10: the whole app looks like the website.
   Done before the feature milestones so their screens are built once, in the
   new style. See its milestone file; `docs/PRD.md` is the functional spec.
4. `04-exams-and-marking` - built (see its file) - S4, S6, S9: exams tab, grade letters, breakdown, comments.
5. `05-uploads` - built (see its file) - S7: upload in pieces, remove a file.
6. `06-pdfs-and-past-papers` - built (see its file) - S1, S2.
7. `07-attendance-checkin` - built (see its file) - S3.
8. `08-self-marking` - built (see its file) - S5.
9. `09-courses-and-profile` - built (see its file) - S8, S10, S11, S12.
10. `10-parent-exams-homework` - built (see its file) - P2, P3.
11. `11-parent-learning-attendance` - built (see its file) - P1, P4, P5.
12. `12-parent-reports-profile` - built (see its file) - P6, P7.
13. `13-iphone-xtool` - guide written (docs/IPHONE_WITH_XTOOL.md), build job on main (ios-sideload); asked 2026-12-10: a step-by-step guide to build and
    install on the owner's iPhone with xtool. First check xtool can build a
    Flutter app at all (it is made for Swift packages), from its own docs.
14. `14-site-links-and-brand-loader` - built (see its file) - asked
    2026-12-11: QR attendance checked, site links open the app, a branded
    loading animation.

## Open items to verify before each milestone

- Exact response shapes of the web routes (read the route, not the TS type).
- Whether `/api/v1/student/classes` already returns progress counts.
- Backend changes go live only on restart; follow the restart-when-idle rule.
