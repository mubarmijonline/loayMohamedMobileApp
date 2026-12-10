# 03 - The app looks like the website

**Goal.** Asked 2026-12-10: "revamp the whole UI/UX ... cool, responsive, user
friendly ... look like the website". A student moving between the website and
the app sees one product.

**Reference.** The student portal as built (`loay_mohamed/frontend/student-portal`),
rendered at 390 px in both modes with made-up data. Values come from its
`design-system/tokens.ts` and `theme.ts`, not from `docs/mobile/THEME_SPEC.md`,
which describes an older portal palette.

**What changes.**
1. **Foundation.** Tokens copied from `tokens.ts` (light and dark, tones),
   Google Sans bundled (SIL OFL, static weights 400 to 700; no font download at
   run time), the backdrop (page colour, 26 px graph paper, the aurora blooms,
   the maths drawing painted in the brand gradient; the portrait drawing on a
   phone), glass panels (tint, 9 px blur, hairline, lit top edge, radius 16;
   solid when the phone asks for less transparency), the brand hero (navy to
   blue, 34 px grid, Mr. Loay's photo), tone chips, score ring, stat tiles.
2. **Shell.** Top bar as the website's (logo, "Mr. Loay Motawie", course line,
   bell with count, avatar), a glass bottom bar on phones and a side rail on
   tablets; "Subjects" becomes "Courses" as on the website.
3. **Screens**, one at a time, each compared with its website page: Home,
   Courses and a course, Videos, Tasks and detail, Inbox, Profile and Settings,
   Login, Register, Complete profile, Splash, the player's chrome, and the
   parent screens.

**Acceptance.** `flutter analyze` no errors; `flutter test` passes; for each
screen, screenshots at phone (390 x 844) and tablet (820 x 1180) in light and
dark beside the website's; no hex colour left in a screen file outside media
overlays.

**Preview harness.** `test/preview/preview_test.dart` draws each screen with
made-up data from a pretend server (the app's own Dio client, its HTTP
adapter replaced), at 390 x 844 and 820 x 1180, light and dark:

    flutter test test/preview --dart-define=PREVIEW_OUT=/some/dir

It is skipped in a normal `flutter test`. Note: the test renderer does not
draw blurred shadows or backdrop blur, so card shadows look hard-edged in the
PNGs; on a device they are soft.

**Font build.** Google Sans from google/fonts `ofl/googlesans` (variable,
axes opsz 17-18, wght 400-700, GRAD), cut with fontTools into static
Regular/Medium/SemiBold/Bold at opsz 17, GRAD 0, subset to Latin, Latin
Extended, Greek, punctuation, arrows, maths operators and shapes (about
147 KB each). Licence in `assets/fonts/GoogleSans-OFL.txt`.

**Status.** Done 2026-12-10 on `feat/website-parity`, not yet tried on a device: every
student and parent screen, sign-in included. 156 tests pass.
