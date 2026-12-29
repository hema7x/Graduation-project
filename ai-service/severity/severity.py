"""خطورة المشكلة: درجة من 3 لـ 5 حسب نوعها وحجمها، وبعدها رقم من 100 بيعلى جدًا جنب مكان حيوي."""

import numpy as np

# أقل درجة لكل نوع
LOWEST_LEVELS = {
    "pothole": 4,
    "puddle": 3,
    "garbage": 3,
}
# الجزء اللي المشكلة مغطياه من الصورة
LARGE_COVERAGE = 0.30
MEDIUM_COVERAGE = 0.10
# الدرجة -> الرقم من 100. جنب مكان حيوي أصغر مشكلة أخطر من أكبر مشكلة في مكان عادي
SCORES = {3: 60, 4: 80, 5: 85}
VITAL_PLACE_SCORES = {3: 90, 4: 95, 5: 98}


def problem_coverage(problems, problem_type, image_shape):
    """الجزء اللي النوع ده مغطيه من الصورة (0 لـ 1)، والمساحات المتداخلة بتتحسب مرة واحدة."""
    height, width = image_shape[:2]
    covered = np.zeros((height, width), dtype=bool)
    for problem in problems:
        if problem["problem_type"] == problem_type:
            box = problem["bounding_box"]
            covered[int(box["y_min"]):int(box["y_max"]), int(box["x_min"]):int(box["x_max"])] = True
    return float(covered.mean())


def severity_level(problem_type: str, coverage: float) -> int:
    if coverage >= LARGE_COVERAGE:
        level = 5
    elif coverage >= MEDIUM_COVERAGE:
        level = 4
    else:
        level = 3
    return max(level, LOWEST_LEVELS[problem_type])


def lowest_severity_score(problem_type: str) -> int:
    """بتتستخدم لما مفيش صورة نحسب منها الحجم."""
    return SCORES[LOWEST_LEVELS[problem_type]]


def add_severity(problems, image_shape, vital_place=False):
    """بيضيف severity_score (من 100) لكل مشكلة الموديل لقاها."""
    scores = VITAL_PLACE_SCORES if vital_place else SCORES
    for problem in problems:
        problem_type = problem["problem_type"]
        level = severity_level(problem_type, problem_coverage(problems, problem_type, image_shape))
        problem["severity_score"] = scores[level]
    return problems
