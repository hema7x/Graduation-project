import unittest

import numpy as np
import torch

from detection.detect import keep_highest_confidence
from detection.second_opinion import add_second_opinion, combine, decide


def problem(problem_type, confidence, x_min=0, x_max=100):
    return {"problem_type": problem_type, "confidence": confidence,
            "bounding_box": {"x_min": x_min, "y_min": 0, "x_max": x_max, "y_max": 100}}


class SecondLookTests(unittest.TestCase):
    def confidence_after(self, *second_look):
        problems = keep_highest_confidence([problem("garbage", 0.7)], list(second_look))
        self.assertEqual(len(problems), 1)
        return problems[0]["confidence"]

    def test_higher_confidence_for_the_same_problem_is_used(self):
        self.assertEqual(self.confidence_after(problem("garbage", 0.8, 5, 100)), 0.8)

    def test_confidence_never_drops(self):
        self.assertEqual(self.confidence_after(problem("garbage", 0.5)), 0.7)
        self.assertEqual(self.confidence_after(), 0.7)

    def test_other_problems_are_ignored(self):
        self.assertEqual(self.confidence_after(problem("puddle", 0.9), problem("garbage", 0.9, 90, 200)), 0.7)


class SecondOpinionTests(unittest.TestCase):
    def test_confidence_rises_when_both_models_agree(self):
        self.assertAlmostEqual(combine(0.65, 1.0), 0.86)

    def test_confidence_stays_when_the_second_model_disagrees(self):
        self.assertEqual(combine(0.65, 0.09), 0.65)

    def test_clearer_photos_keep_a_higher_confidence(self):
        scores = [combine(confidence, 0.99) for confidence in (0.45, 0.65, 0.8, 0.9)]
        self.assertEqual(scores, sorted(scores))
        self.assertGreater(scores[-1] - scores[0], 0.15)
        self.assertLess(scores[-1], 1)

    def test_a_problem_the_second_model_rejects_is_removed(self):
        class FakeClip:
            """أول مشكلة شبه الوصف، والتانية مش شبهه."""

            def encode_image(self, images):
                return torch.tensor([[1.0, 0.0], [0.0, 1.0]])

        descriptions = {"garbage": torch.tensor([[1.0, 0.0]]), "no_problem": torch.tensor([[0.0, 1.0]])}
        problems = [problem("garbage", 0.7), problem("garbage", 0.65)]
        image = np.zeros((100, 100, 3), dtype=np.uint8)
        accepted = add_second_opinion(problems, image, FakeClip(), lambda _: torch.zeros(1), descriptions)
        self.assertEqual(accepted, problems[:1])
        self.assertGreater(accepted[0]["confidence"], 0.8)


class RejectionTests(unittest.TestCase):
    def answers(self, other_problem=0.0, no_problem=0.0, unclear=0.0):
        return {"other_problem": other_problem, "no_problem": no_problem, "unclear": unclear}

    def test_reason_is_the_most_likely_answer(self):
        self.assertEqual(decide([], self.answers(other_problem=0.8)), ([], "other_problem"))
        self.assertEqual(decide([], self.answers(no_problem=0.8)), ([], "no_problem"))
        self.assertEqual(decide([], self.answers(unclear=0.8)), ([], "unclear"))

    def test_unsure_problem_in_an_ordinary_photo_is_rejected(self):
        self.assertEqual(decide([problem("garbage", 0.72)], self.answers(no_problem=0.75)), ([], "no_problem"))

    def test_real_problems_are_accepted(self):
        sure, unsure = [problem("garbage", 0.9)], [problem("garbage", 0.46)]
        self.assertEqual(decide(sure, self.answers(no_problem=0.85)), (sure, None))
        self.assertEqual(decide(unsure, self.answers(no_problem=0.29, unclear=0.67)), (unsure, None))
        self.assertEqual(decide(unsure, self.answers(other_problem=0.9)), (unsure, None))
