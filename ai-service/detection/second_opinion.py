"""رأي تاني في اللي YOLO لقاه: CLIP بيبص على مكان المشكلة نفسه ويقول هي فعلًا كده ولا لأ."""

import cv2
import open_clip
import torch
from PIL import Image

DESCRIPTIONS = {
    "garbage": ["a photo of a pile of garbage on the street", "a photo of trash bags and litter"],
    "puddle": ["a photo of a puddle of water on the street", "a photo of a flooded street"],
    "pothole": ["a photo of a pothole in the road", "a photo of damaged broken asphalt"],
}
NO_PROBLEM = [
    "a photo of a clean street", "a photo of people", "a photo of a building", "a photo of cars on a road",
    "a photo of a market with goods for sale", "a photo of plants and flowers", "a photo of rocks and stones",
    "a photo of a river or the sea", "a photo of an indoor room",
]
# مشاكل حقيقية، بس مش من الأنواع اللي النظام بيستقبلها
OTHER_PROBLEMS = [
    "a photo of a building on fire with smoke", "a photo of a car accident", "a photo of a fallen tree",
    "a photo of a broken street light", "a photo of a collapsed building", "a photo of graffiti on a wall",
    "a photo of hanging electric wires", "a photo of a damaged wall", "a photo of a broken traffic sign",
]
# صور عادية، بتتضاف على NO_PROBLEM لما نحكم على الصورة كلها
ORDINARY_PHOTOS = [
    "a photo of an animal", "a photo of food", "a selfie of a person", "a screenshot of a website",
    "a photo of a document", "a photo of a street light", "a photo of a tree", "a photo of a landscape",
]
# عشان نعرف صورة بعد الإصلاح لمكان في الشارع ولا لحاجة تانية خالص
STREET_PLACES = [
    "a photo of a clean street", "a photo of a road", "a photo of a building", "a photo of a sidewalk",
    "a photo of cars on a road", "a photo of an empty lot", "a photo of trees and plants",
    "a photo of garbage on the street", "a photo of a puddle of water on the street", "a photo of a pothole in the road",
]
NOT_STREET_PLACES = [
    "a screenshot of a website", "a photo of a document", "a photo of food", "a selfie of a person",
    "an indoor room", "a photo of a computer screen", "a cartoon drawing", "a logo", "a close-up of an animal",
]
# أكبر جزء من شك YOLO ممكن CLIP يشيله
HIGHEST_RAISE = 0.6
# أقل من كده CLIP شبه متأكد إن المشكلة مش موجودة، فبنشيلها. في التجربة أقل بلاغ حقيقي كان 0.47
LOWEST_AGREEMENT = 0.20
# الصورة بتترفض لو شكلها كله من غير مشكلة، إلا لو إحنا متأكدين من المشكلة نفسها
SURE_NO_PROBLEM = 0.70
SURE_CONFIDENCE = 0.80


def load_descriptions(clip_model):
    """بيحوّل الجمل لأرقام مرة واحدة وقت تشغيل الخدمة."""
    tokenizer = open_clip.get_tokenizer("ViT-B-32")
    with torch.inference_mode():
        return {
            name: torch.nn.functional.normalize(clip_model.encode_text(tokenizer(sentences)), dim=-1)
            for name, sentences in {
                **DESCRIPTIONS,
                "no_problem": NO_PROBLEM,
                "other_problem": OTHER_PROBLEMS,
                "ordinary_photo": ORDINARY_PHOTOS,
                "street_place": STREET_PLACES,
                "not_street_place": NOT_STREET_PLACES,
            }.items()
        }


def combine(confidence, agreement):
    """بيعلّي ثقة YOLO على قد موافقة CLIP، ولو CLIP مش موافق بتفضل زي ما هي.

    الزيادة جزء من المسافة لحد 100%، فالصورة الأوضح لـ YOLO بتفضل أعلى من الأقل وضوحًا.
    """
    support = max(0.0, 2 * agreement - 1)  # 0 لو CLIP محتار أو رافض، و1 لو متأكد
    return confidence + HIGHEST_RAISE * support * (1 - confidence)


def _crop(image, box):
    x, y = int(box["x_min"]), int(box["y_min"])
    part = image[y:max(int(box["y_max"]), y + 1), x:max(int(box["x_max"]), x + 1)]
    return Image.fromarray(cv2.cvtColor(part, cv2.COLOR_BGR2RGB))


def add_second_opinion(problems, image, clip_model, preprocess, descriptions):
    """بيعلّي ثقة المشاكل اللي CLIP موافق عليها، وبيشيل اللي رافضها."""
    if not problems:
        return []

    crops = torch.stack([preprocess(_crop(image, problem["bounding_box"])) for problem in problems])
    with torch.inference_mode():
        crops = torch.nn.functional.normalize(clip_model.encode_image(crops), dim=-1)

    accepted = []
    for problem, crop in zip(problems, crops):
        # 100 هو نفس المقياس اللي CLIP اتدرب بيه
        matching = 100 * descriptions[problem["problem_type"]] @ crop
        others = 100 * descriptions["no_problem"] @ crop
        agreement = torch.cat([matching, others]).softmax(dim=0)[:len(matching)].sum().item()
        if agreement >= LOWEST_AGREEMENT:
            problem["confidence"] = combine(problem["confidence"], agreement)
            accepted.append(problem)
    return accepted


def _embed_photo(image, clip_model, preprocess):
    photo = preprocess(Image.fromarray(cv2.cvtColor(image, cv2.COLOR_BGR2RGB))).unsqueeze(0)
    with torch.inference_mode():
        return torch.nn.functional.normalize(clip_model.encode_image(photo), dim=-1)[0]


def is_street_photo(image, clip_model, preprocess, descriptions):
    """False لو الصورة سكرين شوت أو ورقة أو أوضة، مش مكان في الشارع.

    في التجربة صور الشوارع كانت 0.85 أو أكتر، والسكرين شوت والورق 0.01 أو أقل.
    """
    photo = _embed_photo(image, clip_model, preprocess)
    places = descriptions["street_place"]
    scores = 100 * torch.cat([places, descriptions["not_street_place"]]) @ photo
    return scores.softmax(dim=0)[:len(places)].sum().item() >= 0.5


def judge_photo(image, clip_model, preprocess, descriptions):
    """بيبص على الصورة كلها، ويرجع احتمال كل إجابة:

    other_problem: فيها مشكلة، بس مش من أنواعنا.
    no_problem: مفيهاش مشكلة.
    unclear: شكلها مشكلة من أنواعنا. لو YOLO ما حددهاش يبقى الصورة محتاجة تكون أوضح.
    """
    photo = _embed_photo(image, clip_model, preprocess)

    answers = {
        "other_problem": descriptions["other_problem"],
        "no_problem": torch.cat([descriptions["no_problem"], descriptions["ordinary_photo"]]),
        "unclear": torch.cat([descriptions[name] for name in DESCRIPTIONS]),
    }
    scores = torch.stack([torch.logsumexp(100 * sentences @ photo, dim=0) for sentences in answers.values()])
    return dict(zip(answers, scores.softmax(dim=0).tolist()))


def decide(problems, photo_answers):
    """بيرجع المشاكل المقبولة وسبب الرفض. السبب None لو الصورة اتقبلت."""
    if not problems:
        return [], max(photo_answers, key=photo_answers.get)

    sure_of_problem = max(problem["confidence"] for problem in problems) >= SURE_CONFIDENCE
    if photo_answers["no_problem"] >= SURE_NO_PROBLEM and not sure_of_problem:
        return [], "no_problem"
    return problems, None
