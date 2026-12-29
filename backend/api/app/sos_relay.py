"""Provider-agnostic SOS alert relay.

Supports:
- Live room broadcast (via Valkey pub/sub or in-memory WebSocket rooms)
- Configurable SMTP email delivery to emergency contacts
- Pluggable SMS gateway interface (ships with a no-key stub reporting
  honestly that automated SMS is not configured)
"""

from __future__ import annotations

import asyncio
import smtplib
from abc import ABC, abstractmethod
from dataclasses import dataclass, field
from email.message import EmailMessage
from typing import Any


@dataclass(frozen=True)
class SosContactPayload:
    name: str
    phone: str = ""
    email: str = ""


@dataclass(frozen=True)
class ChannelDelivery:
    status: str  # "sent" | "partial" | "failed" | "not_configured" | "skipped"
    sent_to: list[str] = field(default_factory=list)
    failed_to: list[str] = field(default_factory=list)
    detail: str = ""

    def to_dict(self) -> dict[str, Any]:
        return {
            "status": self.status,
            "sent_to": self.sent_to,
            "failed_to": self.failed_to,
            "detail": self.detail,
        }


class EmailProvider(ABC):
    @abstractmethod
    async def send_sos_email(
        self,
        recipients: list[SosContactPayload],
        subject: str,
        body: str,
    ) -> ChannelDelivery: ...


class SmsProvider(ABC):
    @abstractmethod
    async def send_sos_sms(
        self,
        recipients: list[SosContactPayload],
        body: str,
    ) -> ChannelDelivery: ...


class StubSmsProvider(SmsProvider):
    """No-key placeholder SMS gateway. Never pretends an SMS was sent."""

    async def send_sos_sms(
        self,
        recipients: list[SosContactPayload],
        body: str,
    ) -> ChannelDelivery:
        phones = [r.phone.strip() for r in recipients if r.phone.strip()]
        if not phones:
            return ChannelDelivery(
                status="skipped",
                detail="No phone numbers provided.",
            )
        return ChannelDelivery(
            status="not_configured",
            failed_to=phones,
            detail="Automated SMS gateway is not configured on the server; use sms: composer fallback.",
        )


class SmtpEmailProvider(EmailProvider):
    def __init__(
        self,
        host: str = "",
        port: int = 587,
        username: str = "",
        password: str = "",
        from_addr: str = "",
        use_tls: bool = True,
    ) -> None:
        self.host = host.strip()
        self.port = port
        self.username = username.strip()
        self.password = password
        self.from_addr = from_addr.strip() or self.username
        self.use_tls = use_tls

    def _send_sync(self, to_email: str, subject: str, body: str) -> None:
        msg = EmailMessage()
        msg["Subject"] = subject
        msg["From"] = self.from_addr
        msg["To"] = to_email
        msg.set_content(body)

        with smtplib.SMTP(self.host, self.port, timeout=10) as smtp:
            if self.use_tls:
                smtp.starttls()
            if self.username:
                smtp.login(self.username, self.password)
            smtp.send_message(msg)

    async def send_sos_email(
        self,
        recipients: list[SosContactPayload],
        subject: str,
        body: str,
    ) -> ChannelDelivery:
        emails = [r.email.strip() for r in recipients if r.email.strip()]
        if not emails:
            return ChannelDelivery(
                status="skipped",
                detail="No emergency email addresses provided.",
            )
        if not self.host or not self.from_addr:
            return ChannelDelivery(
                status="not_configured",
                failed_to=emails,
                detail="SMTP email is not configured on the server.",
            )

        sent: list[str] = []
        failed: list[str] = []
        errors: list[str] = []
        for addr in emails:
            try:
                await asyncio.to_thread(self._send_sync, addr, subject, body)
                sent.append(addr)
            except Exception as exc:
                failed.append(addr)
                errors.append(f"{addr}: {type(exc).__name__}")

        if sent and not failed:
            return ChannelDelivery(
                status="sent",
                sent_to=sent,
                detail=f"Email sent to {len(sent)} contact(s).",
            )
        if sent and failed:
            return ChannelDelivery(
                status="partial",
                sent_to=sent,
                failed_to=failed,
                detail=f"Email sent to {len(sent)}, failed for {len(failed)} ({', '.join(errors)}).",
            )
        return ChannelDelivery(
            status="failed",
            failed_to=failed,
            detail=f"Email delivery failed ({', '.join(errors)}).",
        )


def build_sos_text(
    *,
    sender_name: str,
    lat: float,
    lng: float,
    silent: bool = False,
    medical_summary: str = "",
) -> str:
    prefix = "SILENT SOS" if silent else "SOS ALERT"
    maps_url = f"https://maps.google.com/?q={lat:.5f},{lng:.5f}"
    parts = [f"{prefix} from {sender_name} via Alongside.", f"Last location: {maps_url}"]
    if medical_summary.strip():
        parts.append(medical_summary.strip())
    return " | ".join(parts)
