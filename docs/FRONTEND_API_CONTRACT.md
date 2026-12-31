# Urban API Contract — Frontend Handoff

This document describes the API that is **currently implemented** in the Urban Spring Boot backend. It is intended for frontend integration and manual Postman checks. It does not promise endpoints that are only planned.

## 1. Connection and conventions

| Setting | Value |
|---|---|
| Local base URL | `http://localhost:8088` |
| API prefix | `/api` |
| JSON request header | `Content-Type: application/json` |
| JSON response header | `Accept: application/json` |
| Authentication | JWT Bearer token, except public endpoints listed below |
| Pagination | Zero-based `page`; `size` from 1 to 100; default `page=0`, `size=20` (`size=100` for `GET /api/admin/staff`) |

Use camelCase JSON fields. Enum values are sent as their exact uppercase names. Do not include the `Bearer ` prefix inside the token value in Postman; Postman adds it when Bearer Token auth is selected.

```http
Authorization: Bearer <accessToken>
```

### Public endpoints

- `POST /api/auth/register`
- `POST /api/auth/login`
- `POST /api/auth/forgot-password`
- `POST /api/auth/reset-password`
- `GET /api/governorates`
- `GET /uploads/**` for uploaded images

All other API routes require authentication. Role-specific routes are listed below. `GET /api/reports/{code}` requires authentication and also checks whether the caller may view that report.

### Authentication and roles

`POST /api/auth/login` returns an `accessToken`, `tokenType`, and `expiresAt`. Send the access token on subsequent protected requests. Tokens last 12 hours by default (7 days in the development profile); use `expiresAt`. An inactive user cannot sign in, and deactivating an account or changing its password or role ends its earlier tokens.

| Role | Protected route groups |
|---|---|
| `CITIZEN` | `POST /api/ai/analyze-image`, `POST /api/reports`, `/api/reports/mine`, `/api/reports/{reportId}/confirmation`, `/api/dashboard/citizen` |
| `ADMIN` | `/api/admin/**`, `/api/dashboard/admin` |
| `WORKER` | `/api/admin/reports/**`, `/api/dashboard/admin`, `GET /api/admin/teams` |
| `MAINTENANCE` | `/api/maintenance/**`, `/api/dashboard/maintenance` |
| Any authenticated role | `/api/users/me/**`, `/api/notifications/**`, `/api/reports/{code}` (subject to report-level authorization) |

A `WORKER` reviews reports like an admin and signs in with `role: "ADMIN"`, but cannot manage teams, staff or citizens.

The admin APIs are scoped to the admin's governorate, except the hotspot map, which covers all governorates. A maintenance worker can access only tasks assigned to their team. Report details are visible to the report's citizen, an admin or worker in the report's governorate, or a maintenance worker assigned to the report's team.

## 2. Common response shapes

### Paginated response

Endpoints that return `PageResponse<T>` use this shape. `content` contains the endpoint's objects; an empty result is `content: []`, not an error.

```json
{
  "content": [],
  "page": 0,
  "size": 20,
  "totalElements": 0,
  "totalPages": 0,
  "last": true
}
```

### Error response

API and Spring Security errors use `ApiError`. Validation errors populate `fieldErrors`; security errors normally return an empty map.

```json
{
  "status": 400,
  "message": "Request validation failed",
  "fieldErrors": { "mobile": "must match ..." },
  "timestamp": "2026-12-07T12:00:00"
}
```

Common statuses: `400` invalid request/validation/pagination/enum, `401` missing or invalid authentication, `403` wrong role or out-of-scope resource, `404` missing resource, `409` state/uniqueness conflict, `413` oversized image, `422` a rejected photo (it shows a problem we do not handle, no problem, or one that is not clear; `message` says which, and nothing is saved), `500` unexpected server error, `502` an unusable AI answer, and `503` AI service unavailable. `422`, `502` and `503` come from `POST /api/ai/analyze-image`.

## 3. Enum values

