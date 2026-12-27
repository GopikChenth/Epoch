# Forge 2.0 — Project & Dependency Tracker Specification

Specification for extending Forge 2.0's `Projects` module ([ARCHITECTURE_UPGRADE.md](ARCHITECTURE_UPGRADE.md)) into a **cross-project GitHub portfolio tracker** with **component-level dependency, binary, and runtime drift monitoring**.

---

## 1. Problem Statement

Managing many GitHub repositories creates two distinct blind spots that standard task lists and lockfile bots fail to solve:

1. **Portfolio blindness**: Across a dozen repos, it is hard to tell which projects are actively moving, which have silently stalled, what milestone is blocked, and what needs attention *today*.
2. **Non-lockfile / runtime dependency breaks**: Bots like Dependabot and Renovate only watch declared package manifests (`package.json`, `pubspec.yaml`, `build.gradle`). They miss **transitive, binary, and runtime changes**:
   - **Concrete example — bifurcated mobile server app**: A mobile app maintains and runs servers using binaries taken from an upstream launcher (e.g., Powermatch launcher) because mobile lacks a native Java runtime. When newer upstream server releases jump from **Java 17 → Java 25**, the app needs updated Java 25 runtime binaries — yet there is no notification telling you *when* the jump happened, *which* part of the app breaks, or *when* to pull and rebuild the new server binaries.
   - **Dogfood example — Forge itself**: Forge v1 ([README.md](../README.md), [package.json](../package.json)) depends on JDK 17, Node.js 18+, Android SDK, Expo `~54.0.31`, and React Native `0.81.5`. Tracking those pins alongside Forge's milestones tests the model on a real repo.

**Goal**: Answer two questions reliably with minimal manual upkeep:
- *How are all my projects progressing?*
- *What upstream update broke (or is about to break) which part of my app, and what do I need to do?*

---

## 2. Metrics & Stats to Track

Organize tracked metrics into **4 tiers** so day-to-day views remain uncluttered while power details are available when needed.

### Tier 1 — Portfolio & Cross-Project Progress
| Metric | Purpose | Type / Values |
|---|---|---|
| Lifecycle status | Keep dormant or shipped repos out of active queues | `active` \| `maintenance` \| `paused` \| `shipped` \| `archived` |
| Milestone / task progress | Real completion ratio across projects | `%` (weighted by milestone or raw task count) |
| Next milestone & blocker | Single-line summary of what gates the next release | Milestone title + optional blocker note |
| Last commit / release age | Catch silently stalled repos still marked `active` | Timestamp + `days_idle` |
| Repo health pulse | At-a-glance maintenance load | Open issues, open PRs, latest release tag/date, CI pass/fail |
| Version target | Compare shipped vs. planned release | `current_version`, `next_version`, `due_date` |
| Weekly momentum | Connect effort to Forge's Anvil/Study loop | Tasks closed & focus time logged (7d / 30d) |

### Tier 2 — Dependency, Binary & Runtime Health
Tracked **per app component** (not flatly per project) so blast radius is explicit.

| Metric | Purpose | Example |
|---|---|---|
| Dependency kind | Handle non-lockfile dependencies natively | `manifest` \| `binary` \| `fork` \| `submodule` \| `runtime` \| `target` |
| Pinned version | What your app currently ships/uses | `Java 17` / `v1.4.2` |
| Upstream latest | Latest release or tag on the upstream source | `Powermatch Launcher vX.Y` (bundles Java 25) |
| Required by target | Minimum version demanded by downstream target | `Java 25` (required by latest server release) |
| Drift severity | Prioritize real risk over patch noise | `none` \| `patch` \| `minor` \| `major` \| `runtime-jump` \| `eol` |
| Compatibility status | Current runtime/build state | `compatible` \| `update-available` \| `breaking-pending` \| `broken` |
| Affected components | Blast radius inside the app | `Bundled Runtime Binaries`, `Server Runner` (UI unaffected) |
| Manual rebuild flag | Distinguish binary swaps from package bumps | `requires_manual_rebuild` (`bool`) |
| Fork / submodule lag | Track non-semver upstream drift | `commits_behind`, last upstream commit/release age |
| EOL / deprecation date | Catch aging runtimes & frameworks early | Java 17/21/25, Node LTS, Android SDK, Expo SDK |

