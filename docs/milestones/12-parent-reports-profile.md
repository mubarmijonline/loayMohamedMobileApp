# 12 - Parent: reports and profile

**Goal.** The app does what the website does here (docs/PLAN.md, student and parent gap tables).

**How.** Report PDFs the website lists and the ones it makes, opened after a token download. Parent profile: name, relation, email; change mobile (current password), change password; sign out. Parent home's top bar is glass like the student app's.

**Acceptance.** test/features/parent_portal_test.dart. Previews in test/preview/areas/. `flutter analyze` no issues; `flutter test` passes.

**Status.** Built 2026-12-11 on `feat/website-parity`, against a pretend server; not yet tried against the live server or on a device.
