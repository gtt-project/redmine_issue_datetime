# Threat model: redmine_issue_datetime

## 1.1 Header

- **Project**: redmine_issue_datetime, version 0.1.0 (`init.rb`), repository
  <https://github.com/gtt-project/redmine_issue_datetime>. A Redmine plugin,
  licensed GPL-3.0.
- **Version binding**: commit `a73fc0eb60db60a93b598462d4aa3e2ba46af09a` on
  `main` (2026-12-24). A report against version *N* is triaged against the
  model as it stood at *N*. Unmerged branches and open pull requests are not
  modeled.
- **Date**: 2026-12-24.
- **Authors**: draft written with AI assistance for the maintainers to review.
  No maintainer has confirmed it yet.
- **Generation metadata**:
  - Model/agent: Claude Opus 5.6 (`claude-opus-5-6`), run inside Claude Code.
  - Effort level: session default.
  - Plugins/skills: the Alpha-Omega `threat-model` plugin, version 1.2.1 at
    commit `192fd60cd0afe8851128ce4c68ed68c174c11948`, with its recon, surface,
    interview (draft-first), authoring, backtest and sidecar specialists; the
    Geolonia question-bank extension (`threat-model-geolonia`), sections A
    (hosted service) and G (meta).
- **Reporting cross-reference**: findings against §1.11 go to the maintainers
  privately, as `SECURITY.md` describes. Findings under §1.3 and §1.12 are
  answered by citing this document.
- **Status**: draft, 2026-12. An **inferred** claim may escalate a report but
  never close it, and an **assumption** closes only what the triage policy
  permits.
- **Triage policy**: `strict`. An **assumption** behaves like an **inferred**
  claim: it escalates and never closes.
- **Provenance legend**: *(documented, source)* = stated in the named project
  document or code comment; *(maintainer, YYYY-MM)* = confirmed by a maintainer
  (none yet); *(assumption, QN)* = a conservative default that waits for the
  answer to question `QN` in §1.18; *(inferred, QN)* = still open as question
  `QN`.
- **Glossary**: a short key is at the end of this document.
- **Confidence**: 84 documented / 0 maintainer / 0 inferred / 29 assumption.
- **Backtest note**: routed a 19-item corpus in 10 clusters over all 3 in-scope
  component families: 12 items with a real historical outcome, taken from fix
  commits of this repository, and 7 synthesized. Dispositions: 12 `VALID`, 3
  `BY-DESIGN: property-disclaimed`, 1 `OUT-OF-MODEL: trusted-input`, 1
  `KNOWN-NON-FINDING`, 2 `MODEL-GAP`. Fail-safe figure: 0 of the 12
  historically-fixed items route to a closing disposition. The `MODEL-GAP`
  items are the order of lines in a report and the results of custom field
  filters, and are left open. Of the 5 closing routes, 3 close and 2 escalate,
  because they rest on an **assumption**. The routing table is not published.
- **Sibling models**: none. `redmine_gtt_scheduler` uses this plugin and is not
  described here.

redmine_issue_datetime adds a time of day to the start and due dates of Redmine
issues. It keeps the times in its own table and mirrors the date part into
Redmine's own columns. It also adds a "Date and time" custom field format and a
small JSON API.

> **Triager quick-start.** Given an inbound finding:
>
> 1. Read the triage policy above (`strict`).
> 2. Find the sink in the §1.7 input table, or in the §1.8 output table for "downstream may assume X" findings.
> 3. Find the contract dimension in the §1.7 matrix and follow it to the claim it routes to.
> 4. Check the attacker's capability against §1.7 and §1.10, the component against §1.2 and §1.3, and any setting it needs against §1.6.
> 5. If the root cause is in a dependency, apply §1.9.
> 6. Apply the §1.17 precedence order, beginning with an exact §1.15 match, and assign exactly one disposition. If none fits, use `MODEL-GAP` and trigger §1.16.
> 7. **Before closing, check the provenance of the claim that licenses it.** Only **documented** and **maintainer** claims close a report under this policy. A disclaimer marked "absence-based" never closes a security-critical report.
>
> Record a closing route as `closed`, `provisional` or `escalated`. While this model is a draft, `escalated` is a normal outcome.

## 1.2 Scope and intended use

The plugin runs inside one Redmine process, on Redmine 6.0 or later, and needs
no other plugin *(documented, README.md, Requirements)*. People use it through
the issue form, the issue list and custom fields. Schedulers and sync clients
use its JSON API *(documented, README.md, Features)*. An issue without times
behaves exactly like stock Redmine *(documented, README.md, opening
paragraphs)*.

