# Parent portal data — fixes needed during App Review

Found 2026-10-31 while testing the review parent on an iPad Air 11-inch, the
device App Review uses. Sign-in works: the fixed code returns a parent
session and the portal lists the review student. Every parent route
answered 200. What is wrong is the data the routes return.

Server changes go live without a new app build, so this can be fixed while
Apple reviews build 14.

---

## Prompt for your backend developer

~~~markdown
Apple is reviewing the app now, and the review parent sign-in works —
thank you. Testing it as the reviewer would, the parent screens show wrong
data. Two fixes, please, plus your commit.

## 1. Parent routes report every maximum as 100

What the app received on 31 October, signed in as the review parent:

- `GET /api/v1/parent/students/<id>/assignments`
  - "Homework — first principles": `grade: 17`, `max_grade: 100`
  - "Homework — completing the square": `max_grade: 100`
- `GET /api/v1/parent/students/<id>/quizzes`
  - "Quiz — algebra check": `max_grade: 100`
- `GET /api/v1/parent/students/<id>/progress`: `overall_percent: 17.0`

The student route returns the same homework with `max_score: 20`, so the
student sees 17 / 20 (85%), while the parent sees 17 / 100, and an overall
17%. Real parents would get the same wrong marks.

Please:

- Return each item's real maximum in `max_grade`, for assignments and
  quizzes: the same value the student route returns as `max_score`.
- If an item has no maximum, return `null`. The app then shows "–". Never
  default to 100.
- Compute `overall_percent` from the real maxima (17 / 20 = 85% here), the
  same way the web portal's parent or teacher view does, so the three
  views agree.

## 2. Refresh the review account's dates

The seeded dates have passed, so the demo now looks neglected:
"Homework — completing the square" (due 13 October) shows Late, and
"Quiz — algebra check" (27 September) shows Overdue, for the student and the
parent alike.

Please move them forward:

- the open homework: due about 30 days from today, not submitted;
- the quiz: about 30 days from today, not taken;
- the marked homework: keep it graded, with the grade released and its
  feedback (a past due date is fine);
- the notifications: a few recent ones.

Hard constraints, because Apple is reviewing right now:

- **Do not change the student's password.** It is entered in App Store
  Connect. If re-running `seed-review-account` would generate a new one,
  update the dates directly instead.
- Keep the parent `+12025550124` linked to the review student, keep its
  fixed code unchanged, and keep both accounts usable on two devices.
- Do not delete and recreate the accounts.

Later, not now: make `seed-review-account` set every date relative to the
day it runs, so re-running it before each submission keeps the demo current.

## 3. Your two files

Yes, please commit and push `parent_otp/__init__.py` and
`tests/test_review_parent_otp.py`.

## Checks to run and send back

Replace `<code>` with the review parent's fixed code and `<student_id>`
with the review student's id.

```bash
BASE=https://loaymotawie.com/api/v1
curl -s -X POST $BASE/auth/parent/otp/request \
  -H 'Content-Type: application/json' -d '{"phone":"+12025550124"}' >/dev/null
PT=$(curl -s -X POST $BASE/auth/parent/otp/verify \
  -H 'Content-Type: application/json' \
  -d '{"phone":"+12025550124","code":"<code>"}' \
  | python3 -c 'import sys,json; print(json.load(sys.stdin)["data"]["access_token"])')

for r in assignments quizzes progress; do
  echo "== $r"
  curl -s -H "Authorization: Bearer $PT" "$BASE/parent/students/<student_id>/$r" \
    | python3 -m json.tool \
    | grep -E '"(title|status|grade|max_grade|due_date|overall_percent)"'
done
```

Expected afterwards: "Homework — first principles" shows `grade: 17`,
`max_grade: 20`; no item has `max_grade: 100` unless that really is its
maximum; `overall_percent` matches the student's view; the open homework
and the quiz have future `due_date`s and status `pending`, not `late`.

Then confirm the student account still signs in with the password in App
Store Connect.
~~~

---

## App side

The parent portal labelled an overdue quiz "Upcoming". That is fixed in the
app (commit 135837b) and ships with the next update; it is not in build 14.
After the date refresh above, the review quiz is genuinely upcoming, so
build 14 shows it correctly either way.
