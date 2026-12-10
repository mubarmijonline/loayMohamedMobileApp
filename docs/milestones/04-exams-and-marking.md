# 04 - Exams and marking as on the website

**Goal.** The app does what the website does here (docs/PLAN.md, student and parent gap tables).

**How.** Lists and detail come from the website's routes through /api/v1/web/ (falling back to the app API), so they carry grade letters (A* to U, 9 to 3), pages done, guest exams, "Being marked" and the released mark. Detail adds comments with replies (reply, delete own), the guest tag and "Sat with <class>", and "Uploading is closed" when a guest may not upload. Grade letters show on Tasks rows, the exam results strip and Home's latest-exam tile.

**Acceptance.** test/features/assignment_web_test.dart (parsing, merge of the two detail answers, comment replies, website error text). Previews in test/preview/areas/. `flutter analyze` no issues; `flutter test` passes.

**Status.** Built 2026-12-11 on `feat/website-parity`, against a pretend server; not yet tried against the live server or on a device.
