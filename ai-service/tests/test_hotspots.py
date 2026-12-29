import unittest

from hotspots.clustering import find_hotspots


def report(report_id, lat, lng):
    return {"id": report_id, "lat": lat, "lng": lng}


class HotspotTests(unittest.TestCase):
    def test_close_reports_are_grouped_and_far_ones_are_left_out(self):
        first = [report("a1", 30.0444, 31.2357), report("a2", 30.0446, 31.2358), report("a3", 30.0443, 31.2359)]
        second = [report("b1", 30.0500, 31.2500), report("b2", 30.0502, 31.2501), report("b3", 30.0498, 31.2502)]
        far = [report("c1", 29.9, 31.1), report("c2", 30.2, 31.5)]
        hotspots = find_hotspots(first + second + far)
        self.assertEqual([h["report_ids"] for h in hotspots], [["a1", "a2", "a3"], ["b1", "b2", "b3"]])

    def test_no_reports(self):
        self.assertEqual(find_hotspots([]), [])
