# Going live — App Store and Google Play

Everything each console asks for, in the order it asks, with the value to enter.
Prepared 2026-09-12 for **Loay Motawie 1.0.5 (10)**.

**Key:** ✅ ready · ✏️ you fill in · ⛔ blocks submission until done

---

## 0. Blockers

Neither store will accept the app until these are done.

| # | What | Who | Why it blocks |
|---|---|---|---|
| 1 | Publish the privacy policy at `https://loaymotawie.com/privacy` | You and backend | Both consoles require a working URL before you can submit, and build 10 opens it from inside the app. Draft: `docs/store/PRIVACY_POLICY_DRAFT.md` |
| 2 | Account deletion: the backend route, plus a page at `https://loaymotawie.com/delete-account` | Backend | Apple 5.1.1(v): the in-app button must actually work. Google: the Data safety form needs the web URL. Prompt: `docs/mobile/BACKEND_STORE_LAUNCH.md` |
| 3 | A test account for the reviewers | You and backend | The app is login-only. Without credentials both stores reject it. See §1, and item 4 of the backend prompt. |
| 4 | Upload build **1.0.5 (10)** | Me, then you | Build 9 still says "LoayMohamed" under the icon, has no privacy policy link inside the app, targets Android 15 when Play has required Android 16 (API 36) for new apps since 31 August 2026, and declares photo and video permissions that Google restricts |
| 5 | Android upload key: create the keystore and fill in `android/key.properties` | You | Google Play refuses debug-signed builds |
| 6 | A closed test with **12 or more testers for 14 days** | You | Required for personal Play accounts before Google grants production access |
| 7 | A public support email address | You | Google shows it on the listing, and Apple needs a contact for App Review |

Recommended, not blocking:

- **Faster video start** (server side): `docs/mobile/BACKEND_VIDEO_STREAMING.md`. A slow start is not a rejection reason in itself; a video that never starts is.
- **Bundled fonts**, so a reviewer on a restricted network does not see the system font.

---

## 1. The reviewer account

Create a **new** student account used only for review:

- enrolled in a class that has lesson videos, at least one homework, one quiz and a few notifications, so every screen has content;
- not a real student — the video watermark shows the account's name and phone number;
- with a password you use nowhere else.

Enter it in App Store Connect (App Review Information) and in Play Console (App content → App access). Nowhere else: not in the listing, and not in this repository.

Keep it enrolled and working after approval. Apple reviews every update with it.

---

## 2. Apple — App Store Connect

### 2.1 Create the app — Apps → ＋ → New App

| Field | Value |
|---|---|
| Platforms | iOS |
| Name | `Loay Motawie` |
| Primary language | English (U.K.) — matches the British spelling in the listing ✏️ |
| Bundle ID | `com.loaymohamed.app` |
| SKU | `loaymotawie-ios` (any unique string; never shown) |
| User access | Full access |

### 2.2 App Information

| Field | Value |
|---|---|
| Subtitle | `Your maths lessons & homework` ✏️ change it if your classes are not all maths |
| Category | Primary **Education**; no secondary |
| Content rights | "Does your app contain, show, or access third-party content?" → **No**, if you own every lesson ✏️ |
| Age rating | See §2.3 |

### 2.3 Age rating questionnaire

Answer **None** or **No** to every content question: violence, sexual content, profanity, horror, alcohol and drugs, gambling, contests, medical information. For the capability questions:

| Question | Answer | Why |
|---|---|---|
| Unrestricted web access | No | The in-app player only opens an allowlist of video hosts |
| User-generated content | No | Homework goes privately to the teacher; nothing is shown to other users |
| Messaging or chat | No | — |
| Advertising | No | — |

Expected rating: **4+**.

### 2.4 Pricing and Availability

| Field | Value |
|---|---|
| Price | Free |
| Availability | ✏️ All countries, or only the ones you teach in |

### 2.5 App Privacy

- **Privacy Policy URL:** `https://loaymotawie.com/privacy` ⛔
- **Data types:** exactly as in `docs/store/PRIVACY_ANSWERS.md`, Apple section — tracking **No**; ten data types, all linked to the user, none used for tracking.

### 2.6 The version page — iOS App 1.0.5