Roles:

- **Redmine administrator and operator**: trusted. They install the plugin,
  choose the trackers, the step and the reference time zone, and run the
  consistency tasks *(documented, README.md, Configuration)*.
- **Redmine user**: trusted only for what Redmine grants. This includes the
  anonymous user where the instance allows it *(assumption, Q1)*.
- **API client author**: an integrator who reads and writes times through the
  JSON API *(documented, README.md, REST API)*.

| Component family | Representative entry point | Touches outside the process? | In model? | Provenance |
| --- | --- | --- | --- | --- |
| `json-api` | `IssueDatetimesController`: show, update, destroy and the per-project index | database | in | *(documented, README.md, REST API)* |
| `issue-times` | the hooks on the issue form and issue page, `IssueExtension`, the optional list columns, the date filters and the "Date and time" field format | database | in | *(documented, README.md, Features)* |
| `consistency-tasks` | the rake tasks `redmine_issue_datetime:check` and `:repair` | database, standard output | in | *(documented, README.md, Consistency tasks)* |
| `redmine-core` | authentication, roles, issue visibility, workflow, journals, CSRF protection | n/a | out (see §1.3) | *(assumption, Q1)* |
| `tests-and-ci` | `test/` and `.github/` | n/a | out (see §1.3) | *(assumption, Q1)* |

## 1.3 Out of scope (explicit non-goals)

- **Not a scheduler or optimizer.** The plugin only stores and edits times
  *(documented, docs/design.md, section 2 Approach)*.
- **Not a permission system.** The plugin adds no permission of its own.
  Defects in Redmine's roles and rules belong to Redmine *(documented,
  docs/design.md, section 7 API)*.
- **Not a change to core payloads.** Redmine's own issue API keeps its format,
  and the plugin serves times from its own routes *(documented, docs/design.md,
  section 7 API)*.
- **Not a filter for the time of day.** Filtering start and due dates stays
  date-only *(documented, docs/design.md, section 6 UI)*.
- **Development files are not modeled.** This covers `test/` and `.github/`
  *(assumption, Q1)*.
- **Threats not defended against**: a hostile administrator or host, who
  already controls the database and the code, and attacks on the network
  between client and server, which the operator's TLS setup handles
  *(assumption, Q6)*.

## 1.4 Trust boundaries and data flow

The trust boundary is Redmine's own request handling. The plugin adds no
sign-in and no permission of its own. A request arrives with the identity
Redmine gives it, for the JSON API through Redmine's regular API authentication
*(documented, README.md, REST API)*. Times then go into the plugin's table, and
the date part goes into the issue *(documented, docs/design.md, section 2
Approach)*. There are only two transitions, so this document has no diagram:
from the request to a visible or editable issue, and from the shell to the
consistency tasks.

Reachability precondition per component:

- `json-api`: reachable from any HTTP request to the four routes, with whatever
  identity Redmine gives that request *(documented, README.md, REST API)*.
- `issue-times`: reachable from any request in which Redmine creates, changes,
  copies, filters or shows an issue or a custom value *(documented, README.md,
  Features)*.
- `consistency-tasks`: reachable only from a shell on the server; no request
  reaches it *(documented, README.md, Consistency tasks)*.

## 1.5 Assumptions about the environment

- **Runtime**: Redmine 6.0 or later. CI covers Redmine 6.1 on Ruby 3.4, and
  Redmine 7.0 on Ruby 3.4 and 4.0, with PostgreSQL *(documented,
  docs/design.md, section 9 Testing)*.
- **Other databases**: nothing is claimed for MySQL, SQLite or SQL Server,
  because CI does not cover them *(assumption, Q2)*.
- **Clock**: times are stored in UTC and shown in one reference zone for
  everyone *(documented, README.md, How times are shown)*.
- **Callbacks**: the mirror between times and dates works through ActiveRecord
  callbacks *(documented, README.md, Consistency tasks)*.

Side effects on the host, from reading all shipped sources of the plugin.
Redmine, Rails and the plugins named in §1.9 can do more on its behalf.

