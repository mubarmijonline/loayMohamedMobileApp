# 01 - Remove the dead Cloudflare Stream code

**Goal.** The app carries no code for routes the server does not have.

**What went.** `features/videos/class_videos_screen.dart`,
`features/content_player/secure_stream_player.dart`, the `/classes/<id>/videos`
route, the "video" push branch (the server never sends one), the repository
calls to `/api/student/classes/<id>/videos`, `/api/student/videos/<id>/playback`
and `/progress`, `/api/security/event`, their providers and the `VideoItem`,
`VideoGroup`, `ClassVideos` and `PlaybackTicket` models.

**Kept on purpose.** The Subjects screen and "request to join": they still work
against the server. See `docs/PLAN.md`.

**Acceptance.** `flutter analyze` shows no errors; `flutter test` passes (148
before, 148 after).

**Status.** Done 2026-12-10, branch `feat/website-parity`, not committed yet.
