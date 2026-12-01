# Writing tests

Every test is a row of [API-Test-Design.md](https://github.com/oggmont/design-system-runlist/blob/main/API-Test-Design.md) §9 or §10. Find the endpoint's suite in `tests/<area>/`, add the case, run it, regenerate the coverage.

## A test

```robot
T-PL-03-P1 A stale version changes nothing
    Given a fresh shared playlist
    When the owner sends PATCH /playlists/${PL_FRESH}    json={"name": "Stale ${RUN}"}    If-Match=${STALE}
    Then the API answers 412 precondition_failed
    When the owner sends GET /playlists/${PL_FRESH}
    Then the value of name is ${PL_FRESH.name}
```

- **Name** starts with the case ID (`T-PL-03-P1`), then the case in words. The pre-run modifier derives the tags from it: `precondition`, `p2`, `T-PL-03`, and the folder's area `playlists`. Add `[Tags]` only for what the ID can't tell: `p3` for cases the design marks (P3), `serial`, `known-issue` + `F-nn`.
- **Given** arranges data that is deleted after the test. **When** sends the request under test. **Then** checks it. A test can repeat When/Then to check what a write changed.
- The contract rules (JSON, error envelope, no secrets, timestamps, durations, ETags) are checked on every response already. Don't repeat them.

## Rules

1. **Each test creates what it changes.** The run's data (`${OWNER}`, `${PL_PUBLIC}`…) is read-only. A test that writes uses a fresh user or a fresh playlist.
2. **No absolute counts on shared data.** Compare relations, orders and before/after values on the test's own data. Other tests run at the same time: use `the list … has ${a} before ${b}`, not "the first item is".
3. **Resolve IDs by stable keys**: `${CATALOG.t1}`, never a literal track ID.
4. **Versions are opaque**: send `If-Match=${PL_FRESH.etag}` (read just now) or a saved `ETag`; never compute one.
5. **A negative request is otherwise valid**, with exactly one thing wrong (a current `If-Match`, a valid body). Assert status, then `error.code`, then fields. Never `error.message`.
6. **No order between tests.** If the design says "after H2", repeat H2's steps.
7. **When the API differs from the design, keep the design's assertion.** Tag the test `known-issue` and `F-nn`, describe it in [FINDINGS.md](FINDINGS.md), and check it fails for the documented reason with `KNOWN_ISSUES=fail`. Don't change a test to match the API unless the design changed.

## Data you can use

**Run data** (global variables, read-only):

| Variable | Is |
|---|---|
| `${RUN}`, `${PW}` | The run ID (6 hex), the password of every test user |
| `${OWNER}` `${EDITOR}` `${VIEWER}` `${STRANGER}` | The run's users (§4.2). `.token`, `.refresh`, `.email`, `.user_id`, `.tampered_token` |
| `${PL_PRIVATE}` `${PL_PUBLIC}` `${PL_SHARED}` | The run's playlists (§4.3). `.name`, `.share_token`, `.etag`, `.weak_etag` |
| `${CATALOG}` | `.t1`…`.t5`, `.tracks`, `.t123`, `.t_many` (21 IDs), `.album_id`, `.album_slug`, `.band`, `.band2`, `.solo`, `.song_id`, `.person_id`, `.genre_id`, `.other_genre_id`, `.label_slug` |
| `${MISSING}`, `${MISSING_ID}` | A slug/username and an ID that don't exist |
| `${STALE}`, `${BAD_TOKEN}`, `${NIL_UUID}` | `"999999"`, `not-a-jwt`, the nil UUID |

**Given steps** (everything they create is deleted after the test):

| Step | Sets |
|---|---|
| `a fresh user` | `${FRESH}`, called `the fresh user` |
| `a fresh user known as fresh2` | `${FRESH2}`, called `fresh2` |
| `a fresh user who owns 20 playlists` | `${FRESH}` |
| `a fresh user at the favorite limit` | `${FRESH}`, `${FULL.favorites}`, `${FULL.spare}` |
| `a fresh user who favorited playlists named c, A, b` | `${FRESH}` |
| `a fresh playlist of <who>` `[tracks=… name=…]` | `${PL_FRESH}` (t1, t2, t3 unless `tracks=none` or a list) |
| `a fresh public playlist of <who>` | `${PL_FRESH}`, favorited by its owner |
| `a fresh shared playlist` `[tracks=…]` | `${PL_FRESH}`: owner's, editor as editor, viewer as viewer |
| `a sign-up account` | `${ACCOUNT}`: an unused username (`.email`, `.password`) |
| `the admin is signed in` | `${ADMIN}`; skips the test without admin credentials |
| `an artist created by the admin`, `an album created by the admin` | `${ARTIST}`, `${ALBUM}` (catalog rows stay until `make stack-reset`) |
| `<who> likes the track …`, `saves the album …`, `favorites the playlist …`, `unfavorites the playlist …`, `follows the user …`, `follows the artist …`, `adds the tracks … to the playlist …`, `makes <user> editor of the playlist …`, `is promoted to curator`, `logs in again` | |

`<who>` is `the owner`, `the editor`, `the viewer`, `the stranger`, `the admin`, `the fresh user`, an alias (`fresh2`), `anon`, `a bad token`, `a tampered token`, or a raw token.

**When**: `<who> sends <METHOD> <path>` with optional `json=<JSON>`, `data=<raw text>` (malformed JSON), `content_type=…` and any header as `Name=value`. Paths are relative to `BASE_URL`; `/api/…` is relative to the server (X-04). `<who> sends a raw OPTIONS …` skips the contract check.

**Then** (paths are [JMESPath](https://jmespath.org): `owner.username`, `items[].track.track_id`, `items[?kind=='song'].name`, `"123"` for a numeric key):

| Step | Checks |
|---|---|
| `the API answers 201` / `the API answers 422 validation_failed` / `… one of 409, 422` | Status, then `error.code` |
| `the error names the field name` / `the fields from, to` | `error.details[].field` |
| `the body matches the playlist-detail schema` | `lib/runlist/schemas/<name>.json` |
| `the value of <path> is <v>` / `is not` / `is at least` / `is at most` / `matches <regex>` / `contains` / `is a UUID` / `is a JWT` | One value (`null`, `true`, numbers compare as text) |
| `the body has <path>` / `the body has no <path>` | Present and not null / absent (in every element of a list) |
| `the list <path> is a, b` / `contains` / `does not contain` / `contains all of` / `has 3 items` / `has at most 5 items` / `is not empty` / `holds distinct values` / `has <a> before <b>` | Lists |
| `every item has <key> equal to <v>` / `every item has the keys a, b` / `every item matches <JMESPath>` / `the item with <key> <v> has <field> equal to <x>` / `… has <field> set` | Elements of `items` (`every item of <path> …` for another list) |
| `the page echoes limit 20 and offset 0` / `the page is empty` | Paged lists (§6) |
| `the values of <path> are in ascending order` / `descending` | Accent- and case-insensitive, nulls last |
| `the entries are t1, t2` / `the playlist <id> holds t1, t2` | Playlist entries in order, positions 1..n |
| `the header <Name> is` / `matches` / `contains` / `is absent`, `the Location header ends with …`, `the ETag differs from …` | Headers |
| `some page of the list holds <v> in <path>` | Pages through a long list |
| `the API answers 422 or an empty page` | Q-T-05, records the answer as a tag |

To keep a value for a later step: `${id}    Response Value    playlist_id`, `Response Header    ETag`. `make keywords` builds the full reference with every step's documentation.

## Adding a step

Add a method to the right component in `lib/runlist/keywords/` with `@keyword("the … ${arg}")` and a docstring. Keep it small: steps call service objects (Given), the client (When) or `checks.py` (Then). If its pattern could overlap another, give the arguments a custom pattern (`${count:\d+}`) and run `make dryrun`. A new response shape gets a schema in `lib/runlist/schemas/` with `$id` `https://runlist.test/schemas/<file>`.

## Before you commit

```bash
make format lint dryrun selftest   # style, every step resolves, framework self-tests
make one CASE=T-PL-03-P1           # the new case
make coverage                      # docs/COVERAGE.md: 0 missing
```
