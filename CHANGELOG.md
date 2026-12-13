# Changelog

## [Unreleased]

- The gem depends on hegeltest 0.5.8 (was 0.5.1), and the hunt adds that version to an app bundle that lacks it.

- Setup and probe reports keep the original error when a backtrace is missing. An empty world size range now names the pool and range in the setup error.
- An empty probe leaves the test database alone. New invariants go into the shared rules even when a helper follows them in the file.
- Session drafts follow multiline record lookups and their `where` conditions. Setup also links a factory to an optional parent named by its kind when it has no other associations.
- Nested route drafts use the concrete parent's foreign key even if a polymorphic association comes first. API routes without static path components use the root resource.

- A reader reached only by a new spec or an unchecked example no longer counts as compared. The sequence runner rejects nonpositive worker, case and timeout counts before preparing databases. A failed probe with no output reports its process status.

- Pin comparisons distinguish a missing key from a null value. Observation runs with an incomplete ordering, failed setup or missing output no longer report a clean comparison.

- Suspicion reports keep empty routing errors and anonymous return values readable. A NameError without a name no longer counts as evidence that a constant is missing.

- A test must exercise each changed branch even when several share a line. Coverage uses the full body of an arm with several statements.
- Pin drafts include required arguments after a rest parameter and ask for explicit inputs for destructured arguments instead of crashing.

- Setup failures name the terminating signal when there is no exit code. A record without failure details no longer prints empty parentheses. Verdicts reject a blank next step.

- Suspicion lists and compound expectations now keep commas and operators inside strings with escaped quotes, and recognize a closing quote after an even number of backslashes.
- Invalid YAML in `holdfast check --suspect` now reports a usage error with the source and available location. Files and inline suspicions both report disallowed YAML without a backtrace.

- The signatures describe the jitcatch methods holdfast uses through interfaces and load Prism and Hegel types through the gem manifest.

- A report with no rows writes an empty JSON Lines file. A blank line used to make JSON readers fail.
- The comparison of an agreeing test returns the declared three fields, with no next step.

- `holdfast run` requires jitcatch 0.2.1 or later in the 0.x series so changes in an app inside a repository are checked from the app directory.
- When a hunt refuses a proxied Net::HTTP request, the draft names the requested service instead of the proxy.

- Observing changes to named and anonymous outside services together keeps the anonymous entry as JSON `null` before the names, instead of failing to sort them.

