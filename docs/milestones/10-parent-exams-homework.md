# 10 - Parent: exams and homework

**Goal.** The app does what the website does here (docs/PLAN.md, student and parent gap tables).

**How.** The parent side runs on the website's parent portal through /api/v1/web/ (lib/features/parent/portal/). Exams with the trend and the teacher's note for the parent; assignments with marks or how much was done; detail with the marked paper and sheet PDFs, the class comparison, question by question and the team's comments.

**Acceptance.** test/features/parent_portal_test.dart. Previews in test/preview/areas/. `flutter analyze` no issues; `flutter test` passes.

**Status.** Built 2026-12-11 on `feat/website-parity`, against a pretend server; not yet tried against the live server or on a device.
