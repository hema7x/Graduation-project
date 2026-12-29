import math
import os
from functools import lru_cache

import numpy as np
import open_clip
import torch
from PIL import Image


def load_clip_model():
    model, _, preprocess = open_clip.create_model_and_transforms(
        "ViT-B-32", pretrained="openai"
    )
    model.eval()
    return model, preprocess


def get_image_embedding(image_path, model, preprocess):
    # وقت التعديل والحجم جزء من المفتاح، فلو الصورة اتغيرت بتتحسب من جديد
    stat = os.stat(image_path)
    return _cached_embedding(image_path, stat.st_mtime_ns, stat.st_size, model, preprocess)


@lru_cache(maxsize=512)
def _cached_embedding(image_path, _modified, _size, model, preprocess):
    with Image.open(image_path) as image:
        image_input = preprocess(image.convert("RGB")).unsqueeze(0)

    with torch.inference_mode():
        embedding = model.encode_image(image_input)

    return embedding[0].numpy()


def haversine_distance(lat1, lng1, lat2, lng2):
    earth_radius_meters = 6371000

    phi1 = math.radians(lat1)
    phi2 = math.radians(lat2)
    delta_phi = math.radians(lat2 - lat1)
    delta_lambda = math.radians(lng2 - lng1)

    a = (
        math.sin(delta_phi / 2) ** 2
        + math.cos(phi1) * math.cos(phi2) * math.sin(delta_lambda / 2) ** 2
    )
    c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))

    return earth_radius_meters * c


def cosine_similarity(embedding_a, embedding_b):
    return float(
        np.dot(embedding_a, embedding_b)
        / (np.linalg.norm(embedding_a) * np.linalg.norm(embedding_b))
    )


def is_possible_duplicate(
    report_a,
    report_b,
    model,
    preprocess,
    max_distance_meters=50,
):
    """العمر مش شرط: الباك إند بيبعت البلاغات المفتوحة بس، ولو المشكلة لسه مفتوحة فهي نفس المشكلة."""
    if report_a["problem_type"] != report_b["problem_type"]:
        return {"decision": "different", "reason": "نوع مختلف", "similarity": None}

    distance = haversine_distance(
        report_a["lat"], report_a["lng"], report_b["lat"], report_b["lng"]
    )
    if distance > max_distance_meters:
        return {"decision": "different", "reason": "بعيدين جغرافيًا", "similarity": None}

    embedding_a = get_image_embedding(report_a["image_path"], model, preprocess)
    embedding_b = get_image_embedding(report_b["image_path"], model, preprocess)

    similarity = cosine_similarity(embedding_a, embedding_b)

    if similarity >= 0.95:
        decision = "duplicate_confirmed"
    elif similarity >= 0.80:
        decision = "possible_duplicate_needs_review"
    else:
        decision = "different"

    return {"decision": decision, "reason": "تشابه بصري", "similarity": similarity}