| Field | Value |
|---|---|
| iPhone screenshots (6.9") | `store_assets/app-store/iphone-6.9/` — 1320 × 2868 |
| iPad screenshots (13") | `store_assets/app-store/ipad-13/` — 2064 × 2752 |
| Promotional text | From `docs/store/STORE_LISTING.md` ✅ |
| Description | From `docs/store/STORE_LISTING.md` ✅ |
| Keywords | `edexcel,igcse,maths,math,as level,a level,o level,homework,quiz,lessons,revision,calculus,algebra` ✅ |
| Support URL | `https://loaymotawie.com/contact` ✅ |
| Marketing URL | `https://loaymotawie.com` ✅ |
| Version | `1.0.5` |
| Copyright | `2026 <your legal name or company>` ✏️ |
| Build | **1.0.5 (10)** ⛔ |

Apple derives the smaller iPhone and iPad sizes from these two sets. Upload in the numbered order: the first two or three are what people see in search results.

### 2.7 App Review Information

| Field | Value |
|---|---|
| Sign-in required | Yes |
| User name and password | The reviewer account from §1 ✏️ |
| Contact first name, last name, phone, email | ✏️ Someone who can answer during review |
| Notes | The text in §4 |

### 2.8 Version release

Choose **Manually release this version**, so an approval cannot go live before you are ready.

### 2.9 Export compliance

Already answered inside the build (`ITSAppUsesNonExemptEncryption = false`), so App Store Connect does not ask.

### 2.10 Submit

Add for Review → Submit to App Review. Review usually takes one to two days, and the app is tested on an iPhone **and** an iPad.

---

## 3. Google Play Console

### 3.1 Create app

| Field | Value |
|---|---|
| App name | `Loay Motawie` |
| Default language | English (United Kingdom) – en-GB ✏️ |
| App or game | App |
| Free or paid | Free. This cannot be changed to paid later. |
| Declarations | Tick Developer Program Policies and US export laws |

### 3.2 App content — Policy and programmes → App content

Everything here must be complete before **any** release, including the closed test.

| Section | Answer |
|---|---|
| Privacy policy | `https://loaymotawie.com/privacy` ⛔ |
| App access | **All or some functionality is restricted.** Add one set of instructions named "Student account" with the reviewer's email or phone and password from §1 ✏️ |
| Ads | **No**, my app does not contain ads |
| Content rating | See §3.3 |
| Target audience | **13–15, 16–17 and 18 and over.** Do not select under 13: that brings in the Families policy, which puts extra rules on every SDK, OneSignal included |
| News app | No |
| Data safety | As in `docs/store/PRIVACY_ANSWERS.md`, Google section. Deletion URL `https://loaymotawie.com/delete-account` ⛔ |
| Government app | No |
| Financial features | My app doesn't provide any financial features |
| Health apps | No |
| Advertising ID | **No.** The build does not declare the `AD_ID` permission — checked in the compiled app |
| Photo and video permissions | Not required from 1.0.5 (10), which declares none. Build 9 did, through a library |

### 3.3 Content rating — the IARC questionnaire

| Question | Answer |
|---|---|
| Email for rating certificates | ✏️ |
| Category | Reference, News, or Educational |
| Violence, sexuality, language, controlled substances, crude humour, gambling | No, to every question |
| Can users interact or exchange content? | **No.** Homework goes privately to the teacher; there is no chat, messaging or public profile |
| Shares the user's location | No |
| Digital purchases | No |

Expected rating: Everyone, PEGI 3, USK 0.

### 3.4 Main store listing — Grow → Store presence → Main store listing

| Field | Value |
|---|---|
| App name | `Loay Motawie` (12 of 30) ✅ |
| Short description | `Class videos, homework, quizzes and progress for Loay Motawie's students.` (73 of 80) ✅ |
| Full description | From `docs/store/STORE_LISTING.md` ✅ |
| App icon | `store_assets/google-play/icon-512x512.png` — 512 × 512 ✅ |
| Feature graphic | `store_assets/google-play/feature-graphic-1024x500.png` — 1024 × 500 ✅ |
| Phone screenshots | `store_assets/google-play/phone/` — 1080 × 1920 |
| 7- and 10-inch tablet screenshots | `store_assets/google-play/tablet/` — optional |
| App category | Education |
| Tags | ✏️ Up to five, e.g. Education, Learning, Study, Homework |
| Email address | ✏️ Public support address ⛔ |
| Website | `https://loaymotawie.com` |

### 3.5 Release — the personal-account path

Production stays locked until a closed test has run.

1. **Create the upload key.** Do it once, and back up the file and its password somewhere safe. If the key is ever lost, Play can reset it, but only through a support request that takes days.

   ```bash
   keytool -genkeypair -v -keystore ~/loay-upload.jks -storetype PKCS12 -keyalg RSA -keysize 2048 -validity 10000 -alias upload -dname "CN=Loay Motawie"
   ```

   This Mac has no system Java, so use Android Studio's copy in place of `keytool`: `"/Volumes/Crucial X9/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool"`. It asks for one password (at least 6 characters), which protects both the keystore and the key.

   Copy `android/key.properties.example` to `android/key.properties` and fill it in, with the full path in `storeFile` (Gradle does not expand `~`). It is gitignored.
2. **I build the bundle**: `flutter build appbundle --release -t lib/main_prod.dart` → `build/app/outputs/bundle/release/app-release.aab`.
3. **Testing → Closed testing → Create track.** Upload the `.aab`. When asked about signing, accept **Play App Signing**: Google keeps the app signing key, you keep the upload key.
4. **Testers.** Add at least 12 Google accounts, as an email list or a Google Group. Send them the opt-in link; each must accept, then install from Play. Aim for 15 to 20, so a few dropping out does not break the count.
5. **Wait 14 days.** The testers must stay opted in for 14 continuous days.
6. **Dashboard → Apply for production.** Google asks how the test went; answer plainly.
7. **Production → Create new release** with the same build. New apps can take several days to review.

Release notes for every track:

```
<en-GB>
First release: lesson videos, homework, quizzes and progress in one place.
</en-GB>
```

---

## 4. Notes for the reviewers

Paste into App Store Connect → App Review Information → Notes. The two
sign-in fields above the notes hold the **student** account; the parent
account goes only here.

```
This submission uses build 1.0.5 (14). It replaces build 13, reviewed on
3 October.

What changed since that review (guideline 2.1(a)):
- On the parent code screen, the empty code box showed six placeholder dots
  that looked like a code already entered, and Verify & Continue did
  nothing while the box was empty. The box now reads "6-digit code", and
  Verify with fewer than six digits says "Enter the 6-digit code."

STUDENT ACCOUNT
Student tab, then Email, with the user name and password in the fields
above.

PARENT ACCOUNT
Parent tab. Choose country code +1 (United States) and enter
202 555 0124, or paste +1 202 555 0124. Tap Send Verification Code.
No message is sent. On the next screen, type the code XXXXXX into the
box, then tap Verify & Continue.

Both accounts can be signed in on two devices at the same time.

Where things are:
- Lesson videos: Subjects, open a subject, Videos.
- Homework and quizzes: the Tasks tab.
- Account deletion: Profile, Delete account (confirms with the password).
- Privacy policy: the link under Sign in, and Profile, Privacy policy.

About the video player:
- A watermark with the student's name, phone number and account ID is
  drawn over lessons to discourage copying. It is intentional.
- If screen recording or mirroring starts, playback pauses behind a
  notice, to protect the teacher's lessons. The app is not malfunctioning.

The app has no in-app purchases. Enrolment and payment are handled by the
school outside the app.
```

✏️ Replace `XXXXXX` with the six digits from your backend developer, in
both places. A blank placeholder reached Apple once, and the review failed
on it.
✏️ Check the payment paragraph is true before pasting it.

The app always sends the number in full international form
(`+12025550124`), whether it is typed under the +1 picker or pasted;
checked in the request log on 2026-10-02.

### Reply in Resolution Center

```
Thank you for the report.

Guideline 2.1(a) - We reproduced this on an iPad Air 11-inch. The code box
showed six placeholder dots, which looked like a code already entered, and
tapping Verify & Continue while the box was empty did nothing. Build
1.0.5 (14) labels the box "6-digit code", and if Verify & Continue is
tapped before six digits are entered it says "Enter the 6-digit code." and
places the cursor in the box.

To sign in as the parent: Parent tab, country code +1, number
202 555 0124, tap Send Verification Code, then type the code XXXXXX into
the box and tap Verify & Continue. No SMS is sent; the code is fixed for
this number.

We have resubmitted with build 1.0.5 (14).
```

---

### Business model (guideline 2.1(b))

Apple asked on 6 December 2026 how the app relates to paid content. Facts,
as confirmed by the owner: students pay tuition for Loay Motawie's classes,
in person or in live sessions, directly to the teacher outside the app; the
app's materials come with that enrollment and are not sold separately.
Reply in Resolution Center; no new build is needed.

```
Thank you for your questions.

Loay Motawie is a mathematics teacher who teaches classes in person and in
live sessions. This app is a free companion for the students in his classes
and for their parents. The app sells nothing: it has no In-App Purchase, no
prices, no payment screens and no links to buy anything. Its only link to
our website is the privacy policy.

1. Who are the users of the paid content or services?
Students enrolled in Loay Motawie's classes, and their parents. Parents
sign in only to follow their child's progress.

2. Where can users purchase the content or services?
Nothing can be purchased in the app or on our website. Students pay tuition
for the classes directly to the teacher, outside the app (for example in
cash or by bank transfer), when they join a class.

3. What previously purchased content can a user access in the app?
No content is sold on its own. The tuition pays for the classes, which take
place outside the app; the app does not host live classes. As part of their
class, enrolled students use the app to watch the lesson videos for that
class, see and hand in homework, take quizzes, and see their marks, the
teacher's feedback and notifications. Parents see their child's homework,
quizzes, progress and attendance.

4. What paid content or features are unlocked without In-App Purchase?
Nothing is unlocked by a purchase in the app. Access is given by the
teacher: when a student joins one of his classes, the teacher adds the
student to that class, and the class materials appear in the app. A student
who creates an account in the app sees no class content until the teacher
adds them. There is no paid upgrade, subscription or premium content, and
the class materials are not sold separately.
```

## 5. Assets in this repository

Every image is generated by `tools/store_screenshots.py` from simulator
captures. Re-run it after retaking any capture.

| Folder or file | Where it goes | Files | Size |
|---|---|---|---|
| `store_assets/app-store/iphone-6.9/` | App Store → iPhone 6.9" Display (required) | 6 | 1320 × 2868 |
| `store_assets/app-store/iphone-6.3/` | App Store → iPhone 6.3" Display (optional) | 6 | 1206 × 2622 |
| `store_assets/app-store/ipad-13/` | App Store → iPad 13" Display (required while iPad is supported) | 6 | 2064 × 2752 |
| `store_assets/google-play/phone/` | Play → Phone screenshots | 6 | 1080 × 1920 |
| `store_assets/google-play/tablet/` | Play → 7-inch **and** 10-inch tablet screenshots | 6 | 2064 × 2664 |
| `store_assets/google-play/icon-512x512.png` | Play → App icon | 1 | 512 × 512 |
| `store_assets/google-play/feature-graphic-1024x500.png` | Play → Feature graphic | 1 | 1024 × 500 |

The six screens, in upload order:

1. Home
2. Lesson videos, grouped by topic
3. Homework and quizzes
4. Notifications
5. A marked homework, with score and feedback
6. Home in dark mode

Notes:

- The 6.9" iPhone set is the 6.3" capture scaled up by 9.45%. The two screens
  have the same shape to within 0.07%, so nothing is stretched. It was needed
  because the Mac's disk was too full to install the app on a 6.9" simulator.
- Every image is RGB with no transparency, which Google Play requires.
- The iOS status bar and home indicator are cropped out of the Play images, so
  no iOS system UI appears on the Android listing.
- The Profile screen is left out on purpose: it shows the account's email and
  phone numbers.
- These were captured from a build that predates four small fixes going into
  1.0.5 (10). Screen 2 will number lessons from #1 within each group and show
  a white status bar over the class header; screen 5 will show the due date
  instead of "Overdue · 14 days". Retake 2 and 5 after installing build 10 if
  you want the screenshots to match it exactly. The others are unaffected.

