# 07 - Check in to a lesson

**Goal.** The app does what the website does here (docs/PLAN.md, student and parent gap tables).

**How.** A banner on Home and the course page while a lesson takes attendance, with one-tap check-in, then "You're checked in". /attend/<token> (and the website's /student/app/attend/<token>) checks in from a QR link; /attend takes the six-character code. Wording as the website's. Not done: making scanned QR codes open the app instead of the website needs iOS associated domains / Android app links.

**Acceptance.** test/features/checkin_courses_profile_test.dart. Previews in test/preview/areas/. `flutter analyze` no issues; `flutter test` passes.

**Status.** Built 2026-12-11 on `feat/website-parity`, against a pretend server; not yet tried against the live server or on a device.
