# Urban AI — AI Service API

This describes the AI service as it is **implemented today** in `ai-service/`. The example responses come from the running service.

## 1. Basics

| Item | Value |
|---|---|
| Framework | Python with FastAPI |
| Local address | `http://127.0.0.1:8000` |
| Who calls it | The Spring Boot backend only; the website never calls it directly |
| Authentication | None, so it must not be reachable from the internet |
| Interactive docs | `http://127.0.0.1:8000/docs` while the service is running |

### Endpoints

| Endpoint | Purpose | Used by the backend |
|---|---|---|
| `GET /health` | Check that the service is running | No |
| `POST /ai/analyze-image` | Find the problem in a photo | When a citizen analyzes a photo |
| `POST /ai/priority` | Calculate a priority score | With the photo analysis |
| `POST /ai/check-duplicate` | Compare two reports | With the photo analysis, for each nearby open report |
| `POST /ai/verify-resolution` | Compare photos before and after a repair | When the team adds the after photo, and again after a repair is submitted |
| `POST /ai/hotspots` | Group nearby reports | No; the website groups the map points itself |

### Models

| Model | Used for |
|---|---|
| YOLOv8, trained for this project (`detection/weights/best.pt`) | Finding problems in photos |
| CLIP ViT-B/32 | Measuring how similar two photos are, and giving a second opinion on the problems YOLOv8 finds |

Both load when the service starts. It accepts requests only after loading finishes.

### Problem types

| `problem_type` | Backend `IssueType` | Severity level |
|---|---|---|
| `pothole` | `ROAD_DAMAGE` | 4 to 5 |
| `puddle` | `WATER_LEAKAGE` | 3 to 5 |
| `garbage` | `GARBAGE_ACCUMULATION` | 3 to 5 |

### Photo paths

`check-duplicate` and `verify-resolution` receive **file paths**, not uploaded files. The AI service must run on the same machine as the backend, or see the same photo folder. In Docker they share the `photos` volume.

## 2. Health

`GET /health`

```json
{ "status": "ok" }
```

## 3. Analyze a photo

`POST /ai/analyze-image` with `multipart/form-data`

| Field | Type | Required | Rules |
|---|---|---|---|
| `file` | file | Yes | A readable image |
| `latitude` | number | No | -90 to 90 |
| `longitude` | number | No | -180 to 180 |
| `place_note` | string | No | What the citizen wrote about the place; up to 1000 characters |

The location and `place_note` are used only to know whether the problem is near a vital place. The location is returned unchanged.

A problem counts as near a vital place when it is up to 50 meters from one of these, up to 30 meters from a highway, bridge or tunnel, or when `place_note` names one of them:

| Group | Places |
|---|---|
| Health and emergency | Hospitals, clinics, ambulance and fire stations |
| Education | Schools, kindergartens, universities, colleges |
| Worship | Mosques, churches, monasteries |
| Security and government | Police stations, state security, prisons, courts, ministries, government buildings, embassies |
| Transport | Airports, ports, train, metro and bus stations, highways, bridges, tunnels |
| Public places | Stadiums, sports clubs, malls, markets, museums, historic and tourist sites |
| Services and hazards | Banks, fuel stations, gas facilities, power stations, water and sewage stations, factories |
| Care | Orphanages and homes for the elderly |

Pharmacies, parks, restaurants and cafes do not count. The places come from OpenStreetMap, which does not have every place in Egypt.

```json
{
  "detections": [
    {
      "problem_type": "pothole",
      "confidence": 0.5266163945198059,
      "bounding_box": {
        "x_min": 23.168777465820312,
        "y_min": 71.38998413085938,
        "x_max": 242.3815460205078,
        "y_max": 164.85096740722656
      },
      "severity_score": 85
    }
  ],
  "rejection_reason": null,
  "location": { "latitude": 30.0444, "longitude": 31.2357 }
}
```

