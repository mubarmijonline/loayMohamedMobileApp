# 11 - Parent: summary, learning, attendance

**Goal.** The app does what the website does here (docs/PLAN.md, student and parent gap tables).

**How.** A child's page with the course switch, the four facts, the missed-homework banner, exams so far, coming up, reports and notifications. Learning: videos watched, past papers, session PDFs, sheets. Attendance with absences and reporting an absence exactly as the website's form.

**Acceptance.** test/features/parent_portal_test.dart. Previews in test/preview/areas/. `flutter analyze` no issues; `flutter test` passes.

**Status.** Built 2026-12-11 on `feat/website-parity`, against a pretend server; not yet tried against the live server or on a device.
