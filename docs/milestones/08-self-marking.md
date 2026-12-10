# 08 - Mark my own paper

**Goal.** The app does what the website does here (docs/PLAN.md, student and parent gap tables).

**How.** Where the class allows it, "Mark my paper" with the one-attempt confirmation, the wait, the held-for-the-teacher message and "Ask to mark again" with a reason, as the website's SelfMarkCard.

**Acceptance.** test/features/assignment_web_test.dart. Previews in test/preview/areas/. `flutter analyze` no issues; `flutter test` passes.

**Status.** Built 2026-12-11 on `feat/website-parity`, against a pretend server; not yet tried against the live server or on a device.