| Effect | Stance | Components | Conditions | Provenance |
| --- | --- | --- | --- | --- |
| Database writes | present | `json-api`, `issue-times`, `consistency-tasks` | rows in `issue_datetimes`, the start and due dates of the issue, and journal details; the repair task writes dates without a journal entry | *(documented, `lib/redmine_issue_datetime/drift_check.rb`, `repair!` comment)* |
| Child processes | absent | `json-api`, `issue-times`, `consistency-tasks` | the shipped Ruby starts none | *(assumption, Q3)* |
| Outbound network requests | absent | `json-api`, `issue-times`, `consistency-tasks` | the plugin only answers requests | *(assumption, Q3)* |
| Files | absent | `json-api`, `issue-times`, `consistency-tasks` | the plugin itself reads and writes no files at run time | *(assumption, Q3)* |
| Environment variables | absent | `json-api`, `issue-times`, `consistency-tasks` | the shipped Ruby reads none | *(assumption, Q3)* |
| Changes to shared classes | present | `issue-times` | one module is included into `Issue` and a second one prepended to it, one each is prepended to `IssueQuery` and `Query`, and one custom field format is registered | *(documented, `lib/redmine_issue_datetime.rb`, `setup`, `issue_extension.rb` and `datetime_format.rb`)* |

## 1.6 Build-time and configuration variants

There are no build-time switches. The settings below change behaviour. Whether
a setting is supported decides the routing, not whether it is the default.

| Knob | Default | Effect on the model | Stance | Provenance |
| --- | --- | --- | --- | --- |
| Enabled for trackers | none | issues of other trackers get no time fields | supported | *(documented, README.md, Configuration)* |
| Time input step | 15 minutes | start and due times are rounded to it; custom field values are not | supported | *(documented, README.md, Configuration)* |
| Reference time zone | application default | decides which date a time belongs to; changing it later can put stored rows out of step until the check task runs | supported | *(documented, README.md, How times are shown)* |

## 1.7 Assumptions about inputs

The table covers all four JSON routes, the issue attributes the plugin adds,
the custom field value and its filter, the settings and the two rake tasks.
Nothing else of the plugin reads outside data *(assumption, Q3)*.

| Entry point | Input operand | Attacker-controllable? | Control kind | Caller must enforce | Provenance |
| --- | --- | --- | --- | --- | --- |
| all four JSON routes | identity of the request, resolved by Redmine | yes | x-identity | none: read-needs-issue-visibility | *(documented, README.md, REST API)* |
| `GET /issues/:issue_id/datetime` | `issue_id`, digits only | yes | resource-name | none: read-needs-issue-visibility | *(documented, README.md, REST API)* |
| `PUT /issues/:issue_id/datetime` | `starts_at` and `ends_at`: a timestamp with an offset, or null | yes | data | none: explicit-offset-required | *(documented, README.md, REST API)* |
| `DELETE /issues/:issue_id/datetime` | `issue_id` | yes | resource-name | none: api-write-needs-attribute-edit | *(documented, README.md, REST API)* |
| `GET /projects/:project_id/issue_datetimes` | `project_id` and `updated_since` | yes | data, resource-name | none: read-needs-issue-visibility | *(documented, README.md, REST API)* |
| `GET /projects/:project_id/issue_datetimes` | number of rows in the answer and how often it is asked for | yes | size, rate | limit request rates in front of Redmine | *(assumption, Q8)* |
| issue form and Redmine's issue API | identity of the request, resolved by Redmine | yes | x-identity | none: time-follows-its-date | *(documented, docs/design.md, section 7 API)* |
| issue form and Redmine's issue API | `start_time`, `due_time`, `all_day` | yes | data | none: date-and-time-agree | *(documented, docs/design.md, section 4 Behavior)* |
| custom field of the format "Date and time" | the value, `YYYY-MM-DDTHH:MM` without an offset | yes | data | none: custom-value-format-checked | *(documented, README.md, Custom field format)* |
| issue list filter on a "Date and time" custom field | the filter value | yes | data | none: filter-values-are-parsed | *(documented, `lib/redmine_issue_datetime/datetime_filter_extension.rb`, `datetime_bound` comment)* |
| plugin settings | trackers, step and reference zone, saved by an administrator | no | data | run the check task after changing the zone or after writes that bypass Redmine | *(documented, README.md, How times are shown)* |
| rake tasks | the stored rows and dates; the tasks take no arguments | no | data | run the check task after changing the zone or after writes that bypass Redmine | *(documented, README.md, Consistency tasks)* |

Contract-dimension matrix, one row per dimension and in-scope component:

