import hashlib
import unittest

from app.main import _check_reset_rate_limit, _reset_rate_limit
from app.models import Expense, PasswordResetToken


class TestPhase2Backend(unittest.TestCase):
    def test_expense_paid_by_allows_null_for_user_deletion(self):
        col = Expense.__table__.c.paid_by_user_id
        self.assertTrue(col.nullable)
        fks = list(col.foreign_keys)
        self.assertEqual(len(fks), 1)
        self.assertEqual(fks[0].ondelete, "SET NULL")

    def test_expense_has_amount_paise_and_custom_shares(self):
        cols = Expense.__table__.c
        self.assertIn("amount_paise", cols)
        self.assertIn("custom_shares", cols)

    def test_password_reset_token_table_stores_hash_only(self):
        cols = PasswordResetToken.__table__.c
        self.assertIn("token_hash", cols)
        self.assertIn("expires_at", cols)
        self.assertIn("used_at", cols)
        self.assertNotIn("token", cols)
        raw = "sample-secret-token"
        digest = hashlib.sha256(raw.encode("utf-8")).hexdigest()
        self.assertEqual(len(digest), 64)

    def test_reset_rate_limit_blocks_after_max_hits(self):
        _reset_rate_limit.clear()
        for _ in range(5):
            self.assertTrue(_check_reset_rate_limit("em:test@example.com", max_hits=5, window_sec=60))
        self.assertFalse(_check_reset_rate_limit("em:test@example.com", max_hits=5, window_sec=60))


if __name__ == "__main__":
    unittest.main()
