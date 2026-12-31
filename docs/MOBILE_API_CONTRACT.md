# Urban API Contract — Flutter App

This document describes how the Urban AI Flutter app (`mobile/`) uses the backend: every request it sends, what it reads from each response, and which screen uses it. The app and the website share the same backend, accounts and data. The full list of backend endpoints, including filters the app does not use, is in the Frontend API contract.

## 1. Connection

| Setting | Value |
|---|---|
| API prefix | `/api` |
| Android emulator | `http://10.0.2.2:3000`, chosen by the app |
| Real phone | The address of the computer on the Wi-Fi, such as `http://192.168.1.5:3000` |
| App in a browser | The same address the app was opened from |
| Data format | JSON in UTF-8, with camelCase names |
| Longest wait | 120 seconds, because the AI can take a while |

The app uses the first address it finds, in this order:

1. The address saved from **Server address** on the sign in page. The app saves it only if `GET /api/governorates` answers there with a list.
2. The address given when the app was built: `--dart-define=API_URL=http://192.168.1.5:3000`.
3. The emulator address.

In a browser the app has no **Server address** button and uses `API_URL`, or the address it was opened from.

A phone can reach the server only when `WEB_ADDRESS=0.0.0.0` is set in `.env` and both are on the same Wi-Fi.

### The code

All requests go through `mobile/lib/core/api.dart`:

| Function | Use |
|---|---|
| `api(path, method, body)` | A normal JSON request |
| `apiWithPhoto(path, photo, fields, data)` | A multipart request with a photo, simple fields, and an optional JSON part named `data` |
| `apiAll(path)` | Reads every page of a paged list, 100 items at a time |

```dart
final report = await api('/reports/UA-1009');
await api('/admin/reports/9/verify-repair', method: 'POST', body: {'approved': true, 'note': ''});
```

Each one returns the decoded JSON, or throws an `ApiError` with the `status` and a `message` ready to show in the language of the app.

## 2. Session and roles

The app stores the whole sign in response on the phone and sends its token with every request:

```http
Authorization: Bearer <accessToken>
```

- When the app opens after `expiresAt`, it removes the session and shows the sign in page.
- A `401` on a request that had a token ends the session, and the sign in page says that it expired.
- Changing the password returns a new session. The app saves it, because the old token stops working.

| Role | Tab on the sign in page | Screens |
|---|---|---|
| `CITIZEN` | Citizen | Dashboard, new report, my reports, notifications, profile |
| `ADMIN` | Admin | Dashboard, reports, map, notifications, reports after resolve, citizens, workers, maintenance, teams, profile |
| `WORKER` | Admin | Dashboard, reports, map, notifications, reports after resolve, profile |
| `MAINTENANCE` | Maintenance | Dashboard, my tasks, notifications, profile |

A `WORKER` signs in with `role: "ADMIN"`. The app opens the right screens from `user.role` in the response.

## 3. Errors

Every error has this shape:

```json
{
  "status": 400,
  "message": "Request validation failed",
  "fieldErrors": { "mobile": "must match ..." },
  "timestamp": "2026-12-07T12:00:00"
}
```

`friendlyError` in `mobile/lib/core/friendly_error.dart` turns it into a clear message in English or Arabic. It looks for a known `message` first, then for `fieldErrors`, then uses the status.

| Status | Meaning in the app |
|---|---|
| `0` | Made by the app: the server did not answer, or took too long |
| `400` | Wrong or missing data |
| `401` | Wrong sign in details, or the session ended |
| `403` | The account is not allowed to do this |
| `404` | Not found |
| `409` | A conflict, such as a used email or a task a teammate already finished |
| `413` | The photo is too large |
| `422` | The AI refused the photo: no problem in it, not clear, or not a type we handle |
| `502`, `503` | The AI service gave no usable answer, or is not running |

## 4. Values

| Name | Values |
|---|---|
| Role | `CITIZEN`, `ADMIN`, `WORKER`, `MAINTENANCE` |
| Issue type | `GARBAGE_ACCUMULATION`, `WATER_LEAKAGE`, `ROAD_DAMAGE` |
| Priority | `LOW`, `MEDIUM`, `HIGH` |
| Report status | `UNDER_REVIEW`, `ASSIGNED`, `IN_PROGRESS`, `PENDING_VERIFICATION`, `AWAITING_CONFIRMATION`, `RESOLVED`, `RETURNED_TO_ADMIN`, `REJECTED` |
| AI verdict | `GENUINE`, `POSSIBLE_FAKE`, `NOT_VERIFIED` |
| AI repair decision | `LOOKS_FIXED`, `PROBLEM_STILL_VISIBLE`, `SAME_PHOTO`, `NEEDS_REVIEW` |

