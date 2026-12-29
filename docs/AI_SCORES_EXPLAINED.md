# Urban AI — How Confidence and Severity Work

This explains, step by step, where the two numbers on the "AI check" page come from. All examples are real results from the current code.

## 1. The two numbers

| | Confidence | Severity |
|---|---|---|
| Question it answers | How sure is the AI about the problem type? | How serious is the problem? |
| Where it comes from | Two AI models: YOLO and CLIP | Rules written by the team |
| Depends on | How clear the problem is in the photo | Type, size in the photo, and the place |
| Shown as | A percentage | A number out of 100 |

They are independent. A small, very clear pile of garbage can have a high confidence and a low severity.

## 2. Confidence

Confidence was raised without training the model again. It goes through four steps.

### Step 1: YOLO looks at the photo

YOLO is the model trained by the team. It draws a box around each problem and gives it a confidence. Anything below 40% is ignored. The photo is read at size 896, which gave the best result in our tests.

### Step 2: YOLO looks again

If it found something, it looks once more at the photo flipped and in smaller sizes. If it finds the same problem in the same place, we keep the higher of the two numbers. "The same place" means that the two boxes overlap by at least 50%.

The second look can raise a number, but it cannot add a new problem.

### Step 3: CLIP gives a second opinion

CLIP is a ready-made model from OpenAI that knows how well a photo matches a sentence. We cut out the part inside the box and compare it with two groups:

- **The problem**, such as "a photo of a pile of garbage on the street".
- **No problem**, such as "a photo of a clean street", "a photo of people" or "a photo of a market with goods for sale".

The result is the **agreement**, from 0 to 1. It tells how much CLIP agrees that the problem is there.

| Agreement | What happens |
|---|---|
| Below 0.20 | CLIP is almost sure that YOLO is wrong. The detection is removed |
| From 0.20 to 0.50 | CLIP is not convinced. The confidence stays the same |
| Above 0.50 | CLIP agrees. The confidence rises; the more it agrees, the more it rises |

### Step 4: Combining the two opinions

```text
support        = 2 x agreement - 1        (never below 0)
new confidence = old + 0.60 x support x (1 - old)
```

`1 - old` is the doubt that is left. When CLIP fully agrees, we remove 60% of that doubt.

Why this way:

- The number never reaches 100%, because no model is always right.
- A photo that is clearer to YOLO stays higher, if CLIP agrees equally. An earlier version gave almost every photo 98%, which was not useful.
- The number rises only when a second model agrees. It is not a fixed amount added to every photo.

### Real examples

| Photo | YOLO, first look | After second look | CLIP agreement | Final |
|---|---|---|---|---|
| Large garbage pile in a street | 49% | 65% | 0.99 | **86%** |
| Water on a road | 84% | 84% | 0.99 | **94%** |
| Small garbage, far away | 46% | 46% | 0.47 | **46%** |
| Clothes shop (no problem) | 45% | 65% | Below 0.20 | **Removed** |

The first example in full:

```text
Old confidence   = 0.652           doubt left = 1 - 0.652 = 0.348
Agreement        = 0.994           support    = 2 x 0.994 - 1 = 0.988
Increase         = 0.60 x 0.988 x 0.348 = 0.206
New confidence   = 0.652 + 0.206 = 0.858, shown as 86%
```

If there is more than one problem in the photo, the website shows the one with the highest confidence.

### Refusing a photo

CLIP also looks at the whole photo. The photo is refused in two cases:

- No detection is left after the steps above.
- CLIP is at least 70% sure that the photo has no problem, and the best confidence is below 80%.

The citizen then sees one of three messages: the problem is not one we handle, there is no problem in the photo, or the problem is not clear. Nothing is saved.

## 3. Severity

Severity is calculated by rules, not predicted by a model. It goes through three steps.

### Step 1: How much of the photo does the problem cover?

We take the boxes that YOLO drew for that type and calculate how much of the photo they cover. If two boxes overlap, the shared area is counted once.

| The problem covers | Level |
|---|---|
| Less than 10% of the photo | 3 |
| From 10% to less than 30% | 4 |
| 30% or more | 5 |

A pothole (road damage) is always at least level 4, even if it looks small, because it can cause accidents.

### Step 2: Is it near a vital place?

One of these is enough:

- The report is up to **50 meters** from a vital place on the map. For places drawn on the map as an area, the distance is from the edge, not the center.
- It is up to **30 meters** from a highway, bridge or tunnel.
- The citizen wrote the name of one, such as "in front of the school".

Vital places are hospitals, schools, universities, mosques, churches, police stations, courts, government buildings, embassies, stations, airports, ports, stadiums, malls, markets, museums, historic sites, banks, fuel stations, gas, power and water stations, factories, and homes for orphans and the elderly.

Pharmacies, parks, restaurants and cafes do not count, because they are everywhere or less risky.

### Step 3: From level to number

| Level | Ordinary place | Near a vital place |
|---|---|---|
| 3 (small) | 60 | 90 |
| 4 (medium) | 80 | 95 |
| 5 (large) | 85 | 98 |

The smallest problem near a vital place (90) is above the largest one in an ordinary place (85). This was a team decision: a problem in front of a hospital should be handled first.

### Real examples

| Photo | Covers | Level | Ordinary place | Near a vital place |
|---|---|---|---|---|
| Large garbage pile in a street | 41% | 5 | **85** | **98** |
| Water on a road | 87% | 5 | **85** | **98** |
| Small garbage | 5% | 3 | **60** | **90** |

The distance was tested with the water photo beside a school in Dokki:

| Distance from the school | Severity |
|---|---|
| Inside it | 98 |
| 36 meters | 98 |
| 58 meters | 85 |

## 4. How severity affects priority

Severity is 70% of the priority. The rest is similar reports (15%), a crowded area of reports (10%) and days open (5%).

| Severity | Its share of the priority | Priority of a new report |
|---|---|---|
| 60 | 42 | `LOW` |
| 80 | 56 | `MEDIUM` |
| 85 | 59.5 | `HIGH` |
| 90 | 63 | `HIGH` |
| 95 | 66.5 | `HIGH` |
| 98 | 68.6 | `HIGH` |

`HIGH` starts from 58 and `MEDIUM` from 45. Similar reports and waiting time can raise a report to a higher level.

## 5. Questions you may be asked

**Is the severity predicted by the AI?**
No. The AI finds the problem and its size. Rules then calculate the severity, so every number can be explained.

**Why 60, 85 and 98?**
The team chose them to put reports in order. They are not an official standard, and they can be changed in one place in the code.

**Did you just add a number to the confidence?**
No. It rises only when a second, independent model agrees, and it stays the same when that model is not convinced.

**Does 86% mean that the AI is right 86% of the time?**
Not exactly. It is how sure the AI is about this photo. Measuring real accuracy needs a large set of photos with known answers.

**Was the model trained again?**
No. The same YOLO model is used.

## 6. Limits

- Size is measured from the photo, so a close photo of a small problem can look large.
- The map does not have every place in Egypt. If a place is missing, the citizen's words can still raise the severity.
- Both models can be wrong. In our tests, YOLO missed garbage beside a collapsed building, so the photo was refused.

## 7. Where it is in the code

| Part | File in `ai-service/` |
|---|---|
| YOLO, first and second look | `detection/detect.py` |
| CLIP opinion, final confidence, refusing photos | `detection/second_opinion.py` |
| Size, levels and severity numbers | `severity/severity.py` |
| Vital places and distances | `severity/vital_places.py` |
| Priority weights | `priority/priority.py` |
