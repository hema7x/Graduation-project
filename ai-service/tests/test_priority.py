import unittest

from priority.priority import calculate_priority, location_context_score_from_hotspot


class PriorityTests(unittest.TestCase):
    def test_old_pothole_with_many_reports_is_high(self):
        self.assertGreaterEqual(calculate_priority("pothole", 8, 25), 60)

    def test_new_garbage_with_one_report_is_low(self):
        self.assertLess(calculate_priority("garbage", 1, 1), 45)

    def test_puddle_with_some_reports_is_medium(self):
        self.assertTrue(45 <= calculate_priority("puddle", 3, 10) < 60)

    def test_hotspot_raises_the_priority(self):
        location = location_context_score_from_hotspot(9)
        self.assertGreater(calculate_priority("pothole", 1, 1, location), calculate_priority("pothole", 1, 1))

    def test_severity_of_the_photo_is_used(self):
        self.assertAlmostEqual(calculate_priority("garbage", 0, 0, severity_score=80), 56)

    def test_high_severity_alone_makes_the_priority_high(self):
        for severity in (85, 90, 98):
            self.assertGreaterEqual(calculate_priority("garbage", 0, 0, severity_score=severity), 58)

    def test_unknown_problem_type_is_refused(self):
        with self.assertRaises(ValueError):
            calculate_priority("streetlight", 1, 1)