`mobile/lib/core/labels.dart` has the English and Arabic name of each value.

## 5. Shared rules

### Paged lists

A paged endpoint returns the items in `content`, with `page`, `size`, `totalElements`, `totalPages` and `last`. `apiAll` asks for `?page=0&size=100`, then the next pages until `last` is `true`. Search and filters then work on the phone, without new requests.

### Photos

The backend accepts only a real JPEG or PNG, at most 10 MB. The app turns every photo from the camera or the gallery into a JPEG with a longest side of 1280 pixels, and sends it as a part named `photo` with the type `image/jpeg`.

`photoUrl` and `afterPhotoUrl` can be a path such as `/uploads/abc.jpg`. The app then adds the server address before it. Photos need no token.

### Refresh

There are no push notifications. The app asks again while it is open: notifications every 15 seconds, and the map, the maintenance dashboard and the maintenance tasks every 10 seconds.

## 6. Accounts

| Request | Screen | Success |
|---|---|---|
| `GET /api/governorates` | Sign in, create account, new report | `200`, array of `id`, `nameEn`, `nameAr` |
| `POST /api/auth/login` | Sign in | `200`, the session |
| `POST /api/auth/register` | Create account | `201`; the user then signs in |
| `POST /api/auth/forgot-password` | Forgot password | `204`, whether or not the email has an account |
| `PATCH /api/users/me` | Profile | `200`, the user |
| `PATCH /api/users/me/password` | Profile | `200`, a new session |

The first four need no token. The email of a forgotten password opens the website, so the app has no page for choosing the new password.

### Sign in

```json
{ "username": "example.admin", "password": "ExamplePass123!", "role": "ADMIN", "governorateId": 1 }
```

The app sends `governorateId` for staff only. If a password that starts or ends with a space is refused, the app tries once more without the space.

```json
{
  "user": {
    "id": 1,
    "fullName": "Example Admin",
    "username": "example.admin",
    "nationalIdMasked": null,
    "email": "admin@example.com",
    "mobile": "01012345678",
    "role": "ADMIN",
    "governorate": { "id": 1, "nameEn": "Cairo", "nameAr": "القاهرة" },
    "team": null,
    "active": true
  },
  "accessToken": "<JWT>",
  "tokenType": "Bearer",
  "expiresAt": "2026-12-07T10:00:00Z"
}
```

### Create account

```json
{
  "fullName": "Example Citizen",
  "nationalId": "29901011234567",
  "email": "citizen@example.com",
  "mobile": "01012345678",
  "governorateId": 1,
  "username": "example.citizen",
  "password": "ExamplePass123!",
  "confirmPassword": "ExamplePass123!"
}
```

The app checks these rules before it sends the form: a national ID of 14 digits, a mobile number of 11 digits that starts with `01`, a username of 3 to 50 English letters, digits, dots or underscores, and a password of at least 8 characters.

### Profile

`PATCH /api/users/me` sends `fullName`, `email`, `mobile` and the unchanged `governorateId`. `PATCH /api/users/me/password` sends `currentPassword`, `newPassword` and `confirmPassword`.

## 7. Citizen

| Request | Screen | Success |
|---|---|---|
| `GET /api/dashboard/citizen` | Dashboard | `200` |
| `POST /api/ai/analyze-image` | New report, AI step | `200`, the analysis |
| `POST /api/reports` | New report, last step | `201`, the code of the report |
| `GET /api/reports/mine` | My reports | `200`, paged summaries |
| `GET /api/reports/{code}` | Report details | `200` |
| `POST /api/reports/{reportId}/confirmation` | Report details | `200` |

### Dashboard

`governorateName`, `governorate` (`newReports`, `beingFixed` and `resolutionRate` this month), `totalReports`, `inProgress`, `awaitingConfirmation`, `resolved`, `byStatus`, up to five `recentReports`, and `pendingConfirmation` (a report that waits for the citizen, or `null`).

### New report

A new report takes two requests. The first sends the photo to the AI, as `multipart/form-data`:

| Part | Contents |
|---|---|
| `photo` | The photo |
| `latitude`, `longitude` | The chosen place |
| `placeNote` | The landmark, title and description, joined with ` - ` |

