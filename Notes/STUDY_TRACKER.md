# Study Tracker — Metrics & Retention Guide

A product reference covering **what to track** in a study tracker, **what to leave out**, and **how to make daily use effortless** so users stick with it past week one.

The guiding principle: only track stats that help a student answer three questions:
1. **Am I consistent?**
2. **Am I spending time on the right subjects?**
3. **Is my studying actually working?**

---

## 1. Stats to Track

### Core MVP (Day 1)

| Stat | What it tracks | Why it matters |
| --- | --- | --- |
| **Study time (duration)** | Per session, daily total, weekly total, split by subject/course (optional topic/tag) | Baseline measure of effort and balance across subjects |
| **Goal vs. actual** | Daily and weekly target hours vs. completed time | Gives an instant, concrete signal (*"45m left today"*) |
| **Consistency & streaks** | Active study days, current/longest streak, scheduled off-days excluded | Rewards showing up without penalizing planned rest days |
| **Task / session completion** | Planned vs. completed study items (chapters, problem sets, lectures) and completion rate | Links raw hours to tangible output |
| **Exam / deadline pace** | Days left until exam + required daily pace (e.g., *12h left ÷ 4 days = 3h/day*) | Turns a stressful date into an actionable daily plan |

### Level 2 Differentiators (Higher Signal)

These directly improve study outcomes once core tracking feels effortless:

| Stat | What it tracks | Why it matters |
| --- | --- | --- |
| **Active vs. passive split** | Sessions tagged as *Practice / Active Recall / Mock Test* vs. *Reading / Video / Notes* | 4h of rereading ≠ 4h of practice problems; exposes low-yield study habits |
| **Focus quality** | 1-tap post-session rating (*Focused / Okay / Distracted*), pause/interruption count, or completed Pomodoro rounds | Separates deep work from distracted screen time |
| **Time-of-day & weekday patterns** | Lightweight heatmap of when the user actually focuses best | Helps schedule harder subjects during peak hours |
| **Last studied / neglect alert** | Days since each subject or topic was last reviewed | Flags forgotten subjects before exams sneak up |
| **Topic confidence & test scores** | Red / Yellow / Green (or 1–5) confidence per topic + quiz/mock scores over time | Measures *mastery*, not just seat time |
| **Planned vs. actual delta** | Difference between estimated and actual duration per subject | Helps students calibrate planning (*"Math usually takes 40% longer than estimated"*) |

### Stats to Avoid (By Default)

- **Heavy mandatory logs per session** — mood essays, energy sliders, exact page numbers, or multi-tag forms before/after every session destroy daily retention.
- **Accumulating "missed hours debt"** — showing *"-9.5 hours owed"* triggers guilt and causes users to abandon the app after one bad week.
- **Raw-hours leaderboards** — incentivizes leaving timers running and demotivates beginners or part-time learners.

---

## 2. Making It Effortless (Adoption & Retention)

The two biggest reasons study trackers fail after week one are **logging friction** and **guilt after a missed day**.

### Start in One Tap (< 3 Seconds)
- **No pre-session forms:** Put quick timer presets (`25m`, `50m`, `Stopwatch`) and subject pills directly on the home screen.
- **"Continue last session":** Repeat the previous subject and duration in a single tap.
- **Live timer + retroactive quick-add:** Users *will* forget to start the timer. Provide frictionless `+15m`, `+30m`, `+1h` manual logging.
- **Non-blocking end-of-session check-in:** Auto-save when a timer finishes; offer a dismissible 1-tap focus rating and optional note.

### Instant Onboarding
- **Skip full timetable setup:** Ask only for *1–3 subjects + a daily goal* (optional exam date) and land straight on the dashboard/timer.
- **Starter templates:** Provide presets such as *College Semester*, *Exam Prep*, *Self-Study / Coding*, and *Language Learning*.
- **Local-first, no forced login:** Let users start immediately; introduce account sync or backup only after they have data worth keeping.

### Cut Friction Outside the App
- **Actionable reminders:** Send *"Start 25m Physics now?"* with an action that launches directly into a running timer — not generic *"Time to study!"* alerts.
- **Widgets & lock-screen controls:** Expose start/pause timer, today's progress ring, and quick-log directly from the home or lock screen.

### Design for Forgiveness
- **Minimum Viable Day goal:** Separate a streak-preserving floor (e.g., 15–20 min) from the full daily goal (e.g., 3h) so exhausted days still count as a win.
- **Scheduled off-days & streak freezes:** Protect streaks during planned rest days, travel, or illness.
- **Zero-guilt comeback flow:** After 3+ missed days, avoid showing a wall of red missed boxes — offer a clean restart (*"Ready to jump back in? Try a quick 15m session."*).

### Make Stats Immediately Rewarding
- **One clear daily view:** A daily progress ring + subject split bar beats a cluttered dashboard of 10 charts.
- **Actionable weekly digest:** Surface one plain-language insight instead of raw tables (e.g., *"You studied 6h 20m (+35% vs. last week). Chemistry hasn't been reviewed in 5 days."*).
- **Reward consistency, not cramming:** Tie streaks, gems, or unlockables to showing up and finishing sessions rather than marathon study hours.
- **Lightweight accountability:** Optional shareable session/weekly summary cards or silent "study together" rooms beat competitive rankings.

---

## 3. Mapping to Forge

Forge already has several of the hardest retention pieces in place (see [README.md](file:///s:/Web%20Projects/Forge/README.md)):
- **Local-first persistence** via `src/utils/storage.js` (MMKV on native, `localStorage` on web) — no login friction.
- **Scheduled off-days** (`activeWeekdays` in [habitStore.js](file:///s:/Web%20Projects/Forge/src/context/habitStore.js)) — rest days don't break streaks.
- **Streak Freeze system** (`STREAK_FREEZE_GEM_COST = 5`) — built-in forgiveness mechanic.
- **7-day milestone gem rewards** (`STREAK_REWARD_WEEK_LENGTH = 7`) — rewards consistency over cramming.
- **Separate task list ("Ingots")** via [ingotStore.js](file:///s:/Web%20Projects/Forge/src/context/ingotStore.js) / [ingotlist.jsx](file:///s:/Web%20Projects/Forge/src/pages/ingotlist.jsx) — natural foundation for study tasks.

### Recommended Next Steps for a Study Mode
1. **Add a session timer + retroactive quick-log** tied to subjects (either a dedicated `sessions` store or attached to existing habits).
2. **Optionally link Ingots to a subject and due/exam date** to power exam pace and task completion stats.
3. **Add a Minimum Viable Day threshold + 1-tap post-session focus rating** (dismissible, auto-saving).
4. **Upgrade reminders** ([notifications.js](file:///s:/Web%20Projects/Forge/src/utils/notifications.js)) so tapping a notification starts or opens the right subject session directly.
5. **Add a compact weekly summary card** highlighting total time, subject balance, and the most neglected subject.

---

## 4. Quick Checklist

- [ ] Track duration by subject + daily/weekly goal vs. actual
- [ ] Track streaks with scheduled off-days and freeze protection
- [ ] Track exam countdown + required daily pace
- [ ] Start a session in 1 tap (presets + "Continue last session")
- [ ] Support retroactive quick-log (`+15m`, `+30m`, `+1h`)
- [ ] Keep onboarding to 1–3 subjects + daily goal (no forced account)
- [ ] Add Minimum Viable Day + zero-guilt comeback state
- [ ] Add Level 2 stats gradually (active/passive split, focus rating, neglect alerts, confidence/scores)
