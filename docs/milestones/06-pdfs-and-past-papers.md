# 06 - Session PDFs and Past Paper Videos

**Goal.** The app does what the website does here (docs/PLAN.md, student and parent gap tables).

**How.** Session PDFs grouped by course and topic with first-page pictures and search, opened in the phone's own viewer after a token download (R2 links fetched without the token). Past Paper Videos laid out like the lesson library, with their own progress (website 90% rule); they play in the app's player. Home and the course page show "Your library" when there is anything in it; routes /pdfs and /past-papers (?class=<id>).

**Acceptance.** test/features/library_models_test.dart. Previews in test/preview/areas/. `flutter analyze` no issues; `flutter test` passes.

**Status.** Built 2026-12-11 on `feat/website-parity`, against a pretend server; not yet tried against the live server or on a device.
