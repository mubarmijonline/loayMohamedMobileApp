# Plan: the staff side of the app (admins, assistants, teachers)

Asked 2026-12-11: "an admin side for the assistant/admin users on the app
that not necessarily have all things in the site, maybe the most frequent
ones like adding content or uploading an assignment, monitoring data,
chatting with Omar the chatbot". A plan to approve before any of it is built.

**Status 2026-12-11: postponed by the owner.** The plan (items 1-24) is
agreed but not scheduled. When it is picked up: ship it in its own update
after the student/parent one is approved, behind a server switch, with a
demo assistant limited to a demo class of test students for App Review
(never real students' data).

## How it would work

- **Same app, staff sign-in.** A third tab on the sign-in screen (Student,
  Parent, Staff). After sign-in the app opens the staff home instead of the
  student one. One app to install and update.
- **The website's own staff routes, through the bridge.** The server's
  `/api/v1/web/` (already live for students and parents) gains staff: a
  staff token reaches the admin API the website's admin portal uses, so
  every rule, scope (an assistant sees only their classes) and privilege is
  the website's. Nothing is re-implemented; the app can never do more than
  the same person can on the website.
- **Privileges decide what shows.** An assistant sees a button only if they
  hold its privilege (the Staff page ticks: "Create content", "Grade
  submissions", "Use Omar"...); the server checks again on every action.
  Opt-in privileges (AI marking, WhatsApp sending, writing schemes) stay
  opt-in.
- **Phone first.** Big targets, camera and files for uploads, the same look
  as the student app.

## Features in the first version

1. **Today** (home): who is online now, work waiting to be marked, overdue
   homework counts, today's sessions and attendance, absences parents
   reported, password-reset requests; for admins, AI spend today and any
   WhatsApp line alert.
2. **Classes**: my classes (an assistant's own, an admin's all), each with
   students, homework, exams, videos and PDFs, attendance, and its numbers.
3. **Add content**: add a lesson video (from the video library or saved
   videos), add a session PDF (from the phone's files or camera scan), put it
   in a topic, show or hide it, move it up or down.
4. **Homework and exams**: create one (title, due date, out of, the paper as
   a PDF or photos), see who handed in, open a submission, mark it by hand
   (mark and comment), publish marks, reply to comments.
5. **Attendance**: open a session and show its QR code on the phone for the
   class to scan, mark present/late/absent quickly, approve or decline
   absences parents reported.
6. **Students**: search, a student's page (courses, marks, videos watched,
   attendance, parent contact), give a parent their login, handle a
   password-reset request.
7. **Monitoring**: class watch report, exam stats (average, spread, retake
   list), homework not handed in (and missed in a row).
8. **Omar, the chatbot**: the same chat as the website (for staff with "Use
   Omar"), including its action cards that only run after Confirm.
9. **Announcements**: send a push notification to a class.
10. **Registrations**: approve students waiting from a class registration
    form.
11. **Assistant activity** (owner only, as on the website: the board is
    super-admin only). The week's board per assistant: each deadline
    (assignment upload, reports, attendance, exam grading) done, done late
    or overdue, with the classes still owed. Mark a deadline done by hand (work done off the
    website), and switch to last week. Each assistant with overdue work has
    a **Remind on WhatsApp** button: it opens WhatsApp to that assistant with
    the same reminder the missed-deadline alert to the admin number carries
    ("Hi <name>, a quick reminder - please don't forget to: - upload the
    assignment for <class> (it was due Mon 5 Oct, 11:59 PM) ... Please do it
    on the website as soon as you can. Thank you!"). The text comes from the
    server, built by the same code as the alert (`assistant_late_alerts`),
    so the two never differ; the phone just opens the wa.me link, nothing is
    sent by the website's line. No button when the assistant has no phone
    saved.
12. **Add a student to a class**: from a class, "Add student", search by
    name, email or phone among students not yet in it (grade filter), tick
    one or more, add. The website's own add route (bulk add), so its checks
    and the class's records are the same as adding on the website.
13. **Owner alerts as app notifications**: every alert the website sends to
    the admin WhatsApp number (missed assistant deadlines, password-reset
    requests, a parent saying stop, line health, a likely ban, AI credit
    running low) also arrives as a notification on the owner's phone, and
    tapping it opens the right screen (the assistant board, the request...).
    The WhatsApp alert stays as it is; this is in addition. Server: one hook
    in the alerts sender (`whatsapp/alerts.notify`) pushes the same text
    through the existing push service to the owner's registered devices
    (`/api/v1/devices/register` gains staff tokens). An alerts list in the
    app keeps the last ones.
14. **Review AI-marked papers**: per homework or exam, the marking review
    table the website uses (each student's AI mark and comments, the marked
    pages), change a mark or a comment (the page annotation moves with it,
    as on the website), approve one paper or publish the class's marks.
    Same privilege as the website ("Grade submissions"); an assistant
    without it sees the marks but no Approve or Publish. AI marking runs
    and scheme writing stay on the website.
15. **Feedback inbox**: what students and parents send through the
    Feedback form, newest first, filter open/resolved, reply and mark
    resolved (the reply reaches them as on the website). Server: the
    website answers this with a form post; a JSON twin for the app.
16. **Student account actions** on a student's page: suspend or reactivate,
    set a new password (shown once to pass on), and sign them out of every
    device. Each asks to confirm first, is written to the audit log as on
    the website, and needs the same privilege.
17. **Registration link**: share a class's registration link through the
    phone's share sheet (it opens in the app for anyone who has it), and
    open or close the class's registration form.
18. **Move a student to another class**: the website's transfer, with its
    review first (what moves across: submissions, watch progress,
    attendance), then confirm.
19. **Online sessions**: set the class's meeting link, and post it into the
    class's WhatsApp groups one group at a time as the website does, each
    group showing sent or failed. It goes through the website's WhatsApp
    line, so it only ever sends on a tap, never on a schedule or in a loop.
20. **Reports**: build a student's or a class's PDF report on the phone and
    share it from the phone's own WhatsApp or files (nothing sent from the
    website's line).
21. **Call or WhatsApp a parent**: on a student's page, tap to call the
    parent or open WhatsApp to them, from the staff member's own phone.
22. **Copy to other classes**: when adding a video or a session PDF, tick
    other classes to add it to as well (the website's copy-to-classes).
23. **A class's assistants**: add an assistant to a class or remove one
    (admins only, as on the website).
24. **Answer key and grade boundaries**: upload an exam's answer key (PDF
    or photos) and set its grade boundaries.

## Left on the website (link out from the app)

Paper builder and question bank, AI marking runs and scheme writing, WhatsApp
linking and sending, staff and privileges, storage, traffic and system pages,
topics editing, Google contacts export. They are rare, long, or need a big
screen; the app opens the website page for them.

## Milestones (once approved)

- A1 Staff sign-in and the bridge for staff (server: staff tokens and the
  admin API reachable through /api/v1/web with the website's checks; tests
  that an assistant reaches only their classes and privileges).
- A2 Today, Classes, Students (read), add a student to a class, call or
  WhatsApp a parent.
- A3 Add content (videos, PDFs), copy to other classes.
- A4 Homework and exams: create, submissions, mark by hand, publish,
  answer key and grade boundaries.
- A5 Attendance: session QR, quick marking, absence reports.
- A6 Omar chat.
- A7 Announcements, registrations, monitoring pages.
- A8 Owner alerts as notifications (server push hook, staff devices).
- A9 Review AI-marked papers: change marks, approve, publish.
- A10 Feedback inbox and student account actions, move a student.
- A12 Registration link and form, online sessions, reports, a class's
  assistants.
- A11 Assistant activity with the WhatsApp reminder button (server: the
  reminder link per assistant in the board's answer, reusing the alert's
  builder; a test that the app's text equals the alert's).

## To check before A1

- Asked 2026-12-11 (second batch): assistant activity with the WhatsApp
  reminder, and add a student to a class. Both added above (items 11, 12).
- Approved 2026-12-11 (third batch): owner alerts as notifications, review
  AI-marked papers, feedback inbox, student account actions (items 13-16).
- Approved 2026-12-11 (fourth batch): all of registration link, move a
  student, online sessions, reports, call/WhatsApp a parent, copy to other
  classes, a class's assistants, answer key and boundaries (items 17-24).
- Not taken: WhatsApp chats from the app, the traffic/AI spend card, the
  audit log.

- Whether the website's admin API routes need a CSRF token or a session
  start time (as the parent portal did) when reached through the bridge.
- Push notifications to staff (new submission, absence reported) would need
  the server to send them; today staff are told on the website and WhatsApp.
