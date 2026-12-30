# REBS HRMS: Employee Workspace

An offline-capable Flutter app where an employee sees their attendance, checks
in and out, and applies for leave. It works with a local mock HTTP API in
[mock_server](mock_server/README.md).

**Contents**

- [Setup](#setup): [backend](#1-run-the-backend), [app](#2-run-the-flutter-app), [APK](#3-build-the-apk), [HR admin](#4-open-the-hr-admin-page), [problems](#if-something-does-not-work)
- [Completed features](#completed-features)
- [Architecture](#architecture)
- [Offline sync](#offline-sync): event identity and idempotency
- [Checks a production server must repeat](#checks-a-production-server-must-repeat)
- [Mock API](#mock-api)
- [Reviewer tools](#reviewer-tools): simulating locations and server problems
- [Demonstration](#demonstration)
- [Tests](#tests)
- [Assumptions](#assumptions)
- [Limitations and trade-offs](#limitations-and-trade-offs)
- [Time spent](#time-spent)
- [AI disclosure](#ai-disclosure)

## Setup

You need:

- Flutter 3.44.1 or newer, which includes Dart 3.12.1
- an Android emulator or phone
- [ngrok](https://ngrok.com/download), only to reach the backend from a phone on
  another network

Use two terminals: one for the backend and one for the app.

### 1. Run the backend

From the project folder:

```
cd mock_server
dart pub get
dart run bin/server.dart
```

It prints two addresses:

```
Mock API on http://127.0.0.1:8080 (office 12.9716, 77.5946, 200 m, Asia/Kolkata)
HR admin: http://127.0.0.1:8080/admin#key=...
```

Keep this terminal open. To check that it works, open
<http://localhost:8080/employee/me> in a browser.

Useful options, which can be combined:

| Option | Default | Meaning |
|---|---|---|
| `--office-lat`, `--office-lng` | `12.9716`, `77.5946` | Office location |
| `--radius` | `200` | Permitted distance in metres |
| `--timezone` | `Asia/Kolkata` | Company timezone |
| `--admin-key` | random | Access key for the HR admin page |
| `--port` | `8080` | |
| `--host` | `127.0.0.1` | `0.0.0.0` lets a phone on the same Wi-Fi connect |

For example:

```
dart run bin/server.dart --admin-key <choose-a-key> --office-lat 12.9716 --office-lng 77.5946
```

**To reach it from a real phone,** run this in another terminal. It prints a
public `https://` address:

```
ngrok http 8080
```

### 2. Run the Flutter app

From the project folder:

```
flutter pub get
flutter run
```

The server address depends on where the app runs:

| Where | Address |
|---|---|
| Android emulator | `http://10.0.2.2:8080`, the default |
| Real phone, any network | The `https://` address from ngrok |
| Real phone, same Wi-Fi | `http://<PC address>:8080`, with the server started with `--host 0.0.0.0` |

For a real phone, pass the address:

```
flutter run --dart-define=API_BASE_URL=https://<your-ngrok-address>
```

In an installed debug build, the address can also be changed under
[Reviewer tools](#reviewer-tools).

The first launch needs a connection, to download the employee and the office.
There is no login. The app opens as the sample employee, Asha Menon (`EMP-1042`).

### 3. Build the APK

```
flutter build apk --debug --dart-define=API_BASE_URL=https://<your-ngrok-address>
```

The file is `build/app/outputs/flutter-apk/app-debug.apk`. The backend and ngrok
must be running whenever the APK is used.

### 4. Open the HR admin page

A small web page, added beyond the assignment. The backend serves it, so there is
nothing else to install.

1. Start the backend.
2. Open the `HR admin` link that it prints. The link already contains the access
   key.
3. Or open `http://localhost:8080/admin` and enter the key yourself. Through
   ngrok, use `https://<your-ngrok-address>/admin`.

The key changes at every start, unless you choose one with `--admin-key`. It is
not stored in this repository.

| On the page | Effect in the app |
|---|---|
| Approve or reject leave | The request changes from Pending to Approved or Rejected. A rejection returns the days |
| Add or edit employees, with their check-in range | Changes who may check in, and from how far |
| Set the office location | Moves the permitted area |

Pull down on a page in the app to see a change at once. To use the app as an
employee you added, see
[Running as another employee](#running-as-another-employee).

### If something does not work

| Problem | Solution |
|---|---|
| "The server is taking too long to respond" on a real phone | The app is using the emulator address. Pass the ngrok address, or set it under Reviewer tools |
| "Could not reach the server" | Check that the backend and ngrok are both running |
| "The service was not found at the server address" | ngrok has stopped, or its address has changed |
| "You are outside the office area" | Simulate a location under Reviewer tools, or move the office on the HR admin page |
| The sample data is back | The backend was restarted. It keeps data in memory |

## Completed features

| Area | What works |
|---|---|
| Dashboard | Name, ID, department, today's status, check-in and check-out times, a running total, leave balance and the latest five records. Loading, empty, error and offline states |
| Attendance | One check-in per day, check-out only after check-in, time and GPS position, 200 m limit. Separate messages for location denied, blocked, turned off, too slow, unavailable, not precise enough and outside the area |
| Offline | Everything loaded earlier can be read. Check-in and check-out are saved on the phone, survive a restart and are sent in order. Pending Sync, Synced and Rejected labels, "Sync Now", and automatic sync on reconnect |
| Leave | Form with all five rules, checked on the phone and again by the server. Pending, Approved and Rejected requests, readable offline |
| Mock API | The six suggested endpoints, and repeatable success, slow, timeout, server error, duplicate and leave rejection scenarios |

Nothing from the assignment was left out. Added beyond it: an attendance page by
month, a profile page, search in leave requests, dark mode, and an
[HR admin page](#4-open-the-hr-admin-page).

## Architecture

```
lib/core/       API client, database, clock, location, theme, shared widgets
lib/features/{dashboard,attendance,leave,profile,dev_tools}/
    domain/         models and business rules in plain Dart
    data/           API calls, local storage, repositories
    presentation/   Riverpod controllers, screens, widgets
mock_server/    the mock API, a separate Dart package
```

Features have only the layers they need. Two rules keep the data flow simple:

1. **Screens read only from the phone's database.** The network only updates it.
   So online and offline use the same code, and saved data appears at once.
2. **A tap is saved first and sent second**, online too. There is no separate
   offline path that could behave differently.

### State management

Riverpod, for three reasons:

- `AsyncValue` represents loading, error and data, which are the states the
  assignment asks for.
- Controllers can listen to each other. For example, the dashboard reloads when a
  sync finishes.
- Any provider can be replaced in a test. The tests swap in a fake GPS, clock and
  network and keep the rest of the app real.

Riverpod's automatic retry is turned off, because the sync code decides when to
retry.

### Main packages

| Package | Why |
|---|---|
| `sqflite` | The event queue needs transactions, ordering and a unique index. A key-value store has none of these |
| `dio` | Separate connect and receive timeouts, and typed errors that tell a timeout from a refusal |
| `geolocator` | Tells denied, permanently denied and turned off apart, and reports accuracy and mocked positions |
| `connectivity_plus` | Signals that a network is back. Used only to decide when to try |
| `timezone` | The company date must not depend on the phone's timezone |
| `go_router` | Tabs that keep their state |
| `uuid` | Event IDs |

`shelf` runs the mock API, so app and server share one language and the tests can
start the real server.

## Offline sync

### Event identity and idempotency

Each tap creates one event with a random `eventId` (a UUID), stored before
anything is sent. **Every retry sends the same `eventId`.** The server remembers
the IDs it has accepted:

- a new ID is checked, stored, and answered with 201
- a known ID stores nothing and returns the original result with 200
- a known ID with different content is refused with 409

This solves the difficult case, a timeout after the server saved the event. The
phone cannot know what happened, so the event stays on Pending Sync and is sent
again. The server recognises the ID, and the phone marks it Synced. There is
still one record.

Leave requests work the same way with a `requestId`. Submitting unchanged content
again reuses the ID. Changed content is a new request with a new ID.

### Repeated taps

1. The button is disabled while a tap is handled.
2. The rules are checked again inside the database transaction that saves the
   event, so a second tap always sees the first.
3. A unique index allows only one waiting event per day and type.

### Order

Events are sent one at a time, by an increasing number from the database. The
phone's clock is not used, because it can be changed. If an event gets no clear
answer, sync stops there, so a check-out can never overtake its check-in.

### What each answer means

| Answer | Event becomes | Then |
|---|---|---|
| 200 or 201 | Synced | Send the next event |
| 400, 409 or 422 with an error code from our API | Rejected, with the reason | Download the server's record, send the next event |
| Timeout, no connection, 5xx, or anything else | Stays Pending Sync | Stop, and retry later |

Only a clear refusal from our own API is final. A stopped ngrok tunnel, for
example, also answers 404, and treating that as a refusal would lose a valid
check-in. If attendance already exists, the event is marked Rejected and the page
shows the server's record.

### When it syncs

At app start, on return to the app, when the network comes back, after each
check-in or check-out, and on "Sync Now". After a failure it retries after 5, 15
and 30 seconds, then every minute while the app is open.

"Sync Now" always answers with a short message. Automatic syncs show one only
when a waiting event was sent or refused.

## Checks a production server must repeat

Checks on the phone give fast feedback, but a modified app can skip them. The
server must repeat all of these. The mock server does, except where noted.

| Check | Why the phone is not enough |
|---|---|
| Who the employee is | **Not done here.** The app only sends an employee ID. Production needs a login, and must take the employee from the session |
| Distance to the office | The request can contain any coordinates |
| Mocked GPS | Android's flag is sent and stored but not enforced, so reviewers can simulate a location. Production should block or review these, and add evidence such as the office Wi-Fi |
| Time of the event | The phone's clock can be changed. The mock refuses future times. Production should also limit how old an offline event may be, and record when it arrived |
| One check-in per day, check-out after check-in | Another device may have been used. Needs a unique constraint in the server's database |
| Company date | Must come from the server's timezone setting, not from the phone |
| Repeated `eventId` or `requestId` | Must be stored with the record in the same transaction |
| All leave rules | The balance and other requests may have changed since the phone last downloaded them |

## Mock API

| Method | Endpoint | Purpose |
|---|---|---|
| GET | `/employee/me` | Employee, office and timezone |
| GET | `/attendance?month=YYYY-MM` | Attendance history |
| POST | `/attendance/events` | Submit a check-in or check-out |
| GET | `/leave/balance` | Available leave |
| GET | `/leave/requests` | Leave requests |
| POST | `/leave/requests` | Submit a leave request |

The suggested contract was extended in three places:

- **An `eventId` or `requestId` on every submission**, so that the server can
  recognise a retry.
- **An `occurredAt` time on attendance**, because an offline event arrives long
  after the tap.
- **One error format with a code**, so that the app can tell a final refusal from
  a temporary problem.

Repeatable scenarios, chosen under Reviewer tools or
[from a terminal](mock_server/README.md#scenarios):

| Scenario | What happens |
|---|---|
| `success` | Normal answers |
| `slow` | Every answer takes 3 seconds |
| `timeout_before_commit` | No answer, and nothing is saved |
| `timeout_after_commit` | No answer, but the event is saved |
| `server_error` | Error 500 |
| `duplicate_attendance` | 409, attendance already exists |
| `leave_rejected` | The server refuses a leave request that looks valid |

The [mock server README](mock_server/README.md) lists every field, error code and
HR endpoint.

## Reviewer tools

In a debug build, **press and hold the employee's name** at the top of the
Dashboard. On the Attendance and Profile screens, and on an error page, press
and hold the page title. Release builds do not include the tools. The server
address and location choices are kept when the app restarts.

| Tool | What it does |
|---|---|
| Server address | Changes the API address without a new build, for example to a new ngrok URL |
| Location | Real GPS, at the office, 500 m away, or custom coordinates |
| Server behaviour | Selects a mock scenario, such as a timeout or a duplicate |
| Reset server data | Restores the mock server's sample data |

### Simulating a location

**In the app:** open the reviewer tools and choose a location. This works on any
device and needs no location permission.

**On the Android emulator, using its real GPS:** keep "Real GPS" selected and
send coordinates from a terminal. Longitude comes first.

```
adb -s emulator-5554 emu geo fix 77.5946 12.9716
```

Those are the default office coordinates. To move the office itself, start the
mock server with `--office-lat` and `--office-lng`.

### Running as another employee

Login is outside the assignment, so the employee is chosen at build time. Add
one on the [HR admin page](#4-open-the-hr-admin-page), then:

```
flutter run --dart-define=EMPLOYEE_ID=EMP-2
```

Each employee has a separate local database.

### Trying a timeout where the server saved the event

1. Under Server behaviour, choose "Timeout, but saved".
2. Go back and check in. The event stays on "Pending Sync".
3. The app retries by itself, or tap "Sync Now". It changes to "Synced".
4. The reviewer tools show one stored attendance event, not two.

## Demonstration

The steps shown in the video, which can be repeated by hand. First choose
**At the office** under Reviewer tools.

1. **Dashboard loading:** open the app.
2. **Online check-in:** tap Check In. The day shows Synced.
3. **Offline action:** turn on airplane mode and tap Check Out. It shows Pending
   Sync.
4. **Restart:** close the app completely and open it again. The check-out is still
   Pending Sync.
5. **Reconnect:** turn off airplane mode. It changes to Synced without a tap.
6. **Leave:** submit an empty form to see the errors, then a valid request.

To repeat it on the same day, use **Reset server data** under Reviewer tools.

## Tests

```
flutter test
cd mock_server
dart test
```

| Required test | Where |
|---|---|
| Check-out without check-in is rejected | `test/attendance/attendance_rules_test.dart`, `attendance_recorder_test.dart` |
| Repeats and retries create no duplicate | `test/attendance/attendance_store_test.dart`, `sync_service_test.dart` |
| Pending events survive a restart and sync in order | `test/attendance/sync_service_test.dart` |
| Overlapping leave is rejected | `test/leave/leave_validator_test.dart`, `leave_screens_test.dart` |
| Widget test of loading, error and pending sync | `test/dashboard/dashboard_screen_test.dart` |

The sync tests use a real SQLite file and the real mock API over HTTP.
`test/demo_flow_test.dart` runs the whole demonstration: load, check in, check
out offline, restart, reconnect, then leave validation and submission. Other
tests check the screens on a small phone, in landscape, on a tablet and with
large text.

Do not run `flutter test` while a build is running. Both write to the `build`
folder, which can cause false failures.

## Assumptions

- Every calendar day is a working day, and also counts as a leave day.
- Casual and Sick leave have separate balances. A pending request already reduces
  the balance.
- The company timezone is `Asia/Kolkata` by default. The server sets it, together
  with the office.
- An event counts at the time of the tap, not the time it was sent.
- The permitted distance is 200 m by default. HR can change it per employee.
- After a rejected check-in, the employee may check in again that day, unless the
  server already has one.

## Limitations and trade-offs

- **No sync while the app is closed.** This is outside the scope. Sync starts when
  the app is opened.
- **No login**, as the assignment states. The employee ID proves nothing.
- **iOS is configured but not built or tested.** This was developed on Windows.
- **The phone's database is not encrypted.** Production should encrypt it.
- **History covers this month and last month.**
- **Leave cannot be edited or cancelled** after it is submitted.
- **The mock server keeps data in memory.** After a restart it has only its sample
  data and the default office, and the app shows that after its next refresh.
- **One shared key protects the HR page.** Production needs HR accounts and a
  record of who decided what.

With more time I would add login, background sync, notifications when leave is
decided, encryption, and more languages.

## Time spent

About 5 hours in total, within the limit of 8 hours.

## AI disclosure

This project was built with Claude Code, an AI coding assistant from Anthropic.
It wrote most of the app, the mock server, the tests and this README, working in
phases from my instructions. I chose the approach (SQLite, a mock server in Dart,
and the HR page) and directed the design of the screens.