- `confidence` is from 0 to 1. Detections below 0.4 are left out. A detected problem is checked a second time with the photo flipped and at smaller sizes, and the higher confidence of the two checks is returned. The second check never adds a problem.
- CLIP then looks at the area of each problem and says how much it looks like that problem. When it agrees, `confidence` rises by up to 60% of the distance left to 1, depending on how sure CLIP is. For example, 0.65 can become 0.86. When it is not sure, `confidence` stays as it was. When it is almost certain the problem is not there (below 0.20), the detection is removed.
- `bounding_box` is in pixels of the original photo.
- `severity_score` comes from a level and from the place:

  | Level | The problem covers | Ordinary place | Near a vital place |
  |---|---|---|---|
  | 3 | Less than 10% of the photo | 60 | 90 |
  | 4 | From 10% to 30%, and always at least this for a pothole | 80 | 95 |
  | 5 | 30% or more | 85 | 98 |

- Vital places are hospitals, schools, kindergartens, universities, police stations, prisons, ambulance and fire stations, highways, mosques, churches, stadiums, sports clubs, colleges, clinics, courts, government offices, embassies, museums, malls, markets, airport terminals, and train, metro and bus stations.
- A problem is near a place when the location is within 100 metres of its borders, or within 30 metres of a highway, or when `place_note` mentions it. The borders are in `severity/egypt_vital_places.csv` and the highways in `severity/egypt_highways.npz`. Both come from OpenStreetMap (© OpenStreetMap contributors, ODbL) and do not include every place in Egypt. Military sites are left out on purpose.
- A rejected photo returns `200` with `"detections": []` and a `rejection_reason`. The backend turns this into a `422` with a message for the citizen, and nothing is saved.

  | `rejection_reason` | Meaning |
  |---|---|
  | `null` | The photo is accepted |
  | `other_problem` | It shows a problem, but not garbage, water or road damage, such as a fire or a fallen tree |
  | `no_problem` | It does not show a problem |
  | `unclear` | It looks like one of our problems, but the AI could not locate it |

- The reason comes from CLIP looking at the whole photo. A photo is also rejected as `no_problem` when CLIP is at least 0.70 sure of that and the best `confidence` is below 0.80.
- When there are several detections, the backend uses the most confident one.

## 4. Priority

`POST /ai/priority` with JSON

| Field | Type | Required | Rules |
|---|---|---|---|
| `problem_type` | string | Yes | `pothole`, `puddle` or `garbage` |
| `similar_reports_count` | integer | Yes | 0 or more |
| `days_open` | number | Yes | 0 or more |
| `hotspot_report_count` | integer | No | 0 or more; default 0 |
| `severity_score` | number | No | 0 to 100, from the photo analysis. Without it, the lowest level of the type is used: `pothole` 80, `puddle` 60, `garbage` 60 |

```json
{
  "problem_type": "pothole",
  "similar_reports_count": 3,
  "days_open": 0,
  "hotspot_report_count": 4,
  "severity_score": 85
}
```

Response:

```json
{ "priority_score": 68.0, "location_context_score": 40.0 }
```

### How the score is calculated

| Part | Weight | Value from 0 to 100 |
|---|---|---|
| Severity | 70% | `severity_score` |
| Similar reports | 15% | Reaches 100 at 10 reports |
| Days open | 5% | Reaches 100 at 30 days |
| Location | 10% | Reaches 100 at 10 nearby reports; returned as `location_context_score` |

The example above is `85 × 0.70 + 30 × 0.15 + 0 × 0.05 + 40 × 0.10 = 68`. A severity of 85 or more is enough for a `HIGH` priority by itself.

The backend turns the score into a level: `HIGH` from 58, `MEDIUM` from 45, otherwise `LOW`. What it sends:

| Field | Value the backend sends |
|---|---|
| `severity_score` | The severity from the photo analysis |
| `similar_reports_count` | Citizens who reported or supported the same type within 50 metres in the last 7 days |
| `days_open` | Always 0, because the score is calculated before the report is submitted |
| `hotspot_report_count` | Reports of any type within 100 metres |

Rejected reports are not counted.

## 5. Check for a duplicate

`POST /ai/check-duplicate` with JSON

`report_a` and `report_b` are both required and have the same fields:

| Field | Type | Rules |
|---|---|---|
| `image_path` | string | Path of an existing photo |
| `lat` | number | -90 to 90 |
| `lng` | number | -180 to 180 |
| `problem_type` | string | `pothole`, `puddle` or `garbage` |

```json
{
  "report_a": {
    "image_path": "D:/photos/new.jpg",
    "lat": 30.0444, "lng": 31.2357,
    "problem_type": "pothole"
  },
  "report_b": {
    "image_path": "D:/photos/old.jpg",
    "lat": 30.0444, "lng": 31.2357,
    "problem_type": "pothole"
  }
}
```

