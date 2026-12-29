import threading
from pathlib import Path

from ultralytics import YOLO

MODEL_PATH = Path(__file__).parent / "weights" / "best.pt"

# أحسن مقاس في التجربة: ثقة أعلى من 960 على صور البلاغات، من غير زيادة في الإنذارات الغلط
IMAGE_SIZE = 896

# لو المربعين متداخلين بالنسبة دي أو أكتر يبقوا نفس المشكلة
SAME_PROBLEM_OVERLAP = 0.5

# موديل YOLO مش آمن لو اتنادى من أكتر من thread في نفس الوقت
_model_lock = threading.Lock()


def load_detection_model():
    return YOLO(MODEL_PATH)


def detect_problem(image, model, confidence_threshold=0.4, several_views=False):
    """image: مسار صورة، أو صورة BGR مقروءة بـ OpenCV.

    several_views: يبص على الصورة مقلوبة وبمقاسات أصغر كمان.
    """
    # augment لازم تتبعت كل مرة، لأن الموديل بيفتكر آخر قيمة
    with _model_lock:
        results = model(image, imgsz=IMAGE_SIZE, augment=several_views, verbose=False)[0]

    problems = []
    for box in results.boxes:
        confidence = float(box.conf[0])
        if confidence < confidence_threshold:
            continue

        class_id = int(box.cls[0])
        x_min, y_min, x_max, y_max = box.xyxy[0].tolist()

        problems.append(
            {
                "problem_type": results.names[class_id],
                "confidence": confidence,
                "bounding_box": {
                    "x_min": float(x_min),
                    "y_min": float(y_min),
                    "x_max": float(x_max),
                    "y_max": float(y_max),
                },
            }
        )

    return problems


def _overlap(first, second):
    width = min(first["x_max"], second["x_max"]) - max(first["x_min"], second["x_min"])
    height = min(first["y_max"], second["y_max"]) - max(first["y_min"], second["y_min"])
    shared = max(width, 0) * max(height, 0)
    areas = [(box["x_max"] - box["x_min"]) * (box["y_max"] - box["y_min"]) for box in (first, second)]
    total = sum(areas) - shared
    return shared / total if total > 0 else 0.0


def keep_highest_confidence(problems, second_look):
    """كل مشكلة تاخد أعلى ثقة ليها من النظرتين. مشاكل النظرة التانية لوحدها مش بتتضاف."""
    for problem in problems:
        matches = [
            other["confidence"]
            for other in second_look
            if other["problem_type"] == problem["problem_type"]
            and _overlap(other["bounding_box"], problem["bounding_box"]) >= SAME_PROBLEM_OVERLAP
        ]
        problem["confidence"] = max([problem["confidence"], *matches])
    return problems


def find_problems(image, model):
    """بيلاقي المشاكل، ولو لقى حاجة بيبص مرة تانية عشان يتأكد من الثقة."""
    problems = detect_problem(image, model)
    if not problems:
        return []
    return keep_highest_confidence(problems, detect_problem(image, model, several_views=True))