```json
{
  "duplicate": false,
  "duplicateOfReportId": null,
  "possibleDuplicate": false,
  "detectedClass": "pothole",
  "issueType": "ROAD_DAMAGE",
  "confidence": 0.94,
  "severityScore": 95,
  "verdict": "NOT_VERIFIED",
  "priority": "HIGH",
  "priorityScore": 66.5,
  "analysisId": "82947261-13c1-449d-af6b-70982928e4af"
}
```

The second sends the same photo again, with a JSON part named `data`:

```json
{
  "analysisId": "82947261-13c1-449d-af6b-70982928e4af",
  "issueType": "ROAD_DAMAGE",
  "latitude": 30.0444,
  "longitude": 31.2357,
  "governorateId": 1,
  "district": "Cairo",
  "streetOrLandmark": "Tahrir Square, Cairo",
  "title": null,
  "description": null
}
```

```json
{
  "duplicate": false,
  "supportAdded": false,
  "code": "UA-1009",
  "status": "UNDER_REVIEW",
  "message": "Report submitted successfully."
}
```

- The analysis works once, for 15 minutes, with the same photo and place. After that the answer is `409`, and the photo has to be analyzed again.
- With `duplicate: true` no new report is made, and `code` is the code of the original report. `supportAdded` says whether the citizen was added to its supporters.

### Confirm a repair

This is open while the status is `AWAITING_CONFIRMATION`. The path uses the numeric `id` of the report, not its code.

```json
{ "confirmed": true, "stars": 4, "comment": "Thank you" }
```

`stars` is from 1 to 5 and is sent only when `confirmed` is `true`. With `confirmed: false` the report goes back to the admin.

## 8. Report data

Lists use the summary: `id`, `code`, `issueType`, `streetOrLandmark`, `district`, `status`, `priority`, `priorityScore`, `aiVerdict`, `supporters`, `citizenName`, `photoUrl`, `createdAt`, `latitude`, `longitude`.

All roles open a report with `GET /api/reports/{code}`. The app reads these fields:

| Field | Contents |
|---|---|
| `id`, `code`, `issueType`, `status`, `priority`, `priorityScore`, `citizenName` | As in the summary |
| `streetOrLandmark`, `latitude`, `longitude`, `description`, `photoUrl`, `createdAt` | The place, the photo and the time |
| `aiAssessment` | `confidence` from 0 to 1, and `severityScore` from 0 to 100 |
| `team` | `id`, `name`, `issueType`, or `null` |
| `resolution` | The last repair, or `null`: `afterPhotoUrl`, `note`, `aiRepairScore`, `aiDecision` |
| `timeline` | Oldest first: `status`, `note`, `changedByName`, `changedAt` |

`aiRepairScore` and `aiDecision` are always `null` for a citizen.

## 9. Admin and worker

| Request | Screen | Role |
|---|---|---|
| `GET /api/dashboard/admin` | Dashboard | Admin, worker |
| `GET /api/admin/teams` | Dashboard, review, teams | Admin, worker |
| `GET /api/admin/reports` | Reports | Admin, worker |
| `GET /api/admin/reports/resolved` | Reports after resolve | Admin, worker |
| `GET /api/admin/reports/hotspots` | Map | Admin, worker |
| `POST /api/admin/reports/{reportId}/review` | Report details | Admin, worker |
| `POST /api/admin/reports/{reportId}/verify-repair` | Report details | Admin, worker |
| `GET /api/admin/citizens` | Citizens | Admin |
| `GET /api/admin/citizens/{username}` | Citizen details | Admin |
| `GET /api/admin/staff` | Workers, maintenance, team members | Admin |
| `POST /api/admin/staff` | Add worker, add maintenance staff | Admin |
| `PATCH /api/admin/staff/{staffId}/activate` | Workers, maintenance | Admin |
| `PATCH /api/admin/staff/{staffId}/deactivate` | Workers, maintenance | Admin |
| `POST /api/admin/teams` | Add team | Admin |
| `GET /api/admin/teams/{teamId}` | Team details | Admin |
| `PUT /api/admin/teams/{teamId}/members/{staffId}` | Add members | Admin |
| `DELETE /api/admin/teams/{teamId}/members/{staffId}` | Remove from team | Admin |

The lists cover the governorate of the account, except the map, which covers all of them. The app makes the hotspots itself: 3 reports or more within 100 meters.

### Dashboard and lists

- Dashboard: `openReports`, `underReview`, `inProgress`, `pendingVerification`, `resolved`, `fakeOrFlagged`, `last7Days` (`date`, `count`), `byCategory`, `byStatus`, and up to five reports in `topPriority`.
- Resolved report: `code`, `issueType`, `streetOrLandmark`, `teamName`, `resolvedAt`, `stars`.
- Map point: `id`, `code`, `issueType`, `status`, `priority`, `streetOrLandmark`, `latitude`, `longitude`.
- Citizen: the user fields with `joinedAt` and `totalReports`. The details also have `resolved`, `rejected` and `reports`.