### Tier 3 — Alerts, Triage & Sync Health
| Metric | Purpose | Values |
|---|---|---|
| Watch mode | Control signal-to-noise per dependency | `muted` \| `breaking-only` \| `major-and-keywords` \| `all-releases` |
| Watch keywords | Catch runtime shifts mentioned in release notes | e.g., `"Java 25"`, `"JDK"`, `"runtime"`, `"breaking"`, `"ABI"`, `"drop support"` |
| Triage queue counts | Track unreviewed vs. deferred upstream changes | `unread`, `snoozed` (with `snoozed_until_utc`), `converted_to_task`, `dismissed` |
| Upgrade runbook progress | Track repeatable manual upgrade steps | Markdown checklist spawned as Ingot/tasks |
| Sync health | Trustworthiness of displayed state | `last_checked_utc`, offline cache age, API rate-limit remaining, auth state |

### Tier 4 — Optional Shipped-App Metrics (Hidden by Default)
Off by default to keep personal tracking lean; enable per public project only:
- Release download counts
- Crash / critical bug issue rate
- Active user version split

---

## 3. Component & Blast-Radius Model

Instead of `Project → Dependencies`, model **`Project → Components → Dependencies`** plus **Upstream Events** that turn detected changes into actionable tasks:

```mermaid
flowchart LR
    SRV["New Server Releases"] -- "requires" --> JDK["Java 25 Runtime"]
    LCH["Powermatch Launcher (Binaries)"] -- "ships binaries for" --> JDK
    JDK -. "mismatch: pinned 17 vs required 25" .-> BIN["App: Bundled Runtime Binaries"]
    LCH -- "binary artifact" --> BIN
    BIN --> RUN["App: Mobile Server Runner"]
    RUN -- "1-tap creates checklist" --> ING["Upgrade Tasks (Ingots)"]
```

This makes the blast radius immediately legible:
- Updating the **launcher binary** impacts `Bundled Runtime Binaries` and `Server Runner` — not unrelated UI modules.
- When `required_version` (`Java 25`) diverges from `pinned_version` (`Java 17`), the edge flips to **`breaking-pending`** (`runtime-jump`) even if no lockfile changed.

---

## 4. Relational Database Schema Extension (Drift / SQLite)

Extends Section 5D (`projects`, `milestones`, `tasks`, `tags`, `task_tags`) in [ARCHITECTURE_UPGRADE.md](ARCHITECTURE_UPGRADE.md) with **4 new tables** and minimal additions to `projects`.

### Existing Table Additions (`projects`)
Add optional repo metadata columns to `projects`:
- `repo_url` (nullable TEXT) — GitHub URL
- `repo_full_name` (nullable TEXT) — `owner/repo`
- `status` — expand enum to `active` | `maintenance` | `paused` | `shipped` | `archived`
- `current_version` (nullable TEXT)
- `next_version` (nullable TEXT)
- `last_commit_utc` (nullable TEXT)
- `open_issues_count` (nullable INTEGER)
- `open_prs_count` (nullable INTEGER)
- `ci_status` (nullable TEXT: `passing` | `failing` | `unknown`)
- `last_synced_utc` (nullable TEXT)

### New Tables

#### `project_components`
Sub-parts of a project that can be impacted independently (e.g., *Mobile Client*, *Bundled Runtime Binaries*, *Server Runner*, *Build Pipeline*).
| Column | Type | Notes |
|---|---|---|
| `id` | TEXT PK | UUID / stable ID |
| `project_id` | TEXT FK → `projects.id` | Cascade delete |
| `name` | TEXT NOT NULL | Human label |
| `kind` | TEXT NOT NULL | `app` \| `server` \| `runtime-bundle` \| `library` \| `build` \| `other` |
| `sort_order` | INTEGER NOT NULL | Display ordering |
| `created_at_utc` | TEXT NOT NULL | ISO-8601 UTC |

