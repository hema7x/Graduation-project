import os
from contextlib import asynccontextmanager
from typing import List

import cv2
import numpy as np
from fastapi import FastAPI, File, Form, HTTPException, UploadFile
from PIL import UnidentifiedImageError
from pydantic import BaseModel, Field

from detection.detect import detect_problem, find_problems, load_detection_model
from detection.second_opinion import add_second_opinion, decide, judge_photo, load_descriptions
from duplicate.similarity import is_possible_duplicate, load_clip_model
from hotspots.clustering import find_hotspots
from priority.priority import calculate_priority, location_context_score_from_hotspot
from severity.severity import LOWEST_LEVELS, add_severity
from severity.vital_places import is_vital_place
from verification.compare import verify_resolution

KNOWN_PROBLEM_TYPES = set(LOWEST_LEVELS)

ml_models = {}


@asynccontextmanager
async def lifespan(app: FastAPI):
    print("Loading the AI models...")
    ml_models["yolo_model"] = load_detection_model()
    ml_models["clip_model"], ml_models["clip_preprocess"] = load_clip_model()
    ml_models["descriptions"] = load_descriptions(ml_models["clip_model"])
    # أول تحليل بيكون بطيء، فبنعمله هنا بدل ما أول مواطن يستناه
    detect_problem(np.zeros((640, 640, 3), dtype=np.uint8), ml_models["yolo_model"])
    print("All AI models are loaded.")

    yield

    ml_models.clear()


app = FastAPI(lifespan=lifespan)


class ReportForDuplicateCheck(BaseModel):
    image_path: str
    lat: float = Field(ge=-90, le=90)
    lng: float = Field(ge=-180, le=180)
    problem_type: str


class CheckDuplicateRequest(BaseModel):
    report_a: ReportForDuplicateCheck
    report_b: ReportForDuplicateCheck


class ReportPoint(BaseModel):
    id: str
    lat: float = Field(ge=-90, le=90)
    lng: float = Field(ge=-180, le=180)


class VerifyResolutionRequest(BaseModel):
    before_image_path: str
    after_image_path: str


class PriorityRequest(BaseModel):
    problem_type: str
    similar_reports_count: int = Field(ge=0)
    days_open: float = Field(ge=0)
    hotspot_report_count: int = Field(default=0, ge=0)
    severity_score: float | None = Field(default=None, ge=0, le=100)


@app.get("/health")
def health():
    return {"status": "ok"}


# دالة عادية مش async: الموديل بيشتغل في thread لوحده، فالخدمة تفضل ترد على باقي الطلبات
@app.post("/ai/analyze-image")
def analyze_image(
    file: UploadFile = File(...),
    latitude: float | None = Form(default=None, ge=-90, le=90),
    longitude: float | None = Form(default=None, ge=-180, le=180),
    place_note: str = Form(default="", max_length=1000),
):
    contents = np.frombuffer(file.file.read(), dtype=np.uint8)
    try:
        image = cv2.imdecode(contents, cv2.IMREAD_COLOR) if contents.size else None
    except cv2.error:
        image = None
    if image is None:
        raise HTTPException(status_code=400, detail="الصورة غير صالحة أو تالفة")

    problems = find_problems(image, ml_models["yolo_model"])
    clip = (ml_models["clip_model"], ml_models["clip_preprocess"], ml_models["descriptions"])
    problems = add_second_opinion(problems, image, *clip)
    problems, rejection_reason = decide(problems, judge_photo(image, *clip))
    detections = add_severity(problems, image.shape, is_vital_place(latitude, longitude, place_note))

    return {
        "detections": detections,
        "rejection_reason": rejection_reason,
        "location": {"latitude": latitude, "longitude": longitude},
    }


@app.post("/ai/check-duplicate")
def check_duplicate(request: CheckDuplicateRequest):
    for report in (request.report_a, request.report_b):
        if report.problem_type not in KNOWN_PROBLEM_TYPES:
            raise HTTPException(
                status_code=400,
                detail=f"نوع المشكلة '{report.problem_type}' غير معروف. الأنواع المسموحة: {sorted(KNOWN_PROBLEM_TYPES)}",
            )
        if not os.path.exists(report.image_path):
            raise HTTPException(status_code=404, detail=f"الصورة غير موجودة: {report.image_path}")

    report_a = {
        "image_path": request.report_a.image_path,
        "lat": request.report_a.lat,
        "lng": request.report_a.lng,
        "problem_type": request.report_a.problem_type,
    }
    report_b = {
        "image_path": request.report_b.image_path,
        "lat": request.report_b.lat,
        "lng": request.report_b.lng,
        "problem_type": request.report_b.problem_type,
    }

    try:
        return is_possible_duplicate(
            report_a, report_b, ml_models["clip_model"], ml_models["clip_preprocess"]
        )
    except UnidentifiedImageError:
        raise HTTPException(status_code=422, detail="صورة من الصورتين تالفة أو غير مدعومة")


@app.post("/ai/hotspots")
def hotspots(reports: List[ReportPoint]):
    reports_as_dicts = [report.model_dump() for report in reports]
    return find_hotspots(reports_as_dicts)


@app.post("/ai/priority")
def priority(request: PriorityRequest):
    if request.problem_type not in KNOWN_PROBLEM_TYPES:
        raise HTTPException(
            status_code=400,
            detail=f"نوع المشكلة '{request.problem_type}' غير معروف. الأنواع المسموحة: {sorted(KNOWN_PROBLEM_TYPES)}",
        )

    location_context_score = location_context_score_from_hotspot(request.hotspot_report_count)

    score = calculate_priority(
        problem_type=request.problem_type,
        similar_reports_count=request.similar_reports_count,
        days_open=request.days_open,
        location_context_score=location_context_score,
        severity_score=request.severity_score,
    )

    return {
        "priority_score": round(score, 2),
        "location_context_score": location_context_score,
    }


@app.post("/ai/verify-resolution")
def verify_resolution_endpoint(request: VerifyResolutionRequest):
    if not os.path.exists(request.before_image_path):
        raise HTTPException(status_code=404, detail=f"الصورة غير موجودة: {request.before_image_path}")
    if not os.path.exists(request.after_image_path):
        raise HTTPException(status_code=404, detail=f"الصورة غير موجودة: {request.after_image_path}")

    try:
        return verify_resolution(
            request.before_image_path,
            request.after_image_path,
            ml_models["clip_model"],
            ml_models["clip_preprocess"],
            ml_models["yolo_model"],
            ml_models["descriptions"],
        )
    except UnidentifiedImageError:
        raise HTTPException(status_code=422, detail="صورة من الصورتين تالفة أو غير مدعومة")
