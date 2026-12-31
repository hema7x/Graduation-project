# Urban

Urban AI Reporting System. Citizens report street problems with a photo, the AI service classifies them, admins assign them to maintenance teams, and the citizen confirms the repair.

## Features

- Three problem types: garbage, water leaks and road damage.
- The AI finds the problem in the photo, suggests a priority, detects duplicate reports, and compares the photos before and after a repair.
- Four roles: citizen, admin, worker (reviews reports) and maintenance team.
- The website works in Arabic and English and accepts any photo the browser can open, plus iPhone HEIC photos.
- Dashboards, a hotspot map, notifications, ratings and password reset by email.

## Folders

| Folder | What it is |
|---|---|
| `backend/` | Backend: Spring Boot, Java 21 (port 8088) |
| `frontend/` | Website: React and Vite (port 5173) |
| `mobile/` | Mobile app: Flutter |
| `ai-service/` | AI service: FastAPI (port 8000) |
| `docs/` | Project documents, listed below |
| `docs/db/` | Database diagram and SQL updates |
| `postman/` | Postman collection, environment and guide |

`backend/uploads/` (report photos) and `backend/target/` (build output) are created while running and are not committed.

## Documents

| Document | What it covers |
|---|---|
| [Backend summary](docs/BACKEND_SUMMARY.pdf) | How the backend works |
| [Frontend API contract](docs/FRONTEND_API_CONTRACT.pdf) | Every backend request and response |
| [Mobile API contract](docs/MOBILE_API_CONTRACT.pdf) | Every request the Flutter app sends |
| [AI summary](docs/AI_SUMMARY.pdf) | What the AI contains and how each part works |
| [AI scores explained](docs/AI_SCORES_EXPLAINED.pdf) | How confidence and severity are calculated, with examples |
| [AI API contract](docs/AI_API_CONTRACT.pdf) | The AI service's own API |
| [Postman guide](postman/POSTMAN_GUIDE.pdf) | How to try the API in Postman |
| [Database diagram](docs/db/ERD.png) | The tables and how they connect |

Each PDF is made from a Markdown file in the same folder. The source of the Postman guide is `postman/README.md`.

## Run with Docker

This needs only [Docker Desktop](https://www.docker.com/products/docker-desktop/). From the project folder:

1. Copy `.env.example` to `.env` and fill `DB_PASSWORD` and `JWT_SECRET`.
2. Build and start everything. The first build downloads a few gigabytes:

   ```powershell
   docker compose up -d --build
   ```

3. Open http://localhost:3000.

Docker has its own empty database, separate from the MySQL on your computer. To make the first admin, register on the website, then run this with your username:

```powershell
docker compose exec database sh -c 'MYSQL_PWD=$MYSQL_PASSWORD mysql -u urban urban -e "UPDATE users SET role = \"ADMIN\" WHERE username = \"your.username\""'
```

Photos go to Backblaze B2 when `backend/photos.local.properties` is filled, as described [below](#photos-in-backblaze-b2). `docker compose down` stops everything and keeps the data.

## Mobile app

The Flutter app has the same accounts and screens as the website. [mobile/README.md](mobile/README.md) explains how to run it and install it on an Android phone.

## Requirements to run without Docker

- Java 21
- MySQL 8
- Node.js 22.12 or newer
- Python 3.11

## Run without Docker

Start MySQL first, then run each part in its own terminal from the project folder.

1. AI service

   ```powershell
   cd ai-service
   .venv\Scripts\python.exe -m uvicorn api.main:app --port 8000
   ```

   First time only: `py -3.11 -m venv .venv`, then `.venv\Scripts\pip install -r requirements.txt`. The first start also downloads the CLIP model, so it needs internet.

2. Backend (or run **Backend** from IntelliJ). It creates the `urban` database, its tables and the governorates by itself.

   ```powershell
   cd backend
   .\mvnw.cmd spring-boot:run
   ```

3. Website

   ```powershell
   cd frontend
   npm run dev
   ```

   Run `npm install` the first time, and again whenever `package.json` changes. Then open http://localhost:5173.

### First admin

Registering on the website always creates a citizen. For the first admin, register an account, then change its role in MySQL and sign in again as an admin:

```sql
UPDATE urban.users SET role = 'ADMIN' WHERE username = 'your.username';
```

This admin can then create the other staff accounts from the website.

## Settings

Everything has a default for local work. Change a setting with an environment variable:

| Variable | Default | Meaning |
|---|---|---|
| `DB_URL`, `DB_USERNAME`, `DB_PASSWORD` | Local MySQL, database `urban`, user `root` | Database connection |
| `SERVER_PORT` | `8088` | Backend port |
| `JWT_SECRET` | A development secret | Signs the login tokens. Use your own secret of at least 32 bytes in production |
| `JWT_EXPIRATION_SECONDS` | 7 days (12 hours in production) | How long a login lasts |
| `UPLOAD_DIR` | `uploads` | Where photos are saved while online storage is off. The AI service must see the same folder |
| `PHOTOS_ENDPOINT`, `PHOTOS_BUCKET`, `PHOTOS_KEY_ID`, `PHOTOS_APPLICATION_KEY` | None | Turns on online photo storage |
| `AI_SERVICE_URL` | `http://127.0.0.1:8000` | Address of the AI service |
| `FRONTEND_URL` | `http://localhost:5173` | Used in password reset links |
| `CORS_ALLOWED_ORIGINS` | Local ports 5173 and 4200 | Websites allowed to call the backend, separated by commas |
| `SPRING_MAIL_HOST`, `MAIL_FROM` and others | None | Email for password reset. Without it, the link is written to the backend log |
| `BACKEND_URL` | `http://localhost:8088` | Backend address used by the website's development server |

For production, set `SPRING_PROFILES_ACTIVE=prod`. The database variables and `JWT_SECRET` are then required.

### Photos in Backblaze B2

Without keys, photos stay in `backend/uploads`. To keep them online:

1. Create a [Backblaze B2 account](https://www.backblaze.com/sign-up/s3). The first 10 GB are free and it asks for no card.
2. Create a **private** bucket. Its name must be unique across Backblaze. The backend serves the photos.
3. Under **Application Keys**, create a key with **Read and Write** access to this bucket only. The `applicationKey` is shown once.
4. Write the values in `backend/photos.local.properties`, which git ignores, and restart the backend:

```properties
PHOTOS_ENDPOINT=s3.us-east-005.backblazeb2.com
PHOTOS_BUCKET=
PHOTOS_KEY_ID=
PHOTOS_APPLICATION_KEY=
```

The backend log then says `Photos are stored in the online bucket ...`, or why the connection was refused. Photos already in `backend/uploads` are not moved. Other S3-compatible services, such as Cloudflare R2, work with the same four values.

### "Address already in use"

The part is already running in another terminal: use that one, or stop it with `Ctrl+C` and try again. To find the program that holds a port, such as 8000:

```powershell
netstat -ano | findstr :8000
```

The last number in the line is the process id. `taskkill /PID <id> /F` stops it.

## Tests

```powershell
cd backend
.\mvnw.cmd test
```

```powershell
cd ai-service
.venv\Scripts\python.exe -m unittest discover -s tests
```

```powershell
cd frontend
npm run lint
```

```powershell
cd mobile
flutter test
```

To test the API itself, use the Postman collection.

## Database updates

The dev profile adds new tables and columns by itself. It does not loosen existing columns, and the prod profile changes nothing, so run the scripts in `docs/db/` once on any older database.
