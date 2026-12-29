# Urban AI — Postman Guide

The collection has 59 requests in 7 folders, in the same order the website uses them. Tokens and ids are saved automatically, so there is nothing to copy and paste. Every request has tests and a saved example response.

## 1. Set up

1. Start MySQL, the backend (port 8088) and the AI service (port 8000), or run everything with `docker compose up -d`.
2. In Postman, choose **Import** and select both files in this folder: `Urban.postman_collection.json` and `Urban.Local.postman_environment.json`.
3. Select the **Urban Local** environment, then fill in `adminUsername` and `adminPassword`.

| Environment variable | Meaning |
|---|---|
| `baseUrl` | Address of the backend: `http://localhost:8088`, or `http://localhost:3000` with Docker |
| `adminUsername`, `adminPassword` | An existing admin account. You fill these in |
| `testPassword`, `newTestPassword` | Passwords of the test accounts the collection creates |

Do not commit the environment file after writing a real password in it.

## 2. Send the requests

Send the folders in order, from 1 to 7: each one uses data created by the ones before it.

Four requests need a photo, chosen in the **Body** tab. Use JPG or PNG, up to 10 MB.

| Request | Photo |
|---|---|
| **Analyze a photo** | A clear problem: a pothole, garbage or a water leak |
| **Submit a report** | Exactly the same photo |
| **Check the repair photo** | The place after the repair |
| **Maintenance submits the repair** | The same photo of the place after the repair |

- Filters are in the **Params** tab, turned off. Turn on the ones you need.
- To see a saved response, open the arrow next to a request. Long lists are shortened to two items.
- Requests write to the database the backend is using. One full run adds a citizen, a report, a team, a maintenance account and a reviewer.

## 3. Accounts and tokens

| Account | API role | Login request | Token variable |
|---|---|---|---|
| Admin | `ADMIN` | Login as admin | `adminToken` |
| Citizen | `CITIZEN` | Login as citizen | `citizenToken` |
| Maintenance | `MAINTENANCE` | Login as maintenance | `maintenanceToken` |
| Reviewer | `WORKER` | Login as reviewer | `reviewerToken` |

A reviewer signs in with `role: "ADMIN"`.

## 4. All requests

### Folder 1: Login

Start here. Every login request saves its own token, so there is nothing to copy and paste.

| Request | Method and path | Signed in as | Status |
|---|---|---|---|
| List governorates | `GET /api/governorates` | Nobody | `200` |
| Login as admin | `POST /api/auth/login` | Nobody | `200` |
| Register a citizen | `POST /api/auth/register` | Nobody | `201` |
| Login as citizen | `POST /api/auth/login` | Nobody | `200` |

### Folder 2: Citizen reports

The citizen analyzes a photo and submits a report. The AI service must be running on port 8000.

| Request | Method and path | Signed in as | Status |
|---|---|---|---|
| Analyze a photo | `POST /api/ai/analyze-image` | Citizen | `200` |
| Submit a report | `POST /api/reports` | Citizen | `201` |
| My reports | `GET /api/reports/mine` | Citizen | `200` |
| Report details | `GET /api/reports/{reportCode}` | Citizen | `200` |

### Folder 3: Teams and people

Admins see and manage their own governorate only.

| Request | Method and path | Signed in as | Status |
|---|---|---|---|
| Create a team | `POST /api/admin/teams` | Admin | `201` |
| List teams | `GET /api/admin/teams` | Admin | `200` |
| Get a team | `GET /api/admin/teams/{teamId}` | Admin | `200` |
| Update a team | `PUT /api/admin/teams/{teamId}` | Admin | `200` |
| Create a maintenance account | `POST /api/admin/staff` | Admin | `201` |
| Create a reviewer | `POST /api/admin/staff` | Admin | `201` |
| List staff | `GET /api/admin/staff` | Admin | `200` |
| Team members | `GET /api/admin/teams/{teamId}/members` | Admin | `200` |
| Remove a member from the team | `DELETE /api/admin/teams/{teamId}/members/{maintenanceId}` | Admin | `204` |
| Add a member to the team | `PUT /api/admin/teams/{teamId}/members/{maintenanceId}` | Admin | `200` |
| Deactivate the account | `PATCH /api/admin/staff/{maintenanceId}/deactivate` | Admin | `204` |
| Activate the account | `PATCH /api/admin/staff/{maintenanceId}/activate` | Admin | `204` |
| List citizens | `GET /api/admin/citizens` | Admin | `200` |
| Citizen details | `GET /api/admin/citizens/{citizenUsername}` | Admin | `200` |
| Create an empty team | `POST /api/admin/teams` | Admin | `201` |
| Delete the empty team | `DELETE /api/admin/teams/{emptyTeamId}` | Admin | `204` |

