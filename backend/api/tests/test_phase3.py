import unittest

from app.models import TripPin


class TestPhase3Backend(unittest.TestCase):
    def test_trip_pin_table_schema(self):
        cols = TripPin.__table__.c
        for name in ("id", "trip_id", "user_id", "pin_type", "label", "lat", "lng", "created_at"):
            self.assertIn(name, cols)
        self.assertTrue(cols.user_id.nullable)
        self.assertEqual(list(cols.user_id.foreign_keys)[0].ondelete, "SET NULL")
        self.assertEqual(list(cols.trip_id.foreign_keys)[0].ondelete, "CASCADE")


if __name__ == "__main__":
    unittest.main()