| Enum | Values |
|---|---|
| `UserRole` | `CITIZEN`, `ADMIN`, `WORKER`, `MAINTENANCE` |
| `IssueType` | `GARBAGE_ACCUMULATION`, `WATER_LEAKAGE`, `ROAD_DAMAGE` |
| `Priority` | `LOW`, `MEDIUM`, `HIGH` |
| `AiVerdict` | `GENUINE`, `POSSIBLE_FAKE`, `NOT_VERIFIED` |
| `ReportStatus` | `UNDER_REVIEW`, `ASSIGNED`, `IN_PROGRESS`, `PENDING_VERIFICATION`, `AWAITING_CONFIRMATION`, `RESOLVED`, `RETURNED_TO_ADMIN`, `REJECTED` |
| `RepairCheck` (`resolution.aiDecision`) | `LOOKS_FIXED`, `PROBLEM_STILL_VISIBLE`, `SAME_PHOTO`, `NEEDS_REVIEW` |
| `NotificationType` | `NEW_REPORT`, `REPORT_ASSIGNED`, `REPORT_REJECTED`, `WORK_STARTED`, `TASK_RETURNED`, `REPAIR_READY_FOR_VERIFICATION`, `REPAIR_RETURNED`, `REPAIR_AWAITING_CONFIRMATION`, `REPAIR_CONFIRMED`, `REPAIR_NOT_CONFIRMED` |
| `TaskTab` | `NEW`, `IN_PROGRESS`, `AWAITING_VERIFICATION`, `COMPLETED` |

`TaskTab` maps to statuses as follows: `NEW` → `ASSIGNED`; `IN_PROGRESS` → `IN_PROGRESS`; `AWAITING_VERIFICATION` → `PENDING_VERIFICATION` and `AWAITING_CONFIRMATION`; `COMPLETED` → `RESOLVED`.

## 4. Endpoint catalog

### Authentication and governorates

| Method and path | Access | Success |
|---|---|---|
| `GET /api/governorates` | Public | `200`, array of governorates sorted by English name |
| `POST /api/auth/register` | Public | `201`, creates a citizen |
| `POST /api/auth/login` | Public | `200`, user and JWT |
| `POST /api/auth/forgot-password` | Public | `204` whether or not the email has an account; body `email`; at most one email per account per minute |
| `POST /api/auth/reset-password` | Public | `204`; body `token`, `newPassword`, `confirmPassword`; an invalid, used or expired link returns `400` |
| `POST /api/ai/analyze-image` | Citizen | `200`, image analysis and one-time `analysisId`; multipart `photo`, `latitude`, `longitude`, optional `placeNote` |
| `POST /api/reports` | Citizen | `201`, report code and status; multipart form with JSON `data` and `photo` parts |

#### Analyze a photo — `POST /api/ai/analyze-image`

Send `multipart/form-data` with `photo`, `latitude` (-90 to 90) and `longitude` (-180 to 180). The optional `placeNote` (up to 1000 characters) is what the citizen wrote about the place: landmark, title and description. The photo must be a real JPEG or PNG, at most 10 MB and 25 million pixels; it is checked before the AI runs, and any other file returns `400`. The website lets users choose any image type their browser can open, plus iPhone HEIC photos, up to 50 MB, and converts it to a small JPEG (longest side 1280 pixels) before sending it. Any other client must do the same conversion.

```json
{
  "duplicate": false,
  "duplicateOfReportId": null,
  "possibleDuplicate": false,
  "detectedClass": "pothole",
  "issueType": "ROAD_DAMAGE",
  "confidence": 0.5266163945198059,
  "severityScore": 85,
  "verdict": "NOT_VERIFIED",
  "priority": "HIGH",
  "priorityScore": 60.5,
  "analysisId": "82947261-13c1-449d-af6b-70982928e4af"
}
```

- `duplicate: true` means the AI is sure this problem already has an open report; `duplicateOfReportId` is its id.
- `possibleDuplicate: true` means the AI is not sure. The report can still be submitted.
- `confidence` is from 0 to 1. `severityScore` and `priorityScore` are from 0 to 100. Confidence is how sure the AI is about the problem type; severity depends on the type, its size in the photo and nearby vital places such as hospitals, schools, mosques, churches, stadiums, fuel stations, banks, factories, bridges and highways.
- `severityScore` is 60, 80 or 85, and from 90 to 98 near a vital place. The website shows it out of 100. Older reports can have other values.
- Keep `analysisId` for the next step.

#### Submit a report — `POST /api/reports`

Send `multipart/form-data` with the same `photo` and a JSON part named `data` (`application/json`):

