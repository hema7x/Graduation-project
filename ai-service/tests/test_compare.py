import unittest

from verification.compare import decide, repair_score


class DecideTests(unittest.TestCase):
    def test_reused_photo_is_reported_first(self):
        self.assertEqual(decide({"pothole"}, {"pothole"}, 0.99, 95), "same_photo")

    def test_problem_still_detected(self):
        self.assertEqual(decide({"pothole"}, {"pothole", "garbage"}, 0.7, 95), "problem_still_visible")

    def test_problem_gone(self):
        self.assertEqual(decide({"pothole"}, set(), 0.7, 95), "looks_fixed")

    def test_undetected_before_photo_is_not_proof(self):
        self.assertEqual(decide(set(), set(), 0.7, None), "needs_review")

    def test_different_problem_in_after_photo_needs_review(self):
        self.assertEqual(decide({"pothole"}, {"garbage"}, 0.65, 95), "needs_review")

    def test_a_problem_only_clip_still_sees_needs_review(self):
        self.assertEqual(decide({"garbage"}, set(), 0.7, 30), "needs_review")


class RepairScoreTests(unittest.TestCase):
    def test_clean_photo_is_almost_fully_repaired(self):
        self.assertEqual(repair_score((0.5, 0.9), (0, 0.009)), 99)

    def test_part_of_the_problem_is_left(self):
        self.assertEqual(repair_score((0.5, 0.9), (0.2, 0.18)), 60)

    def test_the_worse_measure_counts(self):
        self.assertEqual(repair_score((0.5, 0.8), (0, 0.4)), 50)

    def test_a_bigger_problem_is_not_negative(self):
        self.assertEqual(repair_score((0.2, 0.9), (0.6, 0.9)), 0)

    def test_nothing_to_measure_without_a_problem_before(self):
        self.assertIsNone(repair_score((0, 0.1), (0, 0)))