| Component | Dimension | Status | Conditions / boundary | Routes to | Provenance |
| --- | --- | --- | --- | --- | --- |
| json-api | numeric domain | claimed | only ISO 8601 timestamps with an explicit offset are accepted | §1.11 `explicit-offset-required` | *(documented, README.md, REST API)* |
| json-api | failure atomicity | claimed | a refused write stores nothing: the date and the time are saved together | §1.11 `date-and-time-agree` | *(documented, docs/design.md, section 4 Behavior)* |
| json-api | recursive/cyclic topology | N/A | flat JSON objects | §1.7 | *(documented, docs/design.md, section 7 API)* |
| json-api | callback execution | N/A | no caller-supplied code | §1.7 | *(documented, docs/design.md, section 7 API)* |
| json-api | serialization/reconstruction | N/A | no serialized state beyond ISO 8601 timestamps | §1.7 | *(documented, docs/design.md, section 7 API)* |
| json-api | reference lifecycle | N/A | no handles; every request loads the issue again | §1.7 | *(documented, docs/design.md, section 7 API)* |
| json-api | concurrency/reentrancy | disclaimed | a write takes no version number, so a later write wins; of two overlapping writes one can fail | §1.12 `write-conflict-detection` | *(assumption, Q9)* |
| json-api | resource complexity | disclaimed | the project list has no paging and no limit | §1.12 `bulk-response-limit` | *(assumption, Q8)* |
| json-api | x-authorization | claimed | a write through these routes needs the right to edit issue attributes, and each time follows the rules of its date | §1.11 `api-write-needs-attribute-edit` | *(documented, README.md, REST API)* |
| issue-times | numeric domain | claimed | start and due times are rounded to the step and stay on the same day | §1.11 `date-and-time-agree` | *(documented, `lib/redmine_issue_datetime.rb`, `snap_to_step` comment)* |
| issue-times | failure atomicity | claimed | the row is written in the same save as the issue | §1.11 `date-and-time-agree` | *(documented, docs/design.md, section 4 Behavior)* |
| issue-times | recursive/cyclic topology | disclaimed | a parent issue does not collect the times of its children | §1.12 `parent-time-rollup` | *(documented, docs/design.md, section 4 Behavior)* |
| issue-times | callback execution | N/A | no caller-supplied code | §1.7 | *(documented, docs/design.md, section 4 Behavior)* |
| issue-times | serialization/reconstruction | claimed | a custom value must match the one stored format | §1.11 `custom-value-format-checked` | *(documented, README.md, Custom field format)* |
| issue-times | reference lifecycle | N/A | the row belongs to one issue and is removed with it | §1.7 | *(documented, `lib/redmine_issue_datetime/issue_extension.rb`, `dependent: :destroy`)* |
| issue-times | concurrency/reentrancy | claimed | a change to only a time also raises the version that Redmine checks on save | §1.11 `time-changes-are-noticed` | *(documented, docs/design.md, section 4 Behavior)* |
| issue-times | resource complexity | N/A | one row per issue; the list columns are loaded in one extra query | §1.7 | *(documented, `lib/redmine_issue_datetime/issue_query_extension.rb`, module comment)* |
| issue-times | x-authorization | claimed | a time can be changed only where the user may change its date | §1.11 `time-follows-its-date` | *(documented, docs/design.md, section 7 API)* |
| consistency-tasks | numeric domain | N/A | no numeric input | §1.7 | *(documented, README.md, Consistency tasks)* |
| consistency-tasks | failure atomicity | disclaimed | repair writes issue by issue; an interrupted run is simply run again | §1.12 `repair-as-one-transaction` | *(assumption, Q9)* |
| consistency-tasks | recursive/cyclic topology | N/A | flat rows | §1.7 | *(documented, docs/design.md, section 8 Compatibility and risks)* |
| consistency-tasks | callback execution | N/A | no caller-supplied code | §1.7 | *(documented, README.md, Consistency tasks)* |
| consistency-tasks | serialization/reconstruction | N/A | no serialized input | §1.7 | *(documented, README.md, Consistency tasks)* |
| consistency-tasks | reference lifecycle | N/A | a row without an issue is skipped | §1.7 | *(documented, `lib/redmine_issue_datetime/drift_check.rb`, `findings` comment)* |
| consistency-tasks | concurrency/reentrancy | disclaimed | repair takes no lock against users who edit at the same time | §1.12 `write-conflict-detection` | *(assumption, Q9)* |
| consistency-tasks | resource complexity | N/A | the scan reads 500 rows at a time | §1.7 | *(documented, `lib/redmine_issue_datetime/drift_check.rb`, `findings` comment)* |

