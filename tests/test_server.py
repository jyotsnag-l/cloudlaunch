import unittest

from app.server import route


class RouteTests(unittest.TestCase):
    def test_home(self):
        status, _, body = route("/")
        self.assertEqual(status, 200)
        self.assertIn("CloudLaunch", body)

    def test_health(self):
        status, _, body = route("/health")
        self.assertEqual(status, 200)
        self.assertIn('"ok"', body)

    def test_unknown_page(self):
        self.assertEqual(route("/nope")[0], 404)


if __name__ == "__main__":
    unittest.main()
