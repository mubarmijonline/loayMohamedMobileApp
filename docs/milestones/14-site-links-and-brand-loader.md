# 14 - Site links open the app, QR attendance, branded loading

Asked 2026-12-11: "make sure for students side that attendance by qr code is
working", "when any link related to the site to be auto open or redirected
to the app, like class registration", "a branded loading instead of the
circle loop ... especially for the first page".

**Goal.**
- Attendance by QR works from the app: the in-app scanner reads the
  teacher's attendance QR (`/student/app/attend/<token>`); before this it
  only took classified-book codes and refused it. The check-in page has a
  "Scan the QR code" button.
- Links to loaymotawie.com open in the app when it is installed:
  attendance, classified QR clips (`/q/`), class registration links (`/r/`,
  joined at once by a new Join page, or right after signing in), and the
  student and parent portal pages (`lib/app/site_links.dart` maps each to an
  app screen; pages without one open the app's home).
- The spinning circle is replaced everywhere by the Loay mark drawn in parts
  (`lib/core/design/brand_loader.dart`): the smile draws itself, the plus
  turns, the minus blinks. The first page assembles the whole logo, LOAY
  written out last, and keeps breathing while the session loads.

**How.** iOS: Associated Domains (`applinks:loaymotawie.com`, www) in
Runner.entitlements and FlutterDeepLinkingEnabled. Android: an autoVerify
VIEW intent filter for those paths. Server (loay_mohamed): the two files
phones read, `/.well-known/apple-app-site-association` and
`/.well-known/assetlinks.json`, and `GET /api/v1/join/<token>`,
`POST /api/v1/student/join/<token>`. The app keeps the first route the root
and opens a link only when a student is signed in (`_takeLink` in app.dart).

**Limits.**
- A sideloaded build (xtool, free Apple ID) drops Associated Domains as it
  drops push (xtool `DeveloperServicesCapability`: associatedDomains
  isFree false), so links open the app only from App Store / TestFlight
  builds. The in-app scanner works everywhere.
- Android verifies the site only once `ANDROID_APP_SHA256` on the server
  holds the Play app-signing certificate's SHA-256 (Play Console, App
  integrity). Until then Android opens these links in the browser.
- Only the live server's restart makes the server routes live.

**Acceptance.** test/site_links_test.dart, test/brand_loader_test.dart (the
drawn mark overlaps the logo image by over 90%); server
tests/test_mobile_site_links.py (a full QR check-in through the app's
bridge, joining by link, the two files). `flutter analyze` clean, `flutter
test` passes.

**Status.** Built 2026-12-11 on `feat/website-parity`; not yet tried on a
device.