| Field in `data` | Required | Rules |
|---|---|---|
| `analysisId` | Yes | From the photo analysis |
| `issueType` | Yes | `IssueType`; the report is saved with the type the AI detected |
| `latitude`, `longitude` | Yes | The same values used in the analysis |
| `governorateId` | Yes | An existing governorate |
| `district` | Yes | Up to 100 characters |
| `streetOrLandmark` | Yes | Up to 255 characters |
| `title` | No | Up to 150 characters |
| `description` | No | Up to 500 characters |

The analysis is bound to the citizen, the photo and the coordinates. It expires after 15 minutes and can be used once; otherwise the response is `409` and the photo must be analyzed again.

```json
{
  "duplicate": false,
  "supportAdded": false,
  "code": "UA-1009",
  "status": "UNDER_REVIEW",
  "message": "Report submitted successfully."
}
```

A confirmed duplicate does not create a new report. The response has `duplicate: true` with the `code` and `status` of the original report. `supportAdded` is `true` when this citizen was added as a supporter, or `false` when they had already reported or supported it. Resolved and rejected reports are never treated as the original.

#### Register a citizen — `POST /api/auth/register`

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

`nationalId` must contain 14 digits. `mobile` must match `01XXXXXXXXX`. `username` allows 3–50 letters, digits, dots, or underscores. Password length is 8–100 characters and the confirmation must match. A username, email or national ID already in use returns `409`. This public endpoint always creates a `CITIZEN`; it cannot create an admin or maintenance account.

#### Password reset

The emailed link opens `{FRONTEND_URL}/reset-password#<token>`, works once and expires after 30 minutes. Set `SPRING_MAIL_HOST`, `SPRING_MAIL_PORT`, `SPRING_MAIL_USERNAME`, `SPRING_MAIL_PASSWORD`, `MAIL_FROM` and `FRONTEND_URL` to send real email (most providers also need `SPRING_MAIL_PROPERTIES_MAIL_SMTP_AUTH=true` and `SPRING_MAIL_PROPERTIES_MAIL_SMTP_STARTTLS_ENABLE=true`). Without a mail host, the link is written to the backend log outside the `prod` profile.

#### Login — `POST /api/auth/login`

```json
{
  "username": "example.citizen",
  "password": "ExamplePass123!",
  "role": "CITIZEN",
  "governorateId": 1
}
```

`governorateId` is optional; if provided, it must match the account. A wrong username/password/role/governorate returns `401` with a generic credentials error.

```json
{
  "user": { "id": 1, "fullName": "Example Citizen", "username": "example.citizen", "role": "CITIZEN" },
  "accessToken": "<JWT>",
  "tokenType": "Bearer",
  "expiresAt": "2026-12-07T10:00:00Z"
}
```

The abbreviated `user` above is illustrative; see **User response** below for the full shape.

### User profile

| Method and path | Access | Success |
|---|---|---|
| `GET /api/users/me` | Any authenticated role | `200 UserResponse` |
| `PATCH /api/users/me` | Any authenticated role | `200 UserResponse` |
| `PATCH /api/users/me/password` | Any authenticated role | `200`, same body as login; replace the stored token, because every earlier token stops working |

Profile update body:

```json
{
  "fullName": "Updated Name",
  "email": "updated@example.com",
  "mobile": "01012345678",
  "governorateId": 1
}
```

Citizens can change governorate. Staff accounts must keep their current governorate; a staff request to change it returns `403`. An email used by another account returns `409`.

Password change body:

```json
{
  "currentPassword": "ExamplePass123!",
  "newPassword": "NewExamplePass123!",
  "confirmPassword": "NewExamplePass123!"
}
```

The new password must be 8–100 characters, match its confirmation, differ from the current password, and the current password must be correct.

#### User response

```json
{
  "id": 1,
  "fullName": "Example Citizen",
  "username": "example.citizen",
  "nationalIdMasked": "299********567",
  "email": "citizen@example.com",
  "mobile": "01012345678",
  "role": "CITIZEN",
  "governorate": { "id": 1, "nameEn": "Cairo", "nameAr": "القاهرة" },
  "team": null,
  "active": true
}
```

`nationalIdMasked` and `team` may be `null`; citizens have no team. Workers and maintenance users receive a team summary when assigned to a team.

### Citizen reports and confirmation

| Method and path | Access | Success |
|---|---|---|
| `GET /api/reports/mine` | `CITIZEN` | `200 PageResponse<ReportSummaryResponse>` |
| `GET /api/reports/{code}` | Authenticated; report-level access check | `200 ReportDetailsResponse` |
| `POST /api/reports/{reportId}/confirmation` | `CITIZEN` | `200 ConfirmationResponse` |

