# Mock API

A local HTTP server for the REBS HRMS app. All data is fictional and kept in
memory, so restarting the server restores the seed data.

## Run

```
cd mock_server
dart pub get
dart run bin/server.dart
```

It listens on `http://127.0.0.1:8080`. The Android emulator reaches it at
`http://10.0.2.2:8080`, which is the app's default.

| Option | Default | Notes |
|---|---|---|
| `--port` | `8080` | |
| `--host` | `127.0.0.1` | `0.0.0.0` allows a phone on the same Wi-Fi |
| `--office-lat`, `--office-lng` | `12.9716`, `77.5946` | |
| `--radius` | `200` | Metres, for employees without their own range |
| `--timezone` | `Asia/Kolkata` | IANA name |
| `--admin-key` | random | HR access key |

Tests: `dart test`

## Endpoints

| Method | Path | Notes |
|---|---|---|
| GET | `/employee/me` | Employee, office, `companyTimezone` |
| GET | `/attendance?month=YYYY-MM` | Newest first |
| POST | `/attendance/events` | `eventId`, `type` (`check_in`/`check_out`), `occurredAt`, `latitude`, `longitude`, `isMocked` |
| GET | `/leave/balance` | Per type: `entitled`, `approved`, `pending`, `available` |
| GET | `/leave/requests` | |
| POST | `/leave/requests` | `requestId`, `type` (`casual`/`sick`), `startDate`, `endDate`, `reason` |

The app names its employee in an `X-Employee-Id` header. Without it, the server
uses `EMP-1042`. This only identifies the employee and proves nothing:
production needs a login.

### Additions to the suggested contract

- **`eventId` and `requestId`** are created by the app and reused on every
  retry. A new one returns 201. A repeat returns 200 with the original result
  and `"replayed": true`, and stores nothing.
- **`occurredAt`** is when the employee tapped, not when the event arrived, as
  offline events arrive late. It must include an offset. The server works out
  the company date itself.
- **One error format:** `{"error": {"code", "message", "fields"}}`

| Status | Codes |
|---|---|
| 401 | `ADMIN_KEY_REQUIRED` |
| 400 | `INVALID_JSON`, `INVALID_MONTH` |
| 404 | `NOT_FOUND`, `EMPLOYEE_NOT_FOUND`, `LEAVE_NOT_FOUND` |
| 409 | `ATTENDANCE_ALREADY_EXISTS`, `IDEMPOTENCY_KEY_REUSED`, `EMPLOYEE_ALREADY_EXISTS`, `LEAVE_ALREADY_DECIDED` |
| 422 | `VALIDATION_FAILED`, `OUTSIDE_PERMITTED_AREA`, `CHECK_IN_REQUIRED`, `CHECK_OUT_BEFORE_CHECK_IN`, `EVENT_IN_FUTURE`, `LEAVE_START_IN_PAST`, `LEAVE_END_BEFORE_START`, `LEAVE_REASON_TOO_SHORT`, `LEAVE_BALANCE_EXCEEDED`, `LEAVE_OVERLAP`, `LEAVE_POLICY_BLOCKED` |
| 500, 504 | `SERVER_ERROR`, `GATEWAY_TIMEOUT` (simulated) |

## HR admin

An addition to the assignment. At startup the server prints a link such as
`http://127.0.0.1:8080/admin#key=...`. Open it in a browser to:

- approve or reject leave
- add and edit employees, including how far from the office each may check in
- set the office location

| Method | Path | Body |
|---|---|---|
| GET | `/admin/leave/requests` | All employees, pending first |
| POST | `/admin/leave/decision` | `employeeId`, `requestId`, `decision` (`approve`/`reject`) |
| GET, POST | `/admin/employees` | `id`, `name`, `department`, `radiusMetres` |
| PUT | `/admin/employees/<id>` | `name`, `department`, `radiusMetres` |
| GET, PUT | `/admin/office` | `name`, `latitude`, `longitude` |

Each request needs the key in an `X-Admin-Key` header. The key is new on every
start unless you pass `--admin-key`. One shared key is enough for a mock, but
production needs HR logins, roles and a record of who decided what.

Changes reach the app at its next refresh. Check-ins are judged by the settings
at the time they arrive, so an offline check-in can be rejected if HR moves the
office or reduces the range before it syncs.

## Scenarios

| Name | Applies to | Effect |
|---|---|---|
| `success` | all | Normal |
| `slow` | all | 3 s delay |
| `timeout_before_commit` | POST | Nothing saved; no answer for 15 s |
| `timeout_after_commit` | POST | Saved; no answer for 15 s |
| `server_error` | all | 500 |
| `duplicate_attendance` | attendance POST | Another device records it first, giving 409 |
| `leave_rejected` | leave POST | 422, though the request is valid |

`times` limits a scenario to the next N matching requests. `method` narrows it
to `GET` or `POST`. In PowerShell:

```powershell
$api = 'http://127.0.0.1:8080'
Invoke-RestMethod "$api/__admin/scenario" -Method Post -Body '{"name":"timeout_after_commit","times":1}'
Invoke-RestMethod "$api/__admin/state" | ConvertTo-Json -Depth 5
Invoke-RestMethod "$api/__admin/reset" -Method Post
```

`/__admin/state` lists every accepted event in arrival order, which is the
quickest way to confirm there are no duplicates.

The `/__admin` endpoints have no login. Anyone with your ngrok URL can use them,
which is acceptable only because the data is fake.