### Review a report

This is open while the status is `UNDER_REVIEW` or `RETURNED_TO_ADMIN`.

```json
{ "valid": true, "priority": "HIGH", "teamId": 1, "note": "Bring a barrier" }
```

To reject the report, the app sends `{ "valid": false, "note": "" }`. `note` has at most 255 characters.

### Verify a repair

This is open while the status is `PENDING_VERIFICATION`.

```json
{ "approved": true, "note": "" }
```

`true` asks the citizen to confirm, and `false` returns the task to the team.

### Add staff

```json
{
  "fullName": "Example Worker",
  "username": "example.worker",
  "email": "worker@example.com",
  "mobile": "01012345678",
  "password": "ExamplePass123!",
  "role": "MAINTENANCE",
  "teamId": 1
}
```

`role` is `WORKER`, `ADMIN` or `MAINTENANCE`. `teamId` is optional. It is sent for workers and maintenance, and the team must have the same `memberRole`.

### Teams

`POST /api/admin/teams` sends `name`, `memberRole` (`WORKER` or `MAINTENANCE`) and `issueType`. Only accounts with the team's `memberRole` can join it, and only `MAINTENANCE` teams get reports. A team has `id`, `name`, `issueType`, `memberRole`, `membersCount`, `activeTasks`, `averageRating` (or `null`) and `ratingsCount`. Adding a person who is in another team moves them. Removing a person keeps their account.

## 10. Maintenance

| Request | Screen | Success |
|---|---|---|
| `GET /api/dashboard/maintenance` | Dashboard | `200`; `409` if the account has no team |
| `GET /api/maintenance/tasks` | My tasks | `200`, array of summaries |
| `POST /api/maintenance/tasks/{reportId}/start` | Task details | `200`, the task is now `IN_PROGRESS` |
| `POST /api/maintenance/tasks/{reportId}/repair-check` | Task details | `200`, the opinion of the AI |
| `POST /api/maintenance/tasks/{reportId}/resolution` | Task details | `200` |

The dashboard has `teamName`, `newTasks`, `inProgress`, `awaitingVerification`, `completed`, `myRating` (or `null`) and `todayTasks`. The app asks for all the tasks once and splits them into its four tabs by status.

### Check a repair

When the team chooses the photo after the repair, the app sends it as the part `photo`. Nothing is saved.

```json
{ "aiDecision": "NEEDS_REVIEW", "aiRepairScore": 76.2 }
```

This is advice only. The team can submit whatever the answer is, and also when the AI is not running.

### Submit a repair

The request is `multipart/form-data` with a JSON part named `data`, and the `photo` part when the problem is fixed:

```json
{ "fixed": true, "note": "Filled the holes" }
```

`note` is required. With `fixed: false` no photo is sent, `note` is the reason, and the report goes back to the admin.

## 11. Notifications

| Request | Use | Success |
|---|---|---|
| `GET /api/notifications` | The list and the red number | `200`, the latest 50, newest first |
| `PATCH /api/notifications/{notificationId}/read` | Opening one | `200` |
| `PATCH /api/notifications/read-all` | Mark all as read | `200` |

Each one has `id`, `type`, `message`, `read`, `reportId`, `reportCode` and `createdAt`. A tap opens the report of `reportCode`. `message` comes from the backend in English.

## 12. Report lifecycle

```text
UNDER_REVIEW --admin assigns--> ASSIGNED --team accepts--> IN_PROGRESS
IN_PROGRESS --team submits--> PENDING_VERIFICATION
PENDING_VERIFICATION --admin accepts--> AWAITING_CONFIRMATION
AWAITING_CONFIRMATION --citizen confirms--> RESOLVED
```

The admin can also reject a report (`REJECTED`) or return a repair to the team (`IN_PROGRESS`). A team that cannot fix the problem, or a citizen who does not confirm, sends the report back to the admin (`RETURNED_TO_ADMIN`).

## 13. Other services

The app also calls these directly, without the backend:

| Service | Use |
|---|---|
| `https://tiles.openfreemap.org` | The map, the same one the website uses |
| `https://tile.openstreetmap.org` | Plain map pictures, only when the first one cannot be downloaded |
| `https://nominatim.openstreetmap.org` | Searching for a place in Egypt, and the address and governorate of a chosen point |