#### Citizen report filters — `GET /api/reports/mine`

| Query parameter | Type | Meaning |
|---|---|---|
| `status` | `ReportStatus` | Exact report status |
| `issueType` | `IssueType` | Exact report category |
| `search` | string | Partial match on report code, street/landmark, or district |
| `page` | integer, default `0` | Zero-based page |
| `size` | integer, default `20`, max `100` | Page size |

Example: `/api/reports/mine?status=RESOLVED&issueType=ROAD_DAMAGE&search=bridge&page=0&size=10`.

#### Confirm a repair — `POST /api/reports/{reportId}/confirmation`

```json
{ "confirmed": true, "stars": 5, "comment": "Thank you" }
```

`confirmed` is required. When `confirmed=true`, `stars` is required and must be 1–5. `comment` is optional and up to 500 characters. Confirmation is allowed only for the citizen who owns a report whose latest repair is awaiting confirmation. A report can be confirmed only once for that repair. `confirmed=false` returns the report to admin review and does not require stars.

`ConfirmationResponse` fields: `confirmed`, `stars` (nullable), `comment` (nullable), `confirmedAt`.

#### Report summary fields

`ReportSummaryResponse` includes `id`, `code`, `issueType`, `streetOrLandmark`, `district`, `status`, `priority`, `priorityScore`, `aiVerdict`, `supporters`, `citizenName`, `photoUrl`, `createdAt`, `latitude`, and `longitude`.

`supporters` is the current duplicate/support count (the initial report count starts at 1). Use `createdAt` as the report creation date.

#### Report details fields

| Field | Contents |
|---|---|
| `id`, `code`, `issueType`, `status`, `priority`, `priorityScore`, `supporters`, `citizenName` | As in the summary |
| `governorate` | `id`, `nameEn`, `nameAr` |
| `district`, `streetOrLandmark`, `latitude`, `longitude` | Location |
| `title`, `description` | Nullable |
| `photoUrl`, `createdAt` | Photo and submission time |
| `durationMinutes` | Minutes from submission until the report was resolved, or until now |
| `aiAssessment` | `detectedClass`, `mappedCategory`, `confidence`, `severityScore`, `verdict` |
| `team` | Nullable: `id`, `name`, `issueType` |
| `resolution` | Nullable: `afterPhotoUrl`, `note`, `aiChangeScore`, `aiRepairScore`, `aiDecision`, `submittedByName`, `submittedAt` |
| `confirmation` | Nullable: `ConfirmationResponse` |
| `timeline` | Array, oldest first: `status`, `note` (nullable), `changedByName`, `changedAt` |

`team`, `resolution` and `confirmation` are `null` until the report reaches that stage. `aiChangeScore`, `aiRepairScore` and `aiDecision` are always `null` for `CITIZEN`.

### Notifications

| Method and path | Access | Success |
|---|---|---|
| `GET /api/notifications` | Any authenticated role | `200`, array of notifications |
| `GET /api/notifications/unread-count` | Any authenticated role | `200`, integer |
| `PATCH /api/notifications/{notificationId}/read` | Any authenticated role; own notification only | `200 NotificationResponse` |
| `PATCH /api/notifications/read-all` | Any authenticated role | `200`, integer count updated |

Notification response fields: `id`, `type`, `message`, `read`, `reportId`, `reportCode`, `createdAt`. `type` is a `NotificationType`. The list has the latest 50 notifications, newest first, and is not paginated.

### Dashboards

| Method and path | Role | Response |
|---|---|---|
| `GET /api/dashboard/citizen` | `CITIZEN` | `CitizenDashboardResponse` |
| `GET /api/dashboard/admin` | `ADMIN`, `WORKER` | `AdminDashboardResponse` |
| `GET /api/dashboard/maintenance` | `MAINTENANCE` | `MaintenanceDashboardResponse` |

