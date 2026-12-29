"""حساب أولوية البلاغ من الخطورة والتكرار والمدة والمكان."""

from severity.severity import LOWEST_LEVELS, lowest_severity_score

# الخطورة هي الأساس: الأولوية بتعلى معاها، والباقي بيزوّد عليها
WEIGHT_SEVERITY = 0.70
WEIGHT_RECURRENCE = 0.15
WEIGHT_LOCATION_CONTEXT = 0.10
WEIGHT_DURATION = 0.05


def location_context_score_from_hotspot(report_count_in_cluster: int, saturation_count: int = 10) -> float:
    if report_count_in_cluster <= 0:
        return 0.0
    return min(report_count_in_cluster / saturation_count * 100, 100.0)


def calculate_priority(
    problem_type: str,
    similar_reports_count: int,
    days_open: float,
    location_context_score: float = 0,
    severity_score: float | None = None,
) -> float:
    if problem_type not in LOWEST_LEVELS:
        raise ValueError(
            f"نوع المشكلة '{problem_type}' غير معروف. الأنواع المسموحة: {list(LOWEST_LEVELS)}"
        )

    if severity_score is None:
        severity_score = lowest_severity_score(problem_type)
    recurrence_score = min(similar_reports_count / 10 * 100, 100)
    duration_score = min(days_open / 30 * 100, 100)

    priority = (
        severity_score * WEIGHT_SEVERITY
        + recurrence_score * WEIGHT_RECURRENCE
        + duration_score * WEIGHT_DURATION
        + location_context_score * WEIGHT_LOCATION_CONTEXT
    )
    return priority