#### `dependencies`
Shared catalog of upstream repos, runtime baselines, binary sources, or target ecosystems (reusable across multiple projects!).
| Column | Type | Notes |
|---|---|---|
| `id` | TEXT PK | UUID / stable ID |
| `name` | TEXT NOT NULL | e.g., `Java Runtime (JDK)`, `Powermatch Launcher`, `Expo SDK` |
| `kind` | TEXT NOT NULL | `manifest` \| `binary` \| `fork` \| `submodule` \| `runtime` \| `target` |
| `source_url` | TEXT NULL | GitHub repo, release page, or lifecycle URL |
| `repo_full_name` | TEXT NULL | `owner/repo` when GitHub-backed |
| `feed_url` | TEXT NULL | Atom/RSS feed URL (default: `releases.atom`) |
| `latest_version` | TEXT NULL | Latest observed tag / version |
| `latest_release_utc` | TEXT NULL | Published timestamp of latest release |
| `latest_release_notes` | TEXT NULL | Cached snippet for keyword matching & preview |
| `eol_date` | TEXT NULL | `YYYY-MM-DD` optional deprecation/EOL date |
| `watch_mode` | TEXT NOT NULL | `muted` \| `breaking-only` \| `major-and-keywords` \| `all-releases` |
| `keywords_json` | TEXT NOT NULL | JSON array, e.g. `["Java 25","JDK","breaking","ABI"]` |
| `last_checked_utc` | TEXT NULL | Last successful poll time |
| `last_check_error` | TEXT NULL | Last fetch error (offline/rate-limit) |
| `created_at_utc` | TEXT NOT NULL | ISO-8601 UTC |

#### `component_dependencies`
Links a specific project component to an upstream dependency and captures version drift + blast-radius metadata.
| Column | Type | Notes |
|---|---|---|
| `component_id` | TEXT PK, FK → `project_components.id` | Composite PK |
| `dependency_id` | TEXT PK, FK → `dependencies.id` | Composite PK |
| `pinned_version` | TEXT NULL | Version currently shipped (e.g., `17`) |
| `required_version` | TEXT NULL | Version demanded by downstream target (e.g., `25`) |
| `drift_severity` | TEXT NOT NULL | `none` \| `patch` \| `minor` \| `major` \| `runtime-jump` \| `eol` |
| `compat_status` | TEXT NOT NULL | `compatible` \| `update-available` \| `breaking-pending` \| `broken` |
| `requires_manual_rebuild` | INTEGER NOT NULL | `0` / `1` boolean |
| `commits_behind` | INTEGER NULL | Optional fork/submodule lag |
| `notes` | TEXT NULL | Why this component uses this dependency |
| `runbook_md` | TEXT NULL | Reusable upgrade checklist (markdown lines) |

#### `upstream_events`
Immutable log of detected releases, tag updates, keyword hits, and EOL warnings, plus triage state.
| Column | Type | Notes |
|---|---|---|
| `id` | TEXT PK | UUID / stable ID |
| `dependency_id` | TEXT FK → `dependencies.id` | Cascade delete |
| `external_event_key` | TEXT NOT NULL | Deduplication key (tag / release ID / Atom entry ID) |
| `version_or_tag` | TEXT NULL | e.g., `v2.1.0` or `JDK 25` |
| `title` | TEXT NOT NULL | Release or event title |
| `summary` | TEXT NULL | Short excerpt of release notes |
| `event_url` | TEXT NULL | Direct link to GitHub release / diff |
| `severity` | TEXT NOT NULL | `info` \| `minor` \| `major` \| `breaking` \| `eol` |
| `matched_keywords_json` | TEXT NOT NULL | Matched watch terms |
| `triage_status` | TEXT NOT NULL | `unread` \| `snoozed` \| `converted_to_task` \| `dismissed` |
| `snoozed_until_utc` | TEXT NULL | When a snoozed alert resurfaces |
| `linked_task_id` | TEXT NULL FK → `tasks.id` | Set when converted to Ingot/task(s) |
| `published_utc` | TEXT NULL | Upstream publish timestamp |
| `detected_utc` | TEXT NOT NULL | Local detection timestamp |

**Indexes to add**:
- `UNIQUE(dependency_id, external_event_key)` on `upstream_events` (prevents duplicate alerts on re-poll)
- `(triage_status, severity)` on `upstream_events` (fast inbox queries)
- `(dependency_id)` on `component_dependencies` (instant reverse lookup: *"what breaks if X updates?"*)
- `(project_id)` on `project_components`

---

## 5. Automatic Detection & Notification Flow

### Sync Sources (Progressive)
1. **Default — Zero-Auth GitHub Atom/RSS feeds**:
   - Poll `https://github.com/<owner>/<repo>/releases.atom` (and optionally `tags.atom` / `commits/<branch>.atom`).
   - Requires **no API token** for public repos and avoids strict REST rate limits during onboarding.