## 1.8 Assumptions and guarantees about outputs

The plugin returns timestamps, dates and ids. It returns no free text
*(documented, `app/controllers/issue_datetimes_controller.rb`,
`record_payload`)*.

| Output channel | Component | Taint | Downstream must not assume | Provenance |
| --- | --- | --- | --- | --- |
| JSON answers | `json-api` | ids, dates and timestamps as stored; error texts contain only parameter names, fixed messages and Redmine's validation messages | that the project list reports cleared times: a row disappears when both times are cleared | *(documented, README.md, REST API)* |
| Times on the issue page, in the list and in the history | `issue-times` | times of day in the reference zone, rendered by Rails or Redmine | that a time is shown in the viewer's own time zone | *(documented, README.md, How times are shown)* |
| Task output | `consistency-tasks` | issue ids, dates and timestamps of rows that disagree | that a repaired date is recorded in the issue history | *(documented, `lib/redmine_issue_datetime/drift_check.rb`, `repair!` comment)* |

## 1.9 Assumptions about dependencies

The plugin needs no other plugin *(documented, README.md, Requirements)*. It
has no gems of its own and no vendored code *(assumption, Q3)*.

| Dependency | Relied on for | Violation triaged | Provenance |
| --- | --- | --- | --- |
| Redmine core | authentication, issue visibility, the right to edit an issue, workflow, journals and CSRF protection | upstream (`OUT-OF-MODEL: dependency-contract`) | *(assumption, Q1)* |
| Rails and the database | bound query parameters, escaping in views, transactions and the foreign key to the issue | upstream (`OUT-OF-MODEL: dependency-contract`) | *(assumption, Q3)* |

A dependency that fails its own contract while the plugin uses it correctly is
forwarded upstream. The plugin using a dependency wrongly is in-model.

## 1.10 Adversary model

The list assumes one Redmine instance run by one operator.

| Actor | In scope? | Capabilities held | Capabilities excluded | Goals | Provenance |
| --- | --- | --- | --- | --- | --- |
| Anonymous or signed-in user without access to a project | **yes** | send any request to any route | cannot see the project's issues in Redmine | read times of issues they may not see | *(documented, README.md, REST API)* |
| User who can see an issue but not edit it | **yes** | read its times; add notes where the role allows it | cannot edit issue attributes in Redmine | change dates or times through any route | *(documented, README.md, REST API)* |
| User who can edit issues | **yes** | set any time on issues they may edit; send malformed values | cannot change dates that the workflow makes read-only; cannot change settings or roles | change times whose dates are read-only; store inconsistent data; slow the server down | *(assumption, Q6)* |
| Administrator, operator or anyone with a shell on the server | no | control settings, code and database | none (has already won) | n/a | *(assumption, Q6)* |

## 1.11 Security properties the project provides

Each property names what a violation looks like, how serious it is, and what
turns it off.

- **`read-needs-issue-visibility`** (`json-api`): The JSON API returns times
  only for issues the user may see in Redmine, one by one and in the project
  list (`app/controllers/issue_datetimes_controller.rb:67`,
  `app/controllers/issue_datetimes_controller.rb:50`). *Violation symptom*:
  `info-leak`. *Tier*: security-critical. *Voided by*: nothing in the plugin's
  settings. *(documented, README.md, REST API)*
- **`api-write-needs-attribute-edit`** (`json-api`): A write through the JSON
  API needs Redmine's permission to edit issue attributes. A user who may only
  add notes is refused (`app/controllers/issue_datetimes_controller.rb:76`).
  *Violation symptom*: `x-auth-bypass`. *Tier*: security-critical. *Voided by*:
  nothing in the plugin's settings. *(documented, README.md, REST API)*
- **`time-follows-its-date`** (`json-api`, `issue-times`): In the endpoint, the
  issue form and Redmine's own issue API, a user can change a time only where
  they may change its date. Users who may only add notes, dates that the
  workflow makes read-only, disabled date fields and parent dates derived from
  subtasks are covered. When a date itself changes, its time moves along, and a
  due time that no longer fits can be dropped
  (`lib/redmine_issue_datetime/issue_extension.rb:49`). *Violation symptom*:
  `x-auth-bypass`. *Tier*: security-critical. *Voided by*: nothing in the
  plugin's settings. *(documented, docs/design.md, section 7 API)*
