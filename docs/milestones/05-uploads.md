# 05 - Hand in several files in pieces

**Goal.** The app does what the website does here (docs/PLAN.md, student and parent gap tables).

**How.** Several photos/PDFs go up in 1 MB pieces through the app API's upload routes (carry on after a drop, retry with waits, refusal stops), with a progress bar and the 100 MB limit. Handing in again offers "Add to it" (default, as the website) or "Replace it"; the server's finish route takes mode "add" (loay_mohamed fb63d34d). Each handed-in file can be removed until the mark is released. Text-only work still uses the single request.

**Acceptance.** test/features/assignment_web_test.dart (pieces, carry on, refusal, empty, add mode); loay_mohamed tests/test_mobile_upload_in_pieces.py. Previews in test/preview/areas/. `flutter analyze` no issues; `flutter test` passes.

**Status.** Built 2026-12-11 on `feat/website-parity`, against a pretend server; not yet tried against the live server or on a device.