2. **Optional — GitHub REST/GraphQL API (PAT or OAuth)**:
   - Needed only for **private repos**, open issue/PR counts, CI check status, fork `commits_behind`, and reading manifest files (`package.json`, `build.gradle`, `gradle-wrapper.properties`, `pubspec.yaml`, `.java-version`, `.github/workflows/*.yml`).
3. **Rule Engine (Pure Dart Domain Module)**:
   - Compare `latest_version` vs `pinned_version` and `required_version` to compute `drift_severity`.
   - Match release title + notes against each dependency's `keywords_json` (case-insensitive substring or regex).
   - Emit `upstream_events` entries and flag affected `component_dependencies` as `update-available` or `breaking-pending`.
   - Evaluate `eol_date` thresholds (e.g., 90 days / 30 days / expired).

### Alerting Rules (Anti-Spam)
| Event Severity | Default Notification Behavior |
|---|---|
| `breaking`, `runtime-jump`, keyword match, imminent `eol` | Immediate notification + pinned at top of **Needs Attention** inbox |
| `major` | Included in weekly **Radar** digest (configurable to immediate) |
| `minor` / `patch` | Silent badge only unless user sets `all-releases` |

### Integration with Forge 2.0 OS Layer
- Reuse Forge 2.0's `SnapshotWriter` + `AlarmManager` (Android) / desktop tray notifications (Windows): include unread critical `upstream_events` count and weekly digest schedule without waking a headless Flutter engine.
- Respect offline-first design: cache last fetch results locally, show `last_checked_utc` age honestly, and degrade gracefully when offline or rate-limited.

---

## 6. Adoption & UX Playbook (Making People Actually Use It)

Most project trackers fail because **setup feels like homework** and **dashboards create alert fatigue**. Prioritize friction removal in this order:

1. **Zero-signup, local-first onboarding**: Keep Forge's offline-first posture—users try the app immediately with no account wall.
2. **"Paste GitHub Username or Repo URL" magic import**: Auto-populate repos, active vs. stale status, latest release tag, open issues, and detected manifest dependencies in seconds instead of manual forms.
3. **1-tap stack templates**: Offer starter templates (*Mobile + Embedded Runtime/Server*, *Flutter App*, *React Native / Expo*, *Forked CLI Tool*) so users only swap repo URLs and pins.
4. **One home-screen question — "Needs Attention" inbox**: Open to an actionable queue instead of 15 charts:
   - *Breaking Runtime / Dependency Alerts* (e.g., Java 17 → 25)
   - *Stale Projects* (30+ days idle)
   - *Due / Blocked Milestones & Today's Tasks*
5. **1-tap Alert → Upgrade Tasks**: Every alert shows the **affected components**, a direct link to the upstream release/diff, and a **Create Upgrade Tasks** button that expands `runbook_md` into tracked Ingot/tasks.
6. **Blast-radius visual graph**: A compact `Upstream → Runtime → Affected Component` diagram delivers an instant "aha!" moment that flat tables cannot match.
7. **Progressive disclosure**: Default cards show only **Status, Progress %, Last Activity, and Green/Amber/Red Dependency Health**. Keep keyword watchers, EOL dates, fork lag, and runbooks inside an expandable *Watcher Rules* panel.
8. **Zero lock-in & sharing**: Export/import a portable JSON file (matching Forge's `forge-export-*` pattern) so users can back up, version-control, or share a project's dependency map—plus optional copy-paste README status badges/tables.
9. **Reward maintenance inside Forge**: Triage alerts and completed upgrade milestones feed into Forge's existing **Anvil / Streak / Gem** loop, making upkeep feel rewarding instead of tedious.

---

## 7. Suggested Rollout Phases (Aligned with Forge 2.0 Phase 5)

| Phase | Scope |
|---|---|
| **MVP (Manual + High Value)** | `projects` metadata + `project_components` + `dependencies` + `component_dependencies` CRUD, Green/Amber/Red drift status, blast-radius view, manual `runbook_md` → `tasks` conversion, JSON export/import |
| **Phase 2 (Zero-Auth Auto Radar)** | GitHub Atom/RSS feed poller, `upstream_events` inbox, keyword/version watcher engine, breaking alerts + weekly Radar digest, GitHub URL/username importer, stack templates |
| **Phase 3 (Deep GitHub & Sharing)** | Optional PAT/OAuth for private repos, CI/PR/issue counts, fork `commits_behind`, manifest auto-scanner, README dependency badge/table generator, optional shipped-app metrics toggle |