- Citizen dashboard: `governorateName`, `governorate` (this month in the citizen's governorate: `newReports`, `beingFixed`, `resolutionRate` as a percentage), `totalReports`, `inProgress`, `awaitingConfirmation`, `resolved`, `byStatus`, up to five `recentReports`, and `pendingConfirmation` (nullable).
- Admin dashboard: `openReports`, `underReview`, `inProgress`, `pendingVerification`, `resolved`, `fakeOrFlagged`, `last7Days` (array of `date` and `count`), `byCategory`, `byStatus`, and `topPriority` (up to five reports). Dates use the Cairo timezone.
- Maintenance dashboard: `teamName`, `newTasks`, `inProgress`, `awaitingVerification`, `completed`, `myRating` (the team's average, nullable), and `todayTasks`.

### Admin report operations

| Method and path | Access | Success |
|---|---|---|
| `GET /api/admin/reports` | `ADMIN`, `WORKER`; own governorate | `200 PageResponse<ReportSummaryResponse>` |
| `POST /api/admin/reports/{reportId}/review` | `ADMIN`, `WORKER`; own governorate | `200 ReportSummaryResponse` |
| `POST /api/admin/reports/{reportId}/verify-repair` | `ADMIN`, `WORKER`; own governorate | `200 ReportSummaryResponse` |
| `GET /api/admin/reports/resolved` | `ADMIN`, `WORKER`; own governorate | `200 PageResponse<ResolvedReportResponse>` |
| `GET /api/admin/reports/hotspots` | `ADMIN`, `WORKER`; all governorates | `200`, array of map points |

Resolved report fields: `code`, `issueType`, `streetOrLandmark`, `teamName`, `resolvedAt`, `stars` (nullable). Map point fields: `id`, `code`, `issueType`, `status`, `priority`, `streetOrLandmark`, `latitude`, `longitude`.

#### Admin report filters — `GET /api/admin/reports`

| Query parameter | Type | Search behavior |
|---|---|---|
| `search` | string | Partial match on code, title, description, district, street/landmark, or citizen name |
| `status` | `ReportStatus` | Exact match |
| `priority` | `Priority` | Exact match |
| `aiVerdict` | `AiVerdict` | Exact match |
| `issueType` | `IssueType` | Exact match |
| `page`, `size` | integers | Standard pagination; defaults `0` and `20`, max size `100` |

Example: `/api/admin/reports?status=UNDER_REVIEW&priority=HIGH&issueType=ROAD_DAMAGE&page=0&size=20`.

#### Review a report

```json
{ "valid": true, "priority": "HIGH", "teamId": 1, "note": "Assigned for repair" }
```

`valid` is required. For `valid=true`, both `priority` and `teamId` are required; the team must belong to the report's governorate and be a `MAINTENANCE` team. For `valid=false`, the report is rejected and `priority`/`teamId` are not required. Review is accepted only while the report is `UNDER_REVIEW` or `RETURNED_TO_ADMIN`. `note` is optional and up to 255 characters.

#### Verify a repair

```json
{ "approved": true, "note": "Repair verified" }
```

`approved` is required. This operation is accepted only when status is `PENDING_VERIFICATION`. Approval moves the report to `AWAITING_CONFIRMATION`; rejection returns it to `IN_PROGRESS`. `note` is optional and up to 255 characters.

### Admin teams and staff

| Method and path | Access | Success |
|---|---|---|
| `GET /api/admin/teams` | `ADMIN`, `WORKER`; own governorate | `200`, array of teams |
| `POST /api/admin/teams` | `ADMIN` | `201 TeamResponse` |
| `GET /api/admin/teams/{teamId}` | `ADMIN`, own governorate | `200 TeamResponse` |
| `PUT /api/admin/teams/{teamId}` | `ADMIN`, own governorate | `200 TeamResponse` |
| `DELETE /api/admin/teams/{teamId}` | `ADMIN`, own governorate | `204`; `409` if staff or assignment history exists |
| `GET /api/admin/staff` | `ADMIN`, own governorate | `200 PageResponse<UserResponse>` |
| `POST /api/admin/staff` | `ADMIN` | `201 UserResponse` |
| `GET /api/admin/citizens` | `ADMIN`, own governorate | `200 PageResponse<AdminCitizenResponse>`: user fields plus `joinedAt` (nullable), `totalReports` |
| `GET /api/admin/citizens/{username}` | `ADMIN`, own governorate | `200 AdminCitizenDetailsResponse`: the citizen, `joinedAt`, `totalReports`, `resolved`, `rejected`, and `reports` (array of summaries) |
| `GET /api/admin/teams/{teamId}/members` | `ADMIN`, own governorate | `200 PageResponse<UserResponse>` |
| `PUT /api/admin/teams/{teamId}/members/{staffId}` | `ADMIN`, own governorate | `200 UserResponse`; also moves the person out of their old team. `400` if their role is not the team's `memberRole` |
| `DELETE /api/admin/teams/{teamId}/members/{staffId}` | `ADMIN`, own governorate | `204`; the account stays without a team. `409` if the worker is not in this team |
| `PATCH /api/admin/staff/{staffId}/deactivate` | `ADMIN`, own governorate | `204` |
| `PATCH /api/admin/staff/{staffId}/activate` | `ADMIN`, own governorate | `204` |

#### Team request and response

Team create/update body:

```json
{ "name": "Road Maintenance Team", "memberRole": "MAINTENANCE", "issueType": "ROAD_DAMAGE" }
```

`memberRole` is `WORKER` or `MAINTENANCE`, and only accounts with that role can join the team. When it is left out, a new team is `MAINTENANCE` and an existing one keeps its role. Changing it returns `409` once the team has members or report history. Only a `MAINTENANCE` team can be assigned a report.

`TeamResponse` fields: `id`, `name`, `issueType`, `memberRole`, `membersCount`, `activeTasks`, `averageRating` (nullable), `ratingsCount`. Team names must be unique within a governorate (case-insensitive). `activeTasks` counts current assignments in `ASSIGNED`, `IN_PROGRESS`, or `PENDING_VERIFICATION`.

#### Staff filters

`GET /api/admin/staff` accepts `role`, `search`, `page`, and `size`. `role` may be `ADMIN`, `WORKER` or `MAINTENANCE`; `CITIZEN` returns `400`. `search` matches full name, username, or mobile. Active and inactive staff are both returned; use the `active` field to tell them apart, because there is no `active` query filter.

`GET /api/admin/citizens` accepts `search`, `active`, `page`, and `size`. `active` accepts `true` or `false`; omit it to include both states. Search matches full name, username, mobile, or email.

An admin sees citizens who live in their governorate, and any citizen who reported or supported a problem in it, even if they live elsewhere. The reports and totals in both responses cover the admin's governorate only.

`GET /api/admin/teams/{teamId}/members` accepts `search`, `active`, `page`, and `size`. Search matches full name, username, or email. Omit `active` to include both active and inactive members.

#### Create a staff account

```json
{
  "fullName": "Maintenance Worker",
  "username": "worker.one",
  "email": "worker@example.com",
  "mobile": "01012345678",
  "password": "WorkerPass123!",
  "role": "MAINTENANCE",
  "teamId": 1,
  "governorateId": 1
}
```

`role` must be `ADMIN`, `WORKER` or `MAINTENANCE`. `WORKER` and `MAINTENANCE` may have the `teamId` of a team with the same `memberRole`, or join a team later; `ADMIN` must not have one. A maintenance worker without a team sees no tasks, and their dashboard returns `409`. A username or email already in use returns `409`. `governorateId` is optional but, when supplied, must match the logged-in admin's governorate. The team's governorate must also match. Public registration does not create staff; an initial admin must be provisioned outside the public registration flow.

### Maintenance tasks

| Method and path | Access | Success |
|---|---|---|
| `GET /api/maintenance/tasks` | `MAINTENANCE` | `200`, array of report summaries |
| `POST /api/maintenance/tasks/{reportId}/start` | `MAINTENANCE`, assigned team only | `200 ReportSummaryResponse` |
| `POST /api/maintenance/tasks/{reportId}/repair-check` | `MAINTENANCE`, assigned team only | `200 RepairCheckResponse` |
| `POST /api/maintenance/tasks/{reportId}/resolution` | `MAINTENANCE`, assigned team only | `200 ReportSummaryResponse` |

`GET /api/maintenance/tasks` accepts optional `tab` with values `NEW`, `IN_PROGRESS`, `AWAITING_VERIFICATION`, or `COMPLETED`. Omit `tab` to return tasks across all supported statuses. Results are limited to the worker's team, and all its members share the same tasks. When one member starts, finishes or returns a task, the others get a notification. Submitting a task that a teammate already finished returns `409`.

`POST .../{reportId}/start` changes an `ASSIGNED` report to `IN_PROGRESS`. Calling it again while already `IN_PROGRESS` returns the current summary. Other statuses return `409`.

#### Check the after photo before submitting — multipart form data

`POST .../{reportId}/repair-check` takes one `photo` part (JPEG or PNG, at most 10 MB). The AI compares it with the citizen's photo and returns:

```json
{"aiDecision": "LOOKS_FIXED", "aiRepairScore": 97.7}
```

`aiRepairScore` is an estimate of how much of the problem is gone, from 0 to 100. It is `null` when the AI cannot measure it. Nothing is saved, and the team can submit whatever the result is. The report must be `IN_PROGRESS`, otherwise `409`. When the AI service is not running, the answer is `503`.

#### Submit a repair — multipart form data

Send `multipart/form-data` with these parts:

| Part | Type | Required | Contents |
|---|---|---|---|
| `data` | JSON text part (`application/json`) | Yes | `{"fixed": true, "note": "Repair completed"}` |
| `photo` | File | Required when `fixed=true` | JPEG or PNG image, at most 10 MB |

`fixed` and a nonblank `note` of up to 2,000 characters are required. A valid photo is also required when `fixed=true`. When `fixed=false`, `note` is the reason (the timeline keeps its first 255 characters), the report becomes `RETURNED_TO_ADMIN` and no photo is stored. After the repair is saved, the AI service compares the before and after photos. Admins, workers and the maintenance team then see `resolution.aiDecision` (`LOOKS_FIXED`, `PROBLEM_STILL_VISIBLE`, `SAME_PHOTO` or `NEEDS_REVIEW`), `resolution.aiRepairScore` (0–100, how much of the problem is gone) and `resolution.aiChangeScore` (0–100, how different the photos are) in the report details. All are `null` for citizens, and when the AI service was unavailable. The result is advice only and never changes the report status. Uploaded image URLs use `/uploads/{generated-file-name}`.

## 5. Report lifecycle (current backend behavior)

```text
UNDER_REVIEW --admin accepts--> ASSIGNED --worker starts--> IN_PROGRESS
IN_PROGRESS --worker submits fixed repair--> PENDING_VERIFICATION
PENDING_VERIFICATION --admin approves--> AWAITING_CONFIRMATION
AWAITING_CONFIRMATION --citizen confirms--> RESOLVED
```

Other supported transitions: admin rejects review → `REJECTED`; worker reports not fixed → `RETURNED_TO_ADMIN`; admin rejects verification → `IN_PROGRESS`; citizen does not confirm → `RETURNED_TO_ADMIN`.

## 6. Remaining integration notes

These items are intentionally listed so the frontend does not integrate against a guessed API:

1. **AI service runtime:** without Docker, the Python dependencies must be installed separately. `docker compose up -d` installs and starts everything.
2. **Shared image storage:** for duplicate and repair checks, the backend sends the AI service absolute paths in its upload directory. Spring and FastAPI must run on the same machine or share that directory at the same absolute path. `compose.yaml` does this with the `photos` volume.
3. **Hotspots:** the admin reports hotspot endpoint returns report points; the map currently clusters those points in the frontend. It does not call the AI `/ai/hotspots` endpoint yet.
4. **CORS:** `localhost` and `127.0.0.1` on ports 5173 and 4200 are allowed by default. In Docker the website and the API share `http://localhost:3000`, so CORS is not needed. Set `CORS_ALLOWED_ORIGINS` (separated by commas) to allow other addresses. The Vite dev server also proxies `/api` and `/uploads` to `localhost:8088`.
5. **OpenAPI/Swagger:** the project does not include it. This document and the Postman collection describe the API. The AI service has its own document, `AI_API_CONTRACT`.
6. **Admin bootstrap:** public registration creates citizens only. The initial admin account must be provisioned separately; there is no public admin-registration endpoint.

Submitted reports are stored in the database and appear in citizen report lists and dashboards. Their AI verdict remains `NOT_VERIFIED` pending a separate authenticity-verification model.

## 7. Frontend implementation notes

- Treat `team`, `nationalIdMasked`, `averageRating`, `myRating`, `joinedAt`, `resolution`, `confirmation`, and `pendingConfirmation` as nullable where shown.
- Empty lists are valid successful responses. Do not treat an empty `content` array as an API failure.
- Preserve the page metadata (`page`, `size`, `totalElements`, `totalPages`, `last`) for list navigation.
- Use the `code` returned by report summaries for `GET /api/reports/{code}`. Use the numeric report `id` for review, maintenance, and confirmation routes as their paths declare.
- Check HTTP status before parsing a body; `204` responses have no body.
- Keep access tokens out of logs and user-visible error messages.