- **`filter-values-are-parsed`** (`issue-times`): A filter value on a "Date and
  time" custom field never reaches the database query as unquoted text. Date
  operators use a parsed date or time, relative ones a number, and any other
  operator goes through Redmine's own quoting. *Violation symptom*:
  `x-sql-injection`. *Tier*: security-critical. *Voided by*: nothing in the
  plugin's settings. *(documented,
  `lib/redmine_issue_datetime/datetime_filter_extension.rb`, `datetime_bound`
  comment)*
- **`time-changes-are-noticed`** (`json-api`, `issue-times`): A change to only
  a time also updates `updated_on` and `lock_version` of the issue, so sync
  clients and Redmine's own check for concurrent edits notice it. *Violation
  symptom*: `wrong-output`. *Tier*: correctness-only. *Voided by*: the repair
  task, which changes rows without touching the issue's version. *(documented,
  docs/design.md, section 4 Behavior)*
- **`explicit-offset-required`** (`json-api`): The JSON API accepts a timestamp
  only with an explicit offset, so a request means the same on every server. A
  value without an offset is refused with an error. Null or an empty value
  clears the time, and an empty `updated_since` is ignored. *Violation
  symptom*: `wrong-output`. *Tier*: correctness-only. *Voided by*: nothing in
  the plugin's settings. *(documented, README.md, REST API)*
- **`date-and-time-agree`** (`json-api`, `issue-times`): After a normal save,
  the date in Redmine and the date part of the stored time are the same day in
  the reference zone. A copied issue keeps its times if its tracker is enabled.
  When Redmine moves the dates itself, or while the tracker is switched off, a
  due time that no longer fits is dropped. *Violation symptom*: `wrong-output`.
  *Tier*: correctness-only. *Voided by*: changes that bypass ActiveRecord
  callbacks, and a later change of the reference zone. *(documented,
  docs/design.md, sections 2 and 4)*
- **`custom-value-format-checked`** (`issue-times`): A value of a "Date and
  time" custom field has the one stored format, or it is refused. A day that
  does not exist in its month, such as 30 February, is not refused. *Violation
  symptom*: `wrong-output`. *Tier*: correctness-only. *Voided by*: nothing in
  the plugin's settings. *(documented, README.md, Custom field format)*
- **`stock-behaviour-kept`** (`issue-times`): An issue without times behaves as
  in stock Redmine. On a tracker that is not enabled no times can be entered;
  stored ones still follow the dates. *Violation symptom*: `crash`. *Tier*:
  correctness-only. *Voided by*: nothing in the plugin's settings.
  *(documented, README.md, opening paragraphs)*

### Worked routing examples

De-identified from the backtest.

| Reported | Sink | Attacker needs | Symptom | Routes to | Licensed by |
| --- | --- | --- | --- | --- | --- |
| A user reads the times of a private issue through the project list | `GET /projects/:project_id/issue_datetimes` | an account without access to the issue | info-leak | `VALID` | `read-needs-issue-visibility` |
| A user who may only add notes changes a due time through the issue form | `due_time` | a role without the right to edit issues | x-auth-bypass | `VALID` | `time-follows-its-date` |
| Times are not converted to the viewer's time zone | issue page | nothing | wrong-output | `KNOWN-NON-FINDING` **(closed)** | `one-clock-for-everyone` |
| The project list returns every row at once | `GET /projects/:project_id/issue_datetimes` | a large project | slow answer | `BY-DESIGN: property-disclaimed` **(escalated)** | `bulk-response-limit`, still an **assumption** |

## 1.12 Security properties the project does *not* provide

The tier is the worst impact of a report the disclaimer would close. A row
marked "absence-based" rests on nothing being promised, so it never closes a
security-critical report on its own.

