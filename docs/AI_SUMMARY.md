# Urban AI — AI Summary

This explains what the AI service contains, what each part uses, and what was added to it. The requests and responses are in `AI_API_CONTRACT`.

## 1. Is it a script or a real service?

It is a **service**, not a one-time script. It is a Python program that keeps running, loads its models once, and answers the backend through an API. The code is divided into parts, each with one job, and has 30 automatic tests.

It combines two kinds of work, and it is important to describe them correctly:

| Kind | Used for | How it works |
|---|---|---|
| AI models | Finding the problem, confidence, refusing photos, comparing photos | Learned from many images |
| Written rules | Severity, vital places, priority | Clear conditions and numbers in the code, chosen by the team |

Severity is **not** predicted by a trained model. It is calculated by rules from what the model found, so the same photo and place always give the same number, and the reason can be explained.

## 2. What it uses

| Tool | Its job |
|---|---|
| Python 3.11 and FastAPI | The service and its API, on port 8000 |
| YOLOv8n (Ultralytics) | Finds the problem in the photo. Trained by the team on three types |
| CLIP ViT-B/32 (OpenCLIP) | Ready-made model from OpenAI that compares photos with text and with other photos. Not trained by the team |
| PyTorch | Runs both models |
| OpenCV, Pillow and NumPy | Read photos and do calculations |
| scikit-learn (DBSCAN) | Groups nearby reports |
| OpenStreetMap | Locations of vital places and roads in Egypt, saved in files, so no internet is needed for them |

## 3. What happens to a photo

```text
Photo + location
   |
   1. YOLO finds the problem and its first confidence
   2. CLIP looks at the same part of the photo and gives a second opinion
   3. CLIP looks at the whole photo: accept it, or refuse it with a reason
   4. Rules calculate severity from the size and the place
   |
Problem type + confidence + severity
```

The backend then asks for the priority, and checks for duplicate reports.

## 4. The parts

### Problem detection — `detection/detect.py`

- Finds three types: `garbage`, `puddle` (water leakage) and `pothole` (road damage).
- Ignores anything below 0.40 confidence.
- When it finds a problem, it looks again at the photo flipped and in other sizes, and keeps the higher confidence.

Results saved inside the model file from its training (50 epochs):

| Measure | Value | Meaning |
|---|---|---|
| Precision | 75.3% | How many of its detections were correct |
| Recall | 62.4% | How many of the real problems it found |
| mAP50 | 69.0% | Overall detection quality |

These describe YOLO alone, before the CLIP second opinion was added.

### Second opinion and confidence — `detection/second_opinion.py`

- CLIP compares the detected part of the photo with sentences such as "a pile of garbage on the street" and "a clean street".
- If it agrees, confidence rises by up to 60% of the distance left to 100%. For example, 65% can become 86%.
- If it is almost sure that the problem is not there, the detection is removed.

### Refusing photos — `detection/second_opinion.py`

| Reason | When | Example |
|---|---|---|
| `other_problem` | A problem we do not handle | Fire, fallen tree, graffiti |
| `no_problem` | No problem in the photo | A cat, a shop, a screenshot |
| `unclear` | Looks like one of our problems, but could not be located | A far or blurred photo |

A refused photo is not saved, and the citizen sees a message with the reason.

### Severity — `severity/severity.py`

| The problem covers | Ordinary place | Near a vital place |
|---|---|---|
| Less than 10% of the photo | 60 | 90 |
| From 10% to 30% | 80 | 95 |
| 30% or more | 85 | 98 |

A pothole always gets at least the middle row, because it can cause accidents.

### Vital places — `severity/vital_places.py`

A place is vital if it is up to 50 meters from one of these, up to 30 meters from a highway, bridge or tunnel, or if the citizen wrote its name:

- **Health and emergency:** hospitals, clinics, ambulance and fire stations.
- **Education and worship:** schools, kindergartens, universities, colleges, mosques, churches.
- **Security and government:** police stations, prisons, courts, ministries, embassies.
- **Transport:** airports, ports, train, metro and bus stations.
- **Public places:** stadiums, clubs, malls, markets, museums, historic sites.
- **Services and hazards:** banks, fuel stations, gas, power and water stations, factories.
- **Care:** orphanages and homes for the elderly.

Pharmacies, parks, restaurants and cafes do not count.

### Priority — `priority/priority.py`

| Part | Weight |
|---|---|
| Severity | 70% |
| Similar reports nearby | 15% |
| Crowded area of reports | 10% |
| Days open | 5% |

The backend turns the score into `HIGH` (from 58), `MEDIUM` (from 45) or `LOW`.

### Duplicate reports — `duplicate/similarity.py`

Two reports are compared only if they have the same type and are up to 50 meters apart. CLIP then compares the photos: 95% similarity or more is a duplicate, and from 80% to 95% is a possible one.

### Repair check — `verification/compare.py`

Compares the photos before and after the repair, and answers: looks fixed, problem still visible, same photo, or needs review. It also estimates how much of the problem is gone, from 0 to 100%. The maintenance team sees both before submitting, and the admin sees them when verifying; the admin decides.

### Report hotspots — `hotspots/clustering.py`

Groups 3 or more reports that are within 100 meters of each other. The service offers this, but the backend does not call it today.

## 5. What was added

| Before | Now |
|---|---|
| Confidence came from YOLO alone | YOLO looks twice, and CLIP gives a second opinion |
| Photos without a real problem could pass | They are refused with a clear reason |
| Severity did not depend on the place | It rises near a vital place, using a map of Egypt |
| Priority could be low when severity was high | Severity is 70% of the priority |

The YOLO model itself was not changed or trained again.

## 6. Test results

- Of the 29 real problem photos tried, in which YOLO found a problem, all 29 are accepted. Their confidence is mostly between 75% and 95%.
- A photo of water covering a large area: 98 beside a school, 85 at 58 meters from it.

This is a small set of photos, so it shows that the parts work together. It is not a measure of accuracy in real use.

## 7. Limits

- Only three problem types are supported.
- The model can miss a problem or accept a wrong photo. In our tests it missed garbage beside a collapsed building.
- OpenStreetMap does not have every place in Egypt, so a vital place may be missed unless the citizen writes its name.
- Size is measured from the photo, so a close photo of a small problem can look large.
- The severity numbers, distances and weights are team decisions, not official standards.

## 8. Files

| Path | Content |
|---|---|
| `api/main.py` | The API that the backend calls |
| `detection/` | YOLO, its trained file `best.pt`, and the CLIP second opinion |
| `severity/` | Severity rules, vital places and the map files |
| `priority/` | Priority calculation |
| `duplicate/` | Photo comparison |
| `verification/` | Before and after check |
| `hotspots/` | Grouping of nearby reports |
| `tests/` | The automatic tests |

Map data: © OpenStreetMap contributors, ODbL license.