The response has three fields: `decision`, `reason` and `similarity`.

| Situation | `decision` | `similarity` |
|---|---|---|
| Different problem types | `different` | `null` |
| More than 50 metres apart | `different` | `null` |
| Similarity of 0.95 or more | `duplicate_confirmed` | number |
| Similarity from 0.80 to less than 0.95 | `possible_duplicate_needs_review` | number |
| Similarity below 0.80 | `different` | number |

`reason` is a short Arabic text saying which rule decided: different type, too far apart, or visual similarity. Use `decision` in code, not `reason`.

## 6. Check a repair

`POST /ai/verify-resolution` with JSON

| Field | Type | Rules |
|---|---|---|
| `before_image_path` | string | Path of the photo in the report |
| `after_image_path` | string | Path of the photo taken after the repair |

```json
{
  "decision": "problem_still_visible",
  "repair_score": 9.4,
  "change_score": 10.9,
  "similarity": 0.8905819654464722,
  "problems_before": ["pothole"],
  "problems_after": ["pothole"]
}
```

The first rule that matches decides:

| Rule | `decision` |
|---|---|
| Similarity of 0.98 or more | `same_photo` |
| The same problem type is in both photos | `problem_still_visible` |
| No problem found in the first photo, or a different one found in the second | `needs_review` |
| A problem in the first photo, none in the second, and `repair_score` of 80 or more | `looks_fixed` |
| Anything else | `needs_review` |

- `repair_score` is how much of the problem is gone, from 0 to 100. The service measures what is left in two ways: the area the problems cover, and how strongly the whole photo looks like a problem. It uses the larger one. It is `null` when no problem is found in the first photo, or when the second photo does not show a street place (a screenshot or a document, for example). It is an estimate: the distance and angle of the photos affect it.
- `change_score` is from 0 (identical) to 100 (completely different).
- The result is only an opinion for the maintenance team and the admin. The service cannot tell whether both photos show the same place.

## 7. Hotspots

`POST /ai/hotspots` with a JSON array

| Field | Type | Rules |
|---|---|---|
| `id` | string | Must be text, not a number |
| `lat` | number | -90 to 90 |
| `lng` | number | -180 to 180 |

```json
[
  { "id": "0", "lat": 30.0444, "lng": 31.2357 },
  { "id": "1", "lat": 30.0445, "lng": 31.2357 },
  { "id": "2", "lat": 30.0446, "lng": 31.2357 },
  { "id": "3", "lat": 30.0447, "lng": 31.2357 },
  { "id": "9", "lat": 30.2, "lng": 31.2 }
]
```

Response:

```json
[
  {
    "cluster_id": 0,
    "report_ids": ["0", "1", "2", "3"],
    "center_lat": 30.04455,
    "center_lng": 31.2357,
    "report_count": 4
  }
]
```

A hotspot starts from a report with at least 3 reports within 100 metres, counting itself. Isolated reports, like `9` above, are left out. An empty list returns `[]`.

## 8. Errors

| Status | When |
|---|---|
| `400` | The uploaded image is unreadable, or `problem_type` is unknown |
| `404` | A photo path does not exist |
| `422` | A field is missing or outside its limits, or a stored photo is damaged |

For `400`, `404` and a damaged photo, `detail` is a text message in Arabic. For an invalid field, `detail` is a list:

```json
{
  "detail": [
    {
      "type": "less_than_equal",
      "loc": ["body", "latitude"],
      "msg": "Input should be less than or equal to 90",
      "input": "200",
      "ctx": { "le": 90.0 }
    }
  ]
}
```

### What the backend does when the AI fails

| Problem | Result |
|---|---|
| The service is down or slower than 30 seconds during analysis | The citizen gets `503` |
| The service refuses the photo | The citizen gets `422` |
| Any other failed or invalid answer during analysis | The citizen gets `502` |
| A duplicate comparison fails | That report is skipped and the analysis continues |
| A repair check fails | The repair is still submitted, without an AI opinion |

## 9. Run the service

From the project folder:

```powershell
cd ai-service; .venv\Scripts\python.exe -m uvicorn api.main:app --port 8000
```

To use another address, set `AI_SERVICE_URL` for the backend.