- A command that ends clears its line in `.holdfast/turn.lock`, so a command that waits names the one that holds the turn, never one that already ended.
- `holdfast check` refuses a malformed suspicion before it learns the record, so a typo is reported at once and not after the database setup and the boot test. Outside a git repository, setup no longer prints git's own `fatal: not a git repository` lines.
- The boot test that setup runs is found in a spec folder that is a tracked symlink. Before, git listed only the symlink, no spec counted as committed, and setup ran no boot test.
- `holdfast check` says once in its header that base did not set up, with the error, and each row starts `on head only, since base did not set up:`. Before, every row read `confirmed on head only:` or `on head (base cannot run it):`, the words for a base without the feature, and repeated the setup error.
- A hunt whose probe database does not set up names the cause from the setup command: the line rake prints after `aborted!`, else the first line that names an error. Before, the cause was only in `.holdfast/record.json` after `--learn`. A failed setup quoted in a row, a header or `.holdfast/record.json` leaves out the `from` frames of its backtrace.
- A hunt whose drafter found no write area says so (`the drafter found no write area`) and names the folder to write an area in by hand. Before, it said `no area touches the changed files` and `nothing to hunt for this change`, though nothing had changed.
- A job that shares no table with a route or a Grape endpoint gets a hunt area of its own, about the table it writes most. Before, a job only joined the area of a route, so an app whose writes are all in jobs drafted no area, though the README lists jobs as a source of areas.
- `holdfast run` keeps a row `unchecked` when the change moves a comparison across equality (`a + b > limit` into `a + b >= limit`) until an input makes both sides equal, and names that input: ``no input drew `a + b == limit` ``. Before, the tests that reached the line agreed on every other input and the row said `clean` with next `nothing`, though only equal sides tell the two operators apart. The recorder sees the sides only when they are equal, on Integer, Float, BigDecimal and anything Comparable (times, dates, strings).
- A `clean` row names a drafted pin that still has holes (`drafted pin not filled, so it never ran: .holdfast/drafts/<slug>.inputs.json needs ...`), and its `next` says what to fill, as does every `next` that names a draft. Before, the row did not say the draft never ran.
- The hunt drafts the areas of an app that does not load Active Job (only `active_record/railtie`). Before, drafting failed on `uninitialized constant Propose::ActiveJob` and the hunt ran nothing.
- An error raised first in holdfast's own support code starts its row with `holdfast:`, as the skill says, and `next` says to report it to holdfast. Before, the row started with `spec:` and `next` said to fix the suspicion.
- A suspicion that names `jobs` in an app that does not load Active Job is `could_not_run` and says that `jobs` needs Active Job and this app does not load it, and its `next` says to leave `jobs` out. Before, it failed on a NameError inside the support code, and the row did not name what was missing.
- Commands in one app take turns. A `holdfast check` started while `holdfast run` loaded the test databases dropped tables under it, and both setups failed (a MySQL duplicate key, a table that does not exist). The second command now says `another holdfast command runs in this app (pid N, since T); this one starts when it ends` and waits.
- The boot test that setup runs is the smallest committed test. Before, an uncommitted spec the agent was writing could be picked, and a failing one failed setup for every later command.
- The side setup of `holdfast run` gets ten minutes when the installed jitcatch takes `setup_timeout`, apart from the minute each test file gets. A schema load on a busy machine timed out at 60 s, and every row came back unchecked.
- The skill says what to suspect around text that depends on who views it, added to a page that is cached: request it as one viewer, then as another and logged out.
- A suspicion that names `jobs` (or `jobs(X)`) holds the jobs its actions enqueue and lists each with its arguments, `wait`, concurrency `key` and `state`. On Solid Queue with a queue database for the test environment the jobs go to that queue, so the state is what Solid Queue did with each; otherwise the test adapter holds them. `run_jobs` in `do` runs the held jobs, whatever their schedule. The row lists the jobs it saw.
- A suspicion that names `cache_files`, `cached(path)` or `Rails.cache` runs with caching on: pages cache under a folder of their own and Rails.cache is in memory, in place of the test environment's no caching. The row lists the cached pages.
- `holdfast check` compares base and head on MySQL with a multi-database `database.yml` (`test: primary: ...`). Before, the side databases' `DATABASE_URL` had no user or password, because they were read from `test:` only, and base, whose checkout has no ignored `database.yml`, could not sign in. On a database server, setup also drops each side's database before it loads the schema, because MySQL cannot replace a table another table refers to.
- `do` and `expect` read a given record with what only the built record held, such as the password its factory set. Before, `sign_in user` posted no password, so every signed-in request was turned away on both sides.
- The gem declares itself a [Rails Hyperdrive](https://github.com/rails-hyperdrive/rails-hyperdrive) companion in its metadata (`hyperdrive_targets: "*"`, `hyperdrive_artifacts: skill`). In a Rails app that bundles it, `bin/rails hyperdrive:init` installs the skill the gem ships to `.claude/skills/holdfast/SKILL.md`.

- `holdfast run` and `holdfast check` read an uncommitted working tree without adding holdfast's own `.holdfast/` folder. Before, a database file a test dropped while the snapshot was taken (SQLite's `-shm`), or a checkout there, failed the run at `git add`.
- The skill says how to sign in for a request and how to tell a row that only checked the sign-in guard (both sides refuse the same way), what to suspect around a callback the change adds (each action it lists; a record not found, unsaved, merged, deleted), and to start `holdfast run` in the background on a large app.
- `holdfast run` compares base and head in an app that pins a json version other than Ruby's own, such as `json < 3`. Before, the reach recorder loaded Ruby's json ahead of the app's bundle, and both sides failed setup with "You have already activated json".
- `holdfast run` counts what each test reached in an app that runs SimpleCov. Before, SimpleCov stopped coverage before the recorder wrote, so every row said no test reached the changed lines.
- Project setup runs the migrations the schema file does not have yet, after `db:schema:load`, and the hunt's databases get them too. Before, an app that commits a migration ahead of its schema file failed setup with `ActiveRecord::PendingMigrationError`. The migration does not rewrite the app's schema file.
- The gem ships RBS signatures in `sig/generated/`, written by rbs-inline from the type comments in `lib/` and checked with Steep. It leaves out the signatures of the scripts that run inside an app's test process (`runtime/` and `sequences/`).
- `holdfast run` no longer fails on a changed scope that splats a constant into `where` (`where(**OPEN)`); that scope names no column.
- A pin is no longer drafted from a scope given as a block argument (`scope :open, &OPEN`): its row names no def found in place of failing.
- A pin is no longer drafted from a scope whose lambda reads `it` or `_1`: its row asks for the inputs as it does for any other parameter, in place of failing.
- `holdfast check` refuses a suspicion whose `given` is not a mapping (`given: member`) by name, in place of failing with `TypeError: can't convert String into Hash`.
- `calls(X, :verb)` works inside `do` and lists the calls the action made so far. It raised `NoMethodError` on nil there before.
- The hunt no longer fails to draft its areas when a controller calls `permit` with no arguments (`params.require(:appointment).permit`).
- The hunt no longer fails to draft its areas when a controller finds a record by a key held in a local (`find_by(column => params[:token])`): that key names no column, so the draft sends the record's id.
- The hunt no longer fails to draft its areas when a controller or an endpoint splats a hash into `find_by` or `params.expect` (`find_by(**search)`); the splat names no column.
- `holdfast run` and `holdfast check` work on an app or a gem in a folder of its repository (`ruby/` of a monorepo). Before, every row was unchecked: the tests named their files from the folder and the change named them from the repository's root, so no row counted what a test reached, and pins and checks ran from the root, where the app's Gemfile is not.
- A Minitest suite whose test files leave `require "minitest/autorun"` to a runner such as `bin/test` boots and runs: holdfast loads minitest/autorun when it runs a test file. Before, project setup failed.
- `holdfast run` compares a change on SQLite. Each side opens a database file of its own under its checkout; before, jitcatch refused the run because DATABASE_URL named one absolute SQLite file.
- `holdfast run` checks only methods under `app/` and `lib/`, the files a test's reach counts. A changed method elsewhere, such as a fixture or a script, got a row that could never be anything but unchecked; a note now names it.
- A test that calls a one-line method (`def label = status.upcase`) counts as reaching it. Ruby's line coverage counts no call to such a method, so the row said the test did not reach the changed lines.

