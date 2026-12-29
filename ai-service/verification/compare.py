"""مقارنة صورة المشكلة قبل الإصلاح بصورتها بعده.

النتيجة رأي مساعد للأدمن مش قرار نهائي: الموديل ما بيتأكدش إن الصورتين من نفس المكان.
"""

import cv2
import numpy as np

from detection.detect import detect_problem
from detection.second_opinion import is_street_photo, judge_photo
from duplicate.similarity import cosine_similarity, get_image_embedding
from severity.severity import problem_coverage

SAME_PHOTO_SIMILARITY = 0.98
# أقل نسبة تصليح نقول عندها إن المشكلة اتحلت. في التجربة الصور النضيفة كانت 88 أو أكتر
FIXED_SCORE = 80
# لو CLIP شايف المشكلة في الصورة الأولى أقل من كده، بنقارن بالرقم ده عشان النسبة ما تتأثرش برقم صغير
LOWEST_VISIBILITY = 0.5


def repair_score(before, after):
    """نسبة التصليح من 0 لـ 100، أو None لو المشكلة مش باينة في الصورة الأولى فمفيش حاجة نقيس عليها.

    before وafter: (المساحة اللي المشاكل مغطياها، احتمال إن الصورة فيها مشكلة). الاتنين من 0 لـ 1.
    الباقي من المشكلة هو الأكبر من القياسين، عشان لو واحد فاته حاجة التاني يلحقها.
    """
    coverage_before, visibility_before = before
    coverage_after, visibility_after = after
    if coverage_before <= 0:
        return None
    remaining = max(coverage_after / coverage_before,
                    visibility_after / max(visibility_before, LOWEST_VISIBILITY))
    return round((1 - min(remaining, 1)) * 100, 1)


def _read_image(path):
    # imread مش بيفتح المسارات العربي على ويندوز
    return cv2.imdecode(np.fromfile(path, dtype=np.uint8), cv2.IMREAD_COLOR)


def _look_at(image, clip, yolo_model):
    """بيرجع أنواع المشاكل اللي في الصورة، والقياسين اللي repair_score محتاجهم."""
    problems = detect_problem(image, yolo_model)
    types = {problem["problem_type"] for problem in problems}
    coverage = sum(problem_coverage(problems, name, image.shape) for name in types)
    return types, (min(coverage, 1.0), judge_photo(image, *clip)["unclear"])


def decide(before_types, after_types, similarity, score):
    if similarity >= SAME_PHOTO_SIMILARITY:
        return "same_photo"
    if before_types & after_types:
        return "problem_still_visible"
    if not before_types or after_types:
        # يا إما الموديل ما شافش المشكلة من الأول، يا إما شاف مشكلة تانية (غالبًا مكان مختلف)
        return "needs_review"
    # الموديل ما لقاش مشكلة، بس CLIP لسه شايفها
    return "looks_fixed" if score is not None and score >= FIXED_SCORE else "needs_review"


def verify_resolution(before_image_path, after_image_path, clip_model, clip_preprocess, yolo_model,
                      descriptions):
    before_embedding = get_image_embedding(before_image_path, clip_model, clip_preprocess)
    after_embedding = get_image_embedding(after_image_path, clip_model, clip_preprocess)
    similarity = cosine_similarity(before_embedding, after_embedding)

    clip = (clip_model, clip_preprocess, descriptions)
    before_types, before = _look_at(_read_image(before_image_path), clip, yolo_model)
    after_image = _read_image(after_image_path)
    after_types, after = _look_at(after_image, clip, yolo_model)
    if similarity >= SAME_PHOTO_SIMILARITY:
        score = 0.0
    elif is_street_photo(after_image, *clip):
        score = repair_score(before, after)
    else:
        # سكرين شوت أو ورقة مثلًا: مفيهاش مشكلة، بس ده مش معناه إن المكان اتصلح
        score = None

    return {
        "decision": decide(before_types, after_types, similarity, score),
        "repair_score": score,
        "change_score": round(min(max((1 - similarity) * 100, 0), 100), 1),
        "similarity": similarity,
        "problems_before": sorted(before_types),
        "problems_after": sorted(after_types),
    }
