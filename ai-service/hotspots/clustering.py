import numpy as np
from sklearn.cluster import DBSCAN

EARTH_RADIUS_METERS = 6371000


def find_hotspots(reports, eps_meters=100, min_samples=3):
    if len(reports) == 0:
        return []

    coordinates = np.radians([[r["lat"], r["lng"]] for r in reports])
    eps_radians = eps_meters / EARTH_RADIUS_METERS

    clustering = DBSCAN(eps=eps_radians, min_samples=min_samples, metric="haversine").fit(coordinates)
    labels = clustering.labels_

    hotspots = []
    for cluster_id in sorted(set(labels)):
        if cluster_id == -1:
            continue

        member_indices = [i for i, label in enumerate(labels) if label == cluster_id]
        member_reports = [reports[i] for i in member_indices]

        center_lat = float(np.mean([r["lat"] for r in member_reports]))
        center_lng = float(np.mean([r["lng"] for r in member_reports]))

        hotspots.append(
            {
                "cluster_id": int(cluster_id),
                "report_ids": [r["id"] for r in member_reports],
                "center_lat": center_lat,
                "center_lng": center_lng,
                "report_count": len(member_reports),
            }
        )

    return hotspots
