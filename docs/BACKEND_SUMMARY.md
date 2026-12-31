# Urban AI — Backend Summary

This describes the backend as it is **implemented today**. Every request and response is documented in `FRONTEND_API_CONTRACT`.

## 1. Basics

| Item | Value |
|---|---|
| Language and framework | Java 21 with Spring Boot |
| Database | MySQL 8 through Spring Data JPA / Hibernate |
| Local address | `http://localhost:8088` |
| Path prefix | `/api` |
| Authentication | JWT Bearer token, valid for 12 hours (7 days in development) |
| AI service | Separate FastAPI service at `http://127.0.0.1:8000` |

### How a request travels

```text
React  -->  Controller  -->  Service  -->  Repository  -->  MySQL
                                |
                                +-->  AI service (FastAPI)
                                |
                                +-->  Backblaze B2 (photos)
```

All code is in `backend/src/main/java/com/example/urban`.

| Package | Responsibility |
|---|---|
| `controller` | Receives the request and validates the shape of its data |
| `service` | Business rules: permissions, report statuses, notifications, calls to the AI |
| `repository` | Reads from and writes to the database |
| `entity` | The database tables |
| `dto` and `mapper` | The data sent to the website, without passwords or full national IDs |
| `security` | Tokens and which role can open which path |
| `exception` | Turns every error into the same JSON shape |

## 2. Roles

| Role | What they can do |
|---|---|
| `CITIZEN` | Analyze a photo, submit a report, follow their reports, confirm and rate the repair |
| `ADMIN` | Review the reports of their governorate, manage teams and accounts, check repairs |
| `WORKER` | Review reports and check repairs like an admin, without managing teams or accounts |
| `MAINTENANCE` | Start their team's tasks, submit a repair with a photo, or return a task with a reason |

Admins only manage their own governorate, and maintenance staff only see their own team's tasks. Registering on the website always creates a citizen.

## 3. Report life cycle

| Step | Who | Status afterwards |
|---|---|---|
| Submit the report | Citizen | `UNDER_REVIEW` |
| Accept it and assign a team | Admin or worker | `ASSIGNED` |
| Start the work | Maintenance | `IN_PROGRESS` |
| Submit the repair with a photo | Maintenance | `PENDING_VERIFICATION` |
| Approve the repair | Admin or worker | `AWAITING_CONFIRMATION` |
| Confirm and rate | Citizen | `RESOLVED` |

Other paths:

- The admin rejects the report: `REJECTED`.
- The team cannot fix it and writes the reason: `RETURNED_TO_ADMIN`.
- The admin does not approve the repair: back to `IN_PROGRESS`.
- The citizen says the problem is still there: `RETURNED_TO_ADMIN`.

Every change is saved in `status_history` with the time and the person who made it, and the people concerned get a notification.

A report goes only to the team the admin chooses, and every member of that team sees it. When one member starts, finishes or returns it, it changes for the whole team and the other members get a notification.

## 4. Artificial intelligence

| Function | When | Result |
|---|---|---|
| Photo analysis | Before the report is submitted | Problem type, confidence and severity |
| Priority | With the analysis | A score out of 100: `HIGH` from 58, `MEDIUM` from 45, otherwise `LOW`. Severity is 70% of it |
| Duplicate check | With the analysis | Comparison with open reports of the same type within 50 metres |
| Repair check | When the team adds the after photo, and after the repair is submitted | The repair percentage and an opinion for the team and the admin: `LOOKS_FIXED`, `PROBLEM_STILL_VISIBLE`, `SAME_PHOTO` or `NEEDS_REVIEW` |

- The AI service rates severity from 3 to 5 and returns it out of 100 (60, 80 or 85). It depends on the problem type and on how much of the photo it covers. Any problem near a vital place, such as a hospital, school, mosque, church, police station, fuel station, bank, factory, bridge or highway, gets 90 to 98. The place is known from the report location. Severity is part of the priority.
- An analysis belongs to one citizen, photo and location. It is valid for 15 minutes and can be used once.
- A duplicate does not create a new report. The citizen is added as a supporter of the original report, once.
- The repair check is only an opinion; the admin decides. If the AI service is down, the repair is still submitted, without an opinion.

