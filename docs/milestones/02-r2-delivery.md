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

**Status.** Code and tests done 2026-12-10: app 05b2d2c, server fbf5ef12. Server half live since
the web service restart on 2026-12-11 00:50 (marking idle). The app
half needs a new store build; build 14 and older keep using the proxy, which
still works.

## 2026-12-30: phones that cannot decode the full size

**Found** (website milestone 105). Lessons and many question clips are tablet recordings, 2736x1824 or 2880x1920. 35 of
the 195 full-size openings in the app since 8 December failed, on 14 students' phones (Galaxy A15, A16, A7x, Tab A7 and
A8, Honor, Oppo, Lenovo tablets). The app took the decoder's error for a failed link and asked our server for the same
file, which could not open either. The server's notes have asked for the phone copy since 30 September (plan row S12);
this copy of them never had that section.

**Now.**
- `R2Playback.cannotDecode` tells a decoder error from a link or a line that failed. The player then opens the phone
  copy (`?quality=phone`) from R2 at the same place, for lessons and clips. If the phone itself says the picture is more
  than it can decode, the app remembers it (`lm.video.needsPhoneCopy`) and starts on the copy from then on.
- A clip's copy is made when the first phone asks: the student reads that it is being prepared, with "Try again".
- Our server is asked with the login as it is then, not the one the lesson started with (a token lasts an hour), and
  when it fails too the player stops and says so. On 24 December it had asked 106 times in four minutes.

**Checked.** `test/features/r2_playback_test.dart`, 24 tests. Phones with version 1.1.6 or older need no update: the
server remembers them after the first failure. On a real phone of the list above: to do with the next build.

## 2026-12-31: quality by what the phone and the line can take

**Goal.** Owner: "I want it depending on whether they can support it or not, like their connection is stable or not". The
website's half and the reasons are loay_mohamed milestone 106; both follow one rule with the same numbers.

**Now.**
- `LineWatch` (`line_watch.dart`) tells from the player itself, once a second, how much time the student loses. A lesson that
  keeps running dry (from the second stop within five minutes on, two seconds lost in all), or that waits ten seconds in one
  go (also before it has opened), goes on with the light copy (`/video-link?quality=light`, a third of the data) from the same
  second at the same speed. The old player is let go first: it would take half of the line.
- With no light copy yet the server makes one, in a quarter of an hour or so, and the lesson goes on as it is.
- The next lessons start light (`lm.video.weakLine`, for a day at most). When half a minute of one arrives six times as fast as
  it is watched, the full size comes back without a break. A lesson the line has failed gets it back once, after five
  minutes without trouble.
- The player remembers what the student wants, apart from what it is doing (`_Video.wanted`). On Android one that waits for
  data says it is not playing. So the 20-second watchdog never worked there, and a lesson replaced after an error opened
  paused, although the student had not paused it. A swap now asks at its end what the student wants: Play pressed meanwhile
  used to be lost, and a lesson left during a swap could start behind the app.
- The 20-second watchdog no longer believes the player's word: an iPhone says "buffering" and plays on. Only a picture that
  stands still with nothing arriving gets a fresh link.
- Question clips have no light copy; the watchdog is theirs too.

**Checked.** `test/features/line_watch_test.dart` and `r2_playback_test.dart`, 47 tests, the player simulated as Android and as
an iPhone; the whole suite, 277. On a real phone with a weak line: to do with the next build.
