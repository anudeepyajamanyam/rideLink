import asyncio
import unittest
from unittest.mock import patch

from app.sos_relay import (
    SmtpEmailProvider,
    SosContactPayload,
    StubSmsProvider,
    build_sos_text,
)


class TestSosRelay(unittest.TestCase):
    def test_build_sos_text_includes_coords_and_medical(self):
        text = build_sos_text(
            sender_name="Anudeep",
            lat=12.9716,
            lng=77.5946,
            silent=True,
            medical_summary="Blood: O+",
        )
        self.assertIn("SILENT SOS", text)
        self.assertIn("12.97160,77.59460", text)
        self.assertIn("Blood: O+", text)

    def test_stub_sms_never_pretends_sent(self):
        provider = StubSmsProvider()
        res_empty = asyncio.run(provider.send_sos_sms([], "hi"))
        self.assertEqual(res_empty.status, "skipped")

        res = asyncio.run(
            provider.send_sos_sms(
                [SosContactPayload(name="Mom", phone="+919999999999")], "SOS"
            )
        )
        self.assertEqual(res.status, "not_configured")
        self.assertEqual(res.sent_to, [])
        self.assertEqual(res.failed_to, ["+919999999999"])

    def test_smtp_email_not_configured_without_host(self):
        provider = SmtpEmailProvider(host="", from_addr="")
        res = asyncio.run(
            provider.send_sos_email(
                [SosContactPayload(name="Mom", email="mom@example.com")],
                "SOS",
                "Help",
            )
        )
        self.assertEqual(res.status, "not_configured")
        self.assertEqual(res.failed_to, ["mom@example.com"])

    def test_smtp_email_sent_and_partial_failure(self):
        provider = SmtpEmailProvider(host="smtp.example.com", from_addr="sos@alongside.app")

        def fake_send(to_email, subject, body):
            if to_email == "bad@example.com":
                raise RuntimeError("SMTP down")

        with patch.object(provider, "_send_sync", side_effect=fake_send):
            res = asyncio.run(
                provider.send_sos_email(
                    [
                        SosContactPayload(name="A", email="good@example.com"),
                        SosContactPayload(name="B", email="bad@example.com"),
                    ],
                    "SOS",
                    "Help",
                )
            )
        self.assertEqual(res.status, "partial")
        self.assertEqual(res.sent_to, ["good@example.com"])
        self.assertEqual(res.failed_to, ["bad@example.com"])


if __name__ == "__main__":
    unittest.main()
