import csv
import unittest

from severity.severity import add_severity, problem_coverage, severity_level
from severity.vital_places import PLACES_FILE, is_vital_place


def problem(problem_type, x_min, y_min, x_max, y_max):
    return {"problem_type": problem_type,
            "bounding_box": {"x_min": x_min, "y_min": y_min, "x_max": x_max, "y_max": y_max}}


class SeverityTests(unittest.TestCase):
    def test_level_goes_from_three_to_five_with_the_size(self):
        self.assertEqual([severity_level("garbage", c) for c in (0, 0.05, 0.1, 0.29, 0.3, 1)], [3, 3, 4, 4, 5, 5])

    def test_overlapping_boxes_are_counted_once(self):
        problems = [problem("garbage", 0, 0, 50, 100), problem("garbage", 25, 0, 50, 100), problem("puddle", 0, 0, 100, 100)]
        self.assertAlmostEqual(problem_coverage(problems, "garbage", (100, 100, 3)), 0.5)

    def test_every_problem_type_is_raised_near_a_vital_place(self):
        for vital, small, large in ((False, [60, 60, 80], [85] * 3), (True, [90, 90, 95], [98] * 3)):
            for size, scores in ((5, small), (100, large)):
                problems = [problem(name, 0, 0, size, size) for name in ("garbage", "puddle", "pothole")]
                add_severity(problems, (100, 100, 3), vital)
                self.assertEqual([p["severity_score"] for p in problems], scores)


class PlaceTests(unittest.TestCase):
    def test_place_in_the_citizen_words(self):
        for note in ("قدام مدرسة النصر", "جنب المستشفى العام", "أمام الجامعة", "قصاد قسم الشرطة", "جنب أمن الدولة", "على الطريق السريع",
                     "جنب البنزينة", "قدام محطة بنزين", "أمام محطة الوقود", "next to the gas station",
                     "قدام البنك الأهلي", "تحت الكوبري", "في النفق", "جنب مصنع", "محطة الكهرباء", "جنب محول كهربا", "محطة مياه",
                     "محطة الصرف", "مستودع أنابيب", "دار أيتام", "دار المسنين", "المنطقة الأثرية", "أمام الميناء",
                     "next to the bank", "under the bridge", "near two factories", "at the port",
                     "in front of a Hospital", "next to schools", "قدام الجامع", "جنب الكنيسة", "أمام الاستاد", "عند محطة المترو",
                     "near the embassy"):
            self.assertTrue(is_vital_place(None, None, note), note)
        for note in ("", "قدام صيدلية", "الشارع مقفول بالكامل", "شارع جانبي", "next to a courtyard", "ريحة بنزين في الشارع", "تسريب مياه صرف",
                     "قدام مطعم", "جنب الكافيه", "في الحديقة العامة", "Port Said", "Luxor West Bank", "next to a restaurant"):
            self.assertFalse(is_vital_place(None, None, note), note)

    def test_place_from_the_report_location(self):
        self.assertTrue(is_vital_place(30.0324, 31.2107))  # جوه مدرسة في الدقي
        self.assertTrue(is_vital_place(30.0336, 31.2107))  # حوالي 36 متر من سورها
        self.assertFalse(is_vital_place(30.0338, 31.2107))  # حوالي 58 متر من سورها
        self.assertFalse(is_vital_place(25.0, 28.0))

    def test_every_agreed_kind_is_in_the_file(self):
        with PLACES_FILE.open(encoding="utf-8", newline="") as file:
            kinds = {row["kind"] for row in csv.DictReader(file)}
        self.assertLessEqual({"hospital", "school", "fuel_station", "bank", "power_station", "water_station", "gas_facility",
                              "factory", "care_home", "port", "historic_site"}, kinds)
        self.assertFalse({"park", "restaurant", "cafe", "pharmacy"} & kinds)