## [0.2.0] - 2026-11-14

- Races and the hunt run on SQLite as well as PostgreSQL: they empty tables with `DELETE` and restart ids through `sqlite_sequence` where PostgreSQL takes `TRUNCATE`, and read stored days with `date()`. On SQLite each side and each hunt worker gets a database file of its own under `.holdfast/db/`, so the app's own test database is never written, and the repro line names that file.
- A check that fails in holdfast's own support code, or a hunt whose drafting fails there, says so and names the database adapter, in place of telling the agent to fix the suspicion or the app.
- The hunt refuses a TCP connection to any host but this machine. An area whose action reached a real service is `unchecked` with `environment: real network call to HOST:PORT`, not `bug_suspect`, and a drafted area names in a TODO the app module that calls HTTP itself.
- In a race, a module method the suspicion stubs (`allow(LockerApi).to receive(:register)`) is an `outside_call` pause point, and `pause: LockerApi.register` holds at it.
- Every hunt shrinks a failure, for a quarter of an area's time limit, between 15 and 60 seconds. Shrinking was off for any `--budget` under 900, the default of 600 included.
- A request sent again no longer fails the area with an internal `Sequences::Diverged` when an action since destroyed its record.
- A hunt never drafts over an area file that exists, so a merged area stays merged. The skill shows how to fake a service that calls HTTP itself with `outside_calls`, `failure` and `failures:`, and how to merge areas so a bug across two of them is reachable.
- A kept spec is named by its suspicion's `says` text and a digest of it, not by its place in the file, so specs from separate runs no longer share an `sN_` number and checking a suspicion again replaces its own spec.
- A `do` of several lines shows as one line in a row, so it no longer breaks the Markdown list.
- A dirty working tree shows as `uncommitted changes on <commit>`, a commit `git log` has, in place of the hash of holdfast's private snapshot.

## [0.1.0] - 2026-11-13

First release. holdfast runs what an agent suspects about a Rails app, on base and on head, and keeps the spec that proves it.

- `holdfast check FILE... [--suspect YAML]...` turns each suspicion (`says`, `given`, `do` or `race`, `pause`, `expect`) into a spec that builds its records with the app's factories and runs it on base and on the working tree. Each row is `confirmed` with the kept spec, `refuted` with the values observed, or `could_not_run` with the error and the part of the suspicion it came from. A `race` holds one action at a pause point (`batch_load`, `outside_call`, `row_lock`, `first_write`, or a method) while the other runs, and is confirmed only when that order ends in a state no serial order reaches. With no change, or `--here`, a check runs once on the working tree.
- `holdfast run` checks a change against its base: one row per changed method and per caller of a changed constant or scope, from the tests that name it, the test files the change edited, evidence under `.holdfast/evidence/`, and pins drafted from the method's parameters. Each row is `unintended_change`, `intended_change`, `bug_suspect`, `unchecked` (with the value nobody drew), or `clean` (with the evidence it covers). It runs on jitcatch and branchout.
- `holdfast run` with nothing changed hunts. It drafts one sequence definition per write area into `.holdfast/sequences/` and runs random orders of the area's routes, API endpoints, and jobs: two actions interleaved at a call to an outside client, a job held after its first batch load, clocks at day edges in other time zones, a request sent again as a double click or a retry would, and a desk route against an API endpoint about one table. Drafted invariants check money a record took, the order a waiting status is left in, one row for each `has_one` no unique index holds, and the bounds a column name states (`*_left`, `*_count` against `max_*`, a percentage). A failure is shrunk to a short numbered sequence with an `it` block that replays it. The first line says how many actions the hunt reached, and each area lists the actions it never reached with the refusals they met. `--sequences` hunts over the areas a change touches, and `--observe` compares each area's action orders on base and head.
- On three apps it had not seen, the hunt found a guest signed in twice on one day (a 500 from a unique index), an insurance policy update that raised on a nil policy, and a sailing cancelled while the close job filed its manifest that ended `departed`, each confirmed with `holdfast check`.
- Each app gets its own test database names through `DATABASE_URL`, so base, head, and other apps on one server do not share one.
- An agent skill in `skills/holdfast/`.
- Ruby 3.4 or newer. Runtime dependencies: hegeltest 0.5.1, jitcatch and branchout (`~> 0.1`).
