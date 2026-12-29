"""بيعرف لو البلاغ جنب مكان حيوي (مستشفى، مدرسة، قسم شرطة، جامع، بنزينة، بنك، مصنع...) أو على طريق سريع أو كوبري أو نفق.

الأماكن في egypt_vital_places.csv والطرق والكباري والأنفاق في egypt_highways.npz من خريطة OpenStreetMap (رخصة ODbL)، ومش فيها كل الأماكن في مصر،
فبنبص كمان على اللي المواطن كتبه عن المكان.
المكان الكبير (ميناء، مصنع...) متقسم على كذا سطر في الملف عشان يمشي مع حدوده الفعلية.
"""

import csv
import re
from functools import lru_cache
from pathlib import Path

import numpy as np

PLACES_FILE = Path(__file__).parent / "egypt_vital_places.csv"
HIGHWAYS_FILE = Path(__file__).parent / "egypt_highways.npz"
NEAR_PLACE_METERS = 50
HIGHWAY_METERS = 30
METERS_PER_DEGREE = 111_195


def _words(arabic, english):
    return re.compile(rf"\b(?:[وبل]?(?:ال|لل)?(?:{arabic})|(?:{english})s?)\b", re.IGNORECASE)


VITAL_WORDS = _words(
    "مستشفي|مستشفيات|اسعاف|مطافي|مدرسه|مدارس|حضانه|جامعه|قسم شرطه|قسم الشرطه|مركز شرطه|نقطه شرطه|"
    "امن الدوله|امن الوطني|امن المركزي|مديريه امن|مديريه الامن|سجن|طريق سريع|طريق السريع|طريق الدائري|"
    "كليه|معهد|محكمه|جامع|مسجد|كنيسه|دير|استاد|نادي|متحف|مول|مطار|مستوصف|عياده|مترو|محطه قطر|محطه القطر|محطه اتوبيس|سفاره|وزاره|مبني المحافظه|"
    "بنزينه|بنزينات|محطه بنزين|محطه البنزين|محطه وقود|محطه الوقود|"
    "بنك|بنوك|كوبري|كباري|نفق|انفاق|مصنع|مصانع|ميناء|مواني|محطه (?:ال)?كهرباء?|محول (?:ال)?كهرباء?|"
    "محطه (?:ال)?(?:مياه|صرف|رفع|غاز)|مستودع (?:ال)?(?:انابيب|غاز)|دار (?:ال)?(?:ايتام|مسنين)|"
    "منطقه (?:ال)?اثريه|معبد|اهرامات",
    "hospital|ambulance|fire station|school|kindergarten|university|police station|state security|national security|"
    "prison|highway|ring road|"
    "college|court|mosque|church|monastery|stadium|sports club|museum|mall|airport|clinic|metro|train station|bus station|embassy|ministry|"
    "gas station|petrol station|fuel station|filling station|"
    "(?<!west )(?<!east )(?<!river )bank|bridge|tunnel|factory|factorie|seaport|harbou?r|port(?! said)|"
    "power station|power plant|substation|water station|water plant|sewage plant|pumping station|gas plant|"
    "orphanage|nursing home|archaeological site|temple|pyramid",
)
SAME_LETTERS = str.maketrans({"أ": "ا", "إ": "ا", "آ": "ا", "ة": "ه", "ى": "ي"})


@lru_cache(maxsize=1)
def _highways():
    with np.load(HIGHWAYS_FILE) as file:
        return file["segments"].astype(np.float64).T


@lru_cache(maxsize=1)
def _places():
    with PLACES_FILE.open(encoding="utf-8", newline="") as file:
        rows = list(csv.DictReader(file))
    return np.array([[float(row[side]) for row in rows] for side in ("south", "west", "north", "east")])


def _is_vital_in_words(place_note):
    return bool(VITAL_WORDS.search((place_note or "").translate(SAME_LETTERS)))


def _meters_from(latitude, longitude, latitudes, longitudes):
    """بيحوّل الأماكن لأمتار، والبلاغ نفسه هو نقطة الصفر."""
    vertical = (latitudes - latitude) * METERS_PER_DEGREE
    horizontal = (longitudes - longitude) * METERS_PER_DEGREE * np.cos(np.radians(latitude))
    return vertical, horizontal


def _is_on_highway(latitude, longitude):
    start_lat, start_lng, end_lat, end_lng = _highways()
    y1, x1 = _meters_from(latitude, longitude, start_lat, start_lng)
    y2, x2 = _meters_from(latitude, longitude, end_lat, end_lng)
    dy, dx = y2 - y1, x2 - x1
    # أقرب نقطة للبلاغ على كل جزء من الطريق
    along = np.clip(-(x1 * dx + y1 * dy) / np.maximum(dx**2 + dy**2, 1e-9), 0, 1)
    return bool(np.hypot(x1 + along * dx, y1 + along * dy).min() <= HIGHWAY_METERS)


def _is_near_vital_place(latitude, longitude):
    """المسافة بتتحسب من حدود المكان، مش من نصه."""
    south, west, north, east = _places()
    vertical, horizontal = _meters_from(
        latitude, longitude, np.clip(latitude, south, north), np.clip(longitude, west, east)
    )
    return bool((np.hypot(vertical, horizontal) <= NEAR_PLACE_METERS).any())


def is_vital_place(latitude, longitude, place_note=""):
    if _is_vital_in_words(place_note):
        return True
    if latitude is None or longitude is None:
        return False
    return _is_on_highway(latitude, longitude) or _is_near_vital_place(latitude, longitude)