| ID | The plugin does not provide | Conditions / boundary | Tier | False friend? | Provenance |
| --- | --- | --- | --- | --- | --- |
| `viewer-time-zones` | Conversion of times to each viewer's own time zone. | `json-api`, `issue-times`; stated | correctness-only | no | *(documented, README.md, How times are shown)* |
| `mirror-without-callbacks` | Agreement of dates and times after raw SQL, `update_column` or a restored database. | `issue-times`, `consistency-tasks`; stated; the check task reports it | correctness-only | no | *(documented, README.md, Consistency tasks)* |
| `parent-time-rollup` | Times on a parent issue that are derived from its children. The rollup stays date-only. | `issue-times`; stated | correctness-only | no | *(documented, docs/design.md, section 4 Behavior)* |
| `bulk-response-limit` | A limit, paging or a rate limit for the project list. | `json-api`; absence-based | security-critical | no | *(assumption, Q8)* |
| `write-conflict-detection` | Detection of two people changing the same time at once through the plugin's JSON API, or while the repair task runs. | `json-api`, `consistency-tasks`; absence-based | correctness-only | no | *(assumption, Q9)* |
| `repair-as-one-transaction` | A repair that is applied completely or not at all. | `consistency-tasks`; absence-based | correctness-only | no | *(assumption, Q9)* |
| `existence-hiding` | Hiding that an issue id exists. An issue the user may not see answers 403 and a missing one 404. | `json-api`; absence-based | security-critical | no | *(assumption, Q7)* |
| `list-of-cleared-times` | A list of times that were cleared since a given moment. | `json-api`; stated | correctness-only | **yes**: `updated_since` looks like a full change feed and reports only rows that still exist | *(documented, README.md, REST API)* |
| `transport-security` | Protection of requests on the network. TLS is the operator's. | `json-api`; absence-based | security-critical | no | *(assumption, Q6)* |

Well-known attack classes left to others: cross-site request forgery is handled
by Redmine, bulk scraping by an authorized user is limited in front of Redmine,
and stolen API keys are the operator's and the user's concern *(assumption,
Q6)*.

## 1.13 Downstream responsibilities

- Serve Redmine over `https`, because API keys travel with every request.
  (`serve-over-https`) *(assumption, Q6)*
- Limit request rates in front of Redmine if untrusted users can reach the API.
  (`limit-request-rates-in-front`) *(assumption, Q8)*
- Run the check task after raw SQL, a restore or a change of the reference
  zone. (`check-after-bypassing-writes`) *(documented, README.md, Consistency
  tasks)*
- API clients: send timestamps with an offset. (`send-explicit-offsets`)
  *(documented, README.md, REST API)*

## 1.14 Known misuse patterns

- **Changing the reference zone on an instance with stored times.** Stored
  moments can then fall on another day than the issue's date. Instead: change
  it before use, or run the check task afterwards. *(documented, README.md, How
  times are shown)*
- **Polling the project list and treating absent rows as unchanged.** A cleared
  time leaves no row, so the client keeps an old one. Instead: compare against
  a full read, or watch `updated_on` of the issue. *(documented, README.md,
  REST API)*

## 1.15 Known non-findings (recurring false positives)

| ID | Components | Symptom / attack class | What gets reported | Conditions for an exact match | Discharged by | Provenance |
| --- | --- | --- | --- | --- | --- | --- |
| `one-clock-for-everyone` | `issue-times` | wrong-output | "times ignore the user's time zone" | the time shown is correct in the configured reference zone | `viewer-time-zones` | *(documented, README.md, How times are shown)* |
| `custom-value-without-offset` | `issue-times` | wrong-output | "the custom field stores a timestamp without a time zone" | the value has the documented local format and is read in the reference zone | `viewer-time-zones`, `custom-value-format-checked` | *(documented, README.md, Custom field format)* |

## 1.16 Conditions that would change this model

Revise this model when any of these happens:

- a new route, a new writable attribute, or a new kind of data in the plugin's
  table;
- paging or a feed of cleared times in the project list;
- a change to who may read or write times;
- a Redmine major version that changes issue visibility, editing rules or
  custom field formats;
- an answer to a question in §1.18, or a report that fits no disposition.

## 1.17 Triage dispositions

| Disposition | Meaning | Licensed by |
| --- | --- | --- |
| `VALID` | Breaks a claimed property through an in-scope actor and input. | §1.11, §1.7, §1.10 |
| `VALID-HARDENING` | Breaks no claimed property, but a §1.14 misuse is easy enough to prevent. | §1.14 |
| `OUT-OF-MODEL: trusted-input` | Needs control of an operand marked trusted. | §1.7 |
| `OUT-OF-MODEL: adversary-not-in-scope` | Needs an excluded capability. | §1.10 |
| `OUT-OF-MODEL: unsupported-component` | Lands in out-of-scope code. | §1.3 |
| `OUT-OF-MODEL: non-default-build` | Needs a configuration marked unsupported. | §1.6 |
| `OUT-OF-MODEL: dependency-contract` | A dependency failed its own contract. Forward upstream. | §1.9 |
| `BY-DESIGN: property-disclaimed` | Concerns a property the plugin does not provide. | §1.12 |
| `KNOWN-NON-FINDING` | Matches a §1.15 entry exactly. | §1.15 |
| `MODEL-GAP` | Fits none of the above. | triggers §1.16 |

