# 09 - Courses and profile as on the website

**Goal.** The app does what the website does here (docs/PLAN.md, student and parent gap tables).

**How.** The Courses tab uses the website's list: courses awaiting approval (dashed amber card), the board, past-paper progress, pending and closed chips. Home's course card shows our mark beside the board's. Profile adds "Student since", course chips, parent's name, the real password state, and changing email with the website's rules.

**Acceptance.** test/features/checkin_courses_profile_test.dart. Previews in test/preview/areas/. `flutter analyze` no issues; `flutter test` passes.

**Status.** Built 2026-12-11 on `feat/website-parity`, against a pretend server; not yet tried against the live server or on a device.