## 5. Security

- Passwords are stored with BCrypt.
- Changing a password signs out every other device.
- A "forgot password" link works once and expires after 30 minutes.
- National IDs are shown masked, for example `299********567`.
- Every error has the same shape: `status`, `message`, `fieldErrors` and `timestamp`.

## 6. Database

The full diagram, with every column and relationship:

![Urban database ERD](db/ERD.png)

| Table | Contents |
|---|---|
| `governorates` | Governorates |
| `users` | Citizens, admins and staff |
| `maintenance_teams` | Teams. Each one is for workers or for maintenance staff |
| `reports` | Reports and their AI results |
| `report_supports` | Citizens who supported an existing report |
| `report_assignments` | Which team a report was assigned to |
| `resolution_submissions` | Submitted repairs and the AI's opinion |
| `citizen_confirmations` | The citizen's confirmation and rating |
| `status_history` | Every status a report went through |
| `notifications` | Notifications |

## 7. Photos

- JPG and PNG only, up to 10 MB and 25 million pixels. The file is checked to be a real image. The website accepts any image type the browser can open, plus iPhone HEIC photos, and converts it to JPEG before sending it.
- Photos are saved under random names in a private Backblaze B2 bucket when its keys are set, and in `backend/uploads` otherwise. The database stores only the path, such as `/uploads/<name>.jpg`, in both cases.
- With B2, the backend keeps copies of the photos in use in the system's temporary folder, because the AI service reads photos from disk. A missing copy is downloaded again.
- `UPLOAD_DIR` changes the local folder. The backend and the AI service must run on the same machine or see the same folder. In Docker they share the `photos` volume.
- Anyone who has a photo's link can open it without signing in.

## 8. Endpoints

| Group | Paths | Role |
|---|---|---|
| Authentication | `/api/auth/register`, `/login`, `/forgot-password`, `/reset-password` | Everyone |
| Governorates | `/api/governorates` | Everyone |
| Account | `/api/users/me`, `/api/users/me/password` | Any signed-in user |
| Notifications | `/api/notifications` | Any signed-in user |
| Photo analysis | `/api/ai/analyze-image` | `CITIZEN` |
| Reports | `/api/reports`, `/mine`, `/{code}`, `/{id}/confirmation` | `CITIZEN`; details for anyone concerned |
| Report management | `/api/admin/reports` | `ADMIN`, `WORKER` |
| Teams and accounts | `/api/admin/teams`, `/staff`, `/citizens` | `ADMIN` (`WORKER` can view teams) |
| Maintenance | `/api/maintenance/tasks` | `MAINTENANCE` |
| Dashboards | `/api/dashboard/citizen`, `/admin`, `/maintenance` | Each role its own |

## 9. Settings

| Variable | Purpose |
|---|---|
| `DB_URL`, `DB_USERNAME`, `DB_PASSWORD` | Database connection |
| `JWT_SECRET` | Key that signs the tokens |
| `SERVER_PORT` | Backend port |
| `UPLOAD_DIR` | Photo folder while online storage is off |
| `PHOTOS_ENDPOINT`, `PHOTOS_BUCKET`, `PHOTOS_KEY_ID`, `PHOTOS_APPLICATION_KEY` | Photo storage in Backblaze B2 |
| `AI_SERVICE_URL` | AI service address |
| `CORS_ALLOWED_ORIGINS` | Website addresses allowed to call the API, separated by commas |
| `FRONTEND_URL`, `MAIL_FROM`, `SPRING_MAIL_*` | Password reset emails |

To run the database, AI service, backend and website together, use `docker compose up -d`. The steps are in the main `README`.

On a real server use the `prod` profile, and run the `docs/db/*.sql` files once if the database is an older one.

## 10. Still missing

- A real mail server for password reset emails.
- Fake report detection: for now the verdict always stays `NOT_VERIFIED`.
