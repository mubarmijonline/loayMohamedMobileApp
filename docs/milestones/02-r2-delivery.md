# 02 - Lesson videos from Cloudflare R2 in the app

**Goal.** App viewers stop costing server traffic, as website viewers stopped on
2026-12-08 (loay_mohamed milestone 75). Before this the app's video route sent
every byte through the server.

**How it works.**
- Server: `GET /api/v1/student/content/<id>/video-link` returns a signed R2 link
  (one hour) as data, or none when R2 is not serving that lesson. The app does
  not follow a redirect because its player sends a Bearer header with every
  request, and that header would travel to R2 next to the signature.
  `/drive-stream?proxy=1&why=` counts an app fallback like a web one.
- App (`secure_native_player.dart`, rules in `r2_playback.dart`): asks for the
  link first and plays it with no Authorization header. Three minutes before
  expiry it opens a fresh link at the same place and swaps, keeping play or
  pause. On an R2 error, or 20 s of buffering, it plays the proxy with
  `?proxy=1&why=` for the rest of the lesson, from the same place. No link, an
  old server without the route, or any failure to ask means the proxy, as
  before. The app has no speed control, so only the place needs keeping.
- Fixed on the way: a mid-lesson error left a black screen with no "Try again"
  (video_player marks an errored player not initialised and at zero, and the
  check sat behind an initialised test). It now shows the error view, and a
  swap starts from the last place seen while healthy.

**Acceptance.**
- loay_mohamed `tests/test_r2_mirror.py::test_the_app_gets_the_link_as_data_and_its_fallback_counts`.
- `test/features/r2_playback_test.dart` (7 tests, fake video platform): R2
  played without the token; no link plays the proxy with it; R2 refused at
  start falls back at the resume point; a link near expiry is swapped at the
  same place and keeps playing; a mid-lesson R2 error falls back at the same
  place; a mid-lesson proxy error shows the error view.
- On a phone, once the server is restarted: access.log shows `video-link`
  calls and no `drive-stream` bytes for app lessons on R2 classes.

**Status.** Code and tests done 2026-12-10: app 05b2d2c, server fbf5ef12. Server half needs a
restart of the site to go live (restart only when marking is idle). The app
half needs a new store build; build 14 and older keep using the proxy, which
still works.