**Precedence, first matching rule wins:** exact §1.15 match, unsupported
component, unsupported configuration, dependency contract, trusted input,
excluded actor, disclaimed property, violated property (`VALID`, otherwise
possibly `VALID-HARDENING`), and last `MODEL-GAP`.

**Closure constraint, all statuses.** A disposition that closes a report
against the reporter needs a **documented** or **maintainer** claim. An
**inferred** claim only escalates. This model declares `strict`, so an
**assumption** also only escalates. An **assumption** never licenses
`KNOWN-NON-FINDING`, a security-critical disclaimer or `dependency-contract`
under any policy. `VALID` and `MODEL-GAP` are not closes. An escalated finding
keeps its disposition; it is not a `MODEL-GAP`.

## 1.18 Open questions for the maintainers

The questions come in waves and can be answered in one batch, for example "Q1
yes, Q2 no, because ...". Each has a proposed answer.

### Wave 1: scope, configuration and reporting

- **Q1**: Are the scope and the roles right?
  - Proposed answer: yes. One Redmine instance, administrators trusted, every
    other user trusted only for what Redmine grants, `test/` and `.github/` out
    of scope
  - Lands in: §1.2 and §1.3.
- **Q2**: Which databases are supported?
  - Proposed answer: PostgreSQL, as in CI. Others may work, and nothing is
    claimed for them
  - Lands in: §1.5.
- **Q3**: Is it right that the plugin starts no processes, opens no
  connections, and reads no files or environment variables?
  - Proposed answer: yes, and a change to that is a trigger for §1.16
  - Lands in: §1.5.
- **Q4**: Which channel should receive security reports?
  - Proposed answer: the GTT Project policy that already applies to all
    repositories: GitHub private vulnerability reporting first, and the e-mail
    address in that policy as the fallback. Please confirm that someone reads
    that mailbox
  - Lands in: `SECURITY.md` and §1.1.
- **Q5**: Are the access rules in §1.11 complete and worded correctly?
  - Proposed answer: yes. They now cover the issue form and Redmine's issue API
    as well as the plugin's own routes. Please check the wording
  - Lands in: §1.11.

### Wave 2: actors, limits and upkeep

- **Q6**: Are administrators, server operators and the network out of scope as
  attackers?
  - Proposed answer: yes. TLS and administrator accounts are the operator's job
  - Lands in: §1.3, §1.10, §1.12 and §1.13.
- **Q7**: May the API tell a hidden issue (403) from a missing one (404)?
  - Proposed answer: yes, because Redmine's own issue pages do the same
  - Lands in: §1.12.
- **Q8**: Is it acceptable that the project list has no limit?
  - Proposed answer: yes for now, as a stated limit. Paging would move it to
    §1.11
  - Lands in: §1.7 and §1.12.
- **Q9**: Is "a later write wins" acceptable for the plugin's API and the
  repair task?
  - Proposed answer: yes, as a stated limit
  - Lands in: §1.12.
- **Q10**: How is this model kept up to date?
  - Proposed answer: `strict` policy, bound again to each release
  - Lands in: §1.1 and §1.16.

## 1.19 Machine-readable companions

`threat-model.yaml` is an index derived from this document and bound to its
SHA-256. `threat-model.json` is a flat export for consumers of the plugin's
report schema. The order of authority is prose, then YAML, then JSON, and both
files are regenerated after every change here.

The JSON schema has no value for `OUT-OF-MODEL: dependency-contract` and folds
**assumption** into `inferred`. Its description and trust-boundary texts were
completed by hand. Triage reads the prose and the YAML, not the JSON alone.

## Glossary

- **Threat model**: the written security contract between the plugin and the
  people who run it or build on it. It is not a list of bugs.
- **Disposition**: the single answer a report gets (§1.17).
- **Disclaimed property**: something the plugin openly does not promise.
- **False friend**: a feature that looks like protection and is not.
- **Provenance tag**: who said so. Only **documented** and **maintainer**
  claims can close a report.
- **Sink**: the place where outside data enters, such as a route or a field.
- **Reference zone**: the one time zone in which all times are entered and
  shown.
- **Mirror**: the date part of a time, kept in Redmine's own start and due
  date.