### Folder 4: Repair cycle

The full life of one report. Send the requests in order, because each one needs the status set by the one before. Finish folders 2 and 3 first.

| Request | Method and path | Signed in as | Status |
|---|---|---|---|
| All reports (admin) | `GET /api/admin/reports` | Admin | `200` |
| Admin assigns the report | `POST /api/admin/reports/{reportId}/review` | Admin | `200` |
| Login as maintenance | `POST /api/auth/login` | Nobody | `200` |
| Team tasks | `GET /api/maintenance/tasks` | Maintenance | `200` |
| Maintenance starts the task | `POST /api/maintenance/tasks/{reportId}/start` | Maintenance | `200` |
| Maintenance returns the task | `POST /api/maintenance/tasks/{reportId}/resolution` | Maintenance | `200` |
| Login as reviewer | `POST /api/auth/login` | Nobody | `200` |
| Reviewer assigns it again | `POST /api/admin/reports/{reportId}/review` | Reviewer | `200` |
| Maintenance starts again | `POST /api/maintenance/tasks/{reportId}/start` | Maintenance | `200` |
| Check the repair photo | `POST /api/maintenance/tasks/{reportId}/repair-check` | Maintenance | `200` |
| Maintenance submits the repair | `POST /api/maintenance/tasks/{reportId}/resolution` | Maintenance | `200` |
| Admin sees the AI check | `GET /api/reports/{reportCode}` | Admin | `200` |
| Admin approves the repair | `POST /api/admin/reports/{reportId}/verify-repair` | Admin | `200` |
| Citizen confirms | `POST /api/reports/{reportId}/confirmation` | Citizen | `200` |
| Resolved reports | `GET /api/admin/reports/resolved` | Admin | `200` |

### Folder 5: Dashboards and notifications

The home page numbers for each role, the map and the notifications.

| Request | Method and path | Signed in as | Status |
|---|---|---|---|
| Citizen dashboard | `GET /api/dashboard/citizen` | Citizen | `200` |
| Admin dashboard | `GET /api/dashboard/admin` | Admin | `200` |
| Maintenance dashboard | `GET /api/dashboard/maintenance` | Maintenance | `200` |
| Hotspot map points | `GET /api/admin/reports/hotspots` | Admin | `200` |
| My notifications | `GET /api/notifications` | Citizen | `200` |
| Unread count | `GET /api/notifications/unread-count` | Citizen | `200` |
| Mark one as read | `PATCH /api/notifications/{notificationId}/read` | Citizen | `200` |
| Mark all as read | `PATCH /api/notifications/read-all` | Citizen | `200` |

### Folder 6: My account

The profile and the password.

| Request | Method and path | Signed in as | Status |
|---|---|---|---|
| My profile | `GET /api/users/me` | Citizen | `200` |
| Update my profile | `PATCH /api/users/me` | Citizen | `200` |
| Change my password | `PATCH /api/users/me/password` | Citizen | `200` |
| Forgot password | `POST /api/auth/forgot-password` | Nobody | `204` |

### Folder 7: Requests that must fail

Checks that the protection works. A passing test here means the server refused the request.

| Request | Method and path | Signed in as | Status |
|---|---|---|---|
| No token | `GET /api/users/me` | Nobody | `401` |
| Citizen opens an admin page | `GET /api/admin/teams` | Citizen | `403` |
| Reviewer opens the staff list | `GET /api/admin/staff` | Reviewer | `403` |
| Wrong password | `POST /api/auth/login` | Nobody | `401` |
| Register with missing data | `POST /api/auth/register` | Nobody | `400` |
| Report that does not exist | `GET /api/reports/UA-999999` | Admin | `404` |
| Confirm the same repair twice | `POST /api/reports/{reportId}/confirmation` | Citizen | `409` |
| Reset password with a bad link | `POST /api/auth/reset-password` | Nobody | `400` |

## 5. If something fails

| What you see | Reason |
|---|---|
| `401` on every request | The login request was not sent, or the token expired. Send folder 1 again |
| `400` on **Analyze a photo** | No photo was chosen, or it is not a JPG or PNG |
| `422` on **Analyze a photo** | The AI found no supported problem. Choose a clearer photo |
| `503` on **Analyze a photo** | The AI service is not running |
| `409` on **Submit a report** | A different photo was chosen, or the analysis was already used. Analyze the photo again |
| `409` in folder 4 | A request was sent out of order. Start again from folder 2 |

The full description of every field is in `docs/FRONTEND_API_CONTRACT.pdf`.
