import asyncio
import hashlib
import json
import math
import secrets
import string
import time
from contextlib import asynccontextmanager
from datetime import datetime, timedelta, timezone
from typing import Any

import httpx
import redis.asyncio as redis
from fastapi import (
    Depends,
    FastAPI,
    HTTPException,
    Query,
    Request,
    WebSocket,
    WebSocketDisconnect,
    status,
)
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import HTMLResponse
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from pydantic import BaseModel, EmailStr, Field
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from .config import Settings, get_settings
from .db import get_db, init_db
from .models import Expense, PasswordResetToken, Trip, TripMember, TripPin, User
from .security import (
    create_access_token,
    decode_access_token,
    generate_turn_credentials,
    hash_password,
    verify_password,
)
from .sos_relay import (
    ChannelDelivery,
    SmtpEmailProvider,
    SosContactPayload,
    StubSmsProvider,
    build_sos_text,
)

bearer = HTTPBearer(auto_error=False)
_in_memory_rooms: dict[str, set[WebSocket]] = {}
_reset_rate_limit: dict[str, list[float]] = {}
_join_rate_limit: dict[str, list[float]] = {}
_pois_rate_limit: dict[str, list[float]] = {}


def _check_rate_limit(
    bucket: dict[str, list[float]],
    key: str,
    max_requests: int,
    window_seconds: float,
) -> bool:
    """Returns True if allowed, False if rate limit exceeded."""
    now = time.monotonic()
    hits = [t for t in bucket.get(key, []) if now - t < window_seconds]
    if len(hits) >= max_requests:
        bucket[key] = hits
        return False
    hits.append(now)
    bucket[key] = hits
    return True


def _room_code() -> str:
    chars = string.ascii_uppercase + string.digits
    return "".join(secrets.choice(chars) for _ in range(6))


def _parse_cors_config(raw: str) -> tuple[list[str], bool]:
    origins = [o.strip() for o in (raw or "").split(",") if o.strip()]
    if not origins:
        origins = ["https://alongside.app"]
    allow_credentials = "*" not in origins
    return origins, allow_credentials


@asynccontextmanager
async def lifespan(app: FastAPI):
    settings = get_settings()
    app.state.settings = settings
    app.state.valkey = (
        redis.from_url(settings.valkey_url, decode_responses=True)
        if settings.valkey_url.strip()
        else None
    )
    try:
        await init_db()
    except Exception:
        # Allow /health to respond even if DB is still starting up.
        pass
    yield
    if app.state.valkey is not None:
        await app.state.valkey.aclose()


app = FastAPI(title="Alongside API", version="1.0.0", lifespan=lifespan)

_cors_origins, _cors_allow_credentials = _parse_cors_config(get_settings().cors_origins)
app.add_middleware(
    CORSMiddleware,
    allow_origins=_cors_origins,
    allow_credentials=_cors_allow_credentials,
    allow_methods=["GET", "POST", "PUT", "DELETE", "OPTIONS"],
    allow_headers=["Authorization", "Content-Type"],
)


async def get_current_user(
    creds: HTTPAuthorizationCredentials | None = Depends(bearer),
    db: AsyncSession = Depends(get_db),
    settings: Settings = Depends(get_settings),
) -> User:
    if creds is None:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Missing token")
    try:
        payload = decode_access_token(
            creds.credentials, settings.jwt_secret, settings.jwt_algorithm
        )
        user_id = str(payload["sub"])
    except Exception as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid or expired token"
        ) from exc

    user = await db.get(User, user_id)
    if user is None:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="User not found")
    return user


# --- Schemas ---
class RegisterIn(BaseModel):
    email: EmailStr
    password: str = Field(min_length=6, max_length=128)
    display_name: str = Field(min_length=1, max_length=120)
    rider_type: str = "solo"


class LoginIn(BaseModel):
    email: EmailStr
    password: str


class TripIn(BaseModel):
    title: str = Field(min_length=1, max_length=160)
    vehicle_type: str = "bike"
    start_point: str = ""
    destination: str = ""
    dest_lat: float | None = None
    dest_lng: float | None = None
    start_time: datetime | None = None
    invite_only: bool = True


class JoinTripIn(BaseModel):
    room_code: str = Field(min_length=6, max_length=6)


class ExpenseIn(BaseModel):
    title: str = Field(min_length=1, max_length=160)
    category: str = "fuel"
    amount: float | None = Field(default=None, gt=0)
    amount_paise: int | None = Field(default=None, gt=0)
    paid_by_user_id: str | None = Field(default=None, max_length=64)
    split_among: list[str] = Field(default_factory=list)
    custom_shares_paise: dict[str, int] = Field(default_factory=dict)
    is_settlement: bool = False


class ForgotPasswordIn(BaseModel):
    email: EmailStr


class ResetPasswordIn(BaseModel):
    token: str = Field(min_length=16, max_length=256)
    new_password: str = Field(min_length=6, max_length=128)


class TripPinIn(BaseModel):
    pin_type: str = Field(default="stop", max_length=32)
    label: str = Field(default="", max_length=160)
    lat: float = Field(..., ge=-90, le=90)
    lng: float = Field(..., ge=-180, le=180)


class SosContactIn(BaseModel):
    name: str = Field(default="Emergency Contact", max_length=120)
    phone: str = Field(default="", max_length=40)
    email: str = Field(default="", max_length=255)


class SosAlertIn(BaseModel):
    room_code: str = Field(default="", max_length=16)
    trip_id: str = Field(default="", max_length=64)
    lat: float = Field(..., ge=-90, le=90)
    lng: float = Field(..., ge=-180, le=180)
    silent: bool = False
    medical_summary: str = Field(default="", max_length=500)
    contacts: list[SosContactIn] = Field(default_factory=list)


# --- Health ---
@app.get("/health")
async def health() -> dict[str, str]:
    return {"status": "ok", "service": "alongside-api"}


# --- Auth ---
@app.post("/v1/auth/register", status_code=201)
async def register(
    body: RegisterIn,
    db: AsyncSession = Depends(get_db),
    settings: Settings = Depends(get_settings),
) -> dict[str, Any]:
    existing = await db.scalar(select(User).where(User.email == body.email.lower()))
    if existing is not None:
        raise HTTPException(status_code=409, detail="Email already registered")

    user = User(
        email=body.email.lower(),
        password_hash=hash_password(body.password),
        display_name=body.display_name.strip(),
        rider_type=body.rider_type,
    )
    db.add(user)
    await db.commit()
    await db.refresh(user)

    token = create_access_token(
        user.id, settings.jwt_secret, settings.jwt_algorithm, settings.jwt_expire_minutes
    )
    return {
        "access_token": token,
        "token_type": "bearer",
        "user": {
            "id": user.id,
            "email": user.email,
            "display_name": user.display_name,
            "rider_type": user.rider_type,
        },
    }


@app.post("/v1/auth/login")
async def login(
    body: LoginIn,
    db: AsyncSession = Depends(get_db),
    settings: Settings = Depends(get_settings),
) -> dict[str, Any]:
    user = await db.scalar(select(User).where(User.email == body.email.lower()))
    if user is None or not verify_password(user.password_hash, body.password):
        raise HTTPException(status_code=401, detail="Invalid email or password")

    token = create_access_token(
        user.id, settings.jwt_secret, settings.jwt_algorithm, settings.jwt_expire_minutes
    )
    return {
        "access_token": token,
        "token_type": "bearer",
        "user": {
            "id": user.id,
            "email": user.email,
            "display_name": user.display_name,
            "rider_type": user.rider_type,
        },
    }


@app.get("/v1/auth/me")
async def me(user: User = Depends(get_current_user)) -> dict[str, Any]:
    return {
        "id": user.id,
        "email": user.email,
        "display_name": user.display_name,
        "rider_type": user.rider_type,
        "vehicle_name": user.vehicle_name,
    }


@app.delete("/v1/auth/me", status_code=204)
async def delete_me(
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> None:
    await db.delete(user)
    await db.commit()


def _check_reset_rate_limit(key: str, max_hits: int = 5, window_sec: int = 900) -> bool:
    now = time.time()
    hits = [t for t in _reset_rate_limit.get(key, []) if now - t < window_sec]
    if len(hits) >= max_hits:
        _reset_rate_limit[key] = hits
        return False
    hits.append(now)
    _reset_rate_limit[key] = hits
    return True


@app.post("/v1/auth/forgot-password")
async def forgot_password(
    body: ForgotPasswordIn,
    request: Request,
    db: AsyncSession = Depends(get_db),
    settings: Settings = Depends(get_settings),
) -> dict[str, Any]:
    client_ip = request.client.host if request.client else "unknown"
    email_norm = body.email.lower().strip()
    if not _check_reset_rate_limit(f"ip:{client_ip}", max_hits=10) or not _check_reset_rate_limit(f"em:{email_norm}", max_hits=5):
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail="Too many password reset requests. Please try again later.",
        )

    if not settings.smtp_host.strip() or not (settings.smtp_from.strip() or settings.smtp_user.strip()):
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Password reset email is not configured on this server.",
        )

    user = await db.scalar(select(User).where(User.email == email_norm))
    if user is not None:
        raw_token = secrets.token_urlsafe(32)
        token_hash = hashlib.sha256(raw_token.encode("utf-8")).hexdigest()
        expires = datetime.now(timezone.utc) + timedelta(minutes=30)
        db.add(
            PasswordResetToken(
                user_id=user.id,
                token_hash=token_hash,
                expires_at=expires,
            )
        )
        await db.commit()

        base = str(request.base_url).rstrip("/")
        reset_link = f"{base}/reset-password?token={raw_token}"
        email_provider = SmtpEmailProvider(
            host=settings.smtp_host,
            port=settings.smtp_port,
            username=settings.smtp_user,
            password=settings.smtp_pass,
            from_addr=settings.smtp_from,
            use_tls=settings.smtp_use_tls,
        )
        await email_provider.send_sos_email(
            [SosContactPayload(name=user.display_name, email=user.email)],
            "Reset your Alongside password",
            f"Hi {user.display_name},\n\n"
            f"Use this link within 30 minutes to reset your Alongside password (single use):\n"
            f"{reset_link}\n\n"
            f"Or enter this reset token in the app:\n{raw_token}\n\n"
            f"If you did not request this, you can safely ignore this email.",
        )

    # Always return identical response to avoid revealing whether the email exists.
    return {
        "ok": True,
        "message": "If an account exists for that email, a password reset link has been sent.",
    }


@app.post("/v1/auth/reset-password")
async def reset_password(
    body: ResetPasswordIn,
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    token_hash = hashlib.sha256(body.token.strip().encode("utf-8")).hexdigest()
    record = await db.scalar(
        select(PasswordResetToken).where(PasswordResetToken.token_hash == token_hash)
    )
    now = datetime.now(timezone.utc)
    if (
        record is None
        or record.used_at is not None
        or record.expires_at < now
    ):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid or expired password reset token.",
        )
    user = await db.get(User, record.user_id)
    if user is None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid or expired password reset token.",
        )
    user.password_hash = hash_password(body.new_password)
    record.used_at = now
    await db.commit()
    return {"ok": True, "message": "Password updated. You can now sign in."}


@app.get("/reset-password", response_class=HTMLResponse)
async def reset_password_page(token: str = Query(default="")) -> HTMLResponse:
    import html as _html

    safe_token = _html.escape(token.strip()[:256], quote=True)
    page = f"""<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>Reset Password · Alongside</title>
  <style>
    body {{ font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',sans-serif;background:#0F0E0C;color:#F3F1EA;display:flex;align-items:center;justify-content:center;min-height:100vh;margin:0;padding:24px; }}
    .card {{ background:#1B1A17;border:1px solid #33312C;border-radius:20px;max-width:380px;width:100%;padding:28px; }}
    h1 {{ margin:0 0 8px;font-size:22px; }} p {{ color:#A9A69D;font-size:14px; }}
    input {{ width:100%;box-sizing:border-box;padding:12px;border-radius:10px;border:1px solid #3A3832;background:#0F0E0C;color:#F3F1EA;margin:8px 0 14px; }}
    button {{ width:100%;padding:14px;border-radius:12px;border:none;background:#C2410C;color:#fff;font-weight:700;font-size:15px;cursor:pointer; }}
    #msg {{ margin-top:12px;font-size:13px; }}
  </style>
</head>
<body>
  <div class="card">
    <h1>Reset Password</h1>
    <p>Choose a new password (at least 6 characters).</p>
    <form id="f">
      <input id="tok" type="hidden" value="{safe_token}" />
      <input id="pw" type="password" minlength="6" required placeholder="New password" />
      <button type="submit">Update Password</button>
    </form>
    <div id="msg"></div>
  </div>
  <script>
    document.getElementById('f').addEventListener('submit', async (e) => {{
      e.preventDefault();
      const msg = document.getElementById('msg');
      const r = await fetch('/v1/auth/reset-password', {{
        method: 'POST',
        headers: {{'Content-Type': 'application/json'}},
        body: JSON.stringify({{ token: document.getElementById('tok').value, new_password: document.getElementById('pw').value }})
      }});
      const d = await r.json().catch(() => ({{}}));
      msg.textContent = r.ok ? 'Password updated! You can return to the Alongside app and sign in.' : (d.detail || 'Could not reset password.');
    }});
  </script>
</body>
</html>"""
    return HTMLResponse(content=page)


# --- Trips & Rooms ---
@app.post("/v1/trips", status_code=201)
async def create_trip(
    body: TripIn,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    trip = Trip(
        room_code=_room_code(),
        title=body.title.strip(),
        vehicle_type=body.vehicle_type,
        start_point=body.start_point.strip(),
        destination=body.destination.strip(),
        dest_lat=body.dest_lat,
        dest_lng=body.dest_lng,
        start_time=body.start_time or datetime.now(timezone.utc),
        invite_only=body.invite_only,
        owner_id=user.id,
    )
    db.add(trip)
    await db.flush()
    db.add(TripMember(trip_id=trip.id, user_id=user.id, role="leader"))
    await db.commit()
    await db.refresh(trip)
    return _trip_out(trip)


@app.get("/v1/trips")
async def list_trips(
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[dict[str, Any]]:
    stmt = (
        select(Trip)
        .join(TripMember, TripMember.trip_id == Trip.id)
        .where(TripMember.user_id == user.id)
        .order_by(Trip.start_time.asc())
    )
    rows = (await db.scalars(stmt)).all()
    if not rows:
        return []
    trip_ids = [t.id for t in rows]
    count_rows = (
        await db.execute(
            select(TripMember.trip_id, func.count(TripMember.id))
            .where(TripMember.trip_id.in_(trip_ids))
            .group_by(TripMember.trip_id)
        )
    ).all()
    counts = {tid: int(c) for tid, c in count_rows}
    return [_trip_out(t, member_count=counts.get(t.id, 1)) for t in rows]


@app.get("/v1/trips/{trip_id}/members")
async def list_trip_members(
    trip_id: str,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[dict[str, Any]]:
    membership = await db.scalar(
        select(TripMember).where(
            TripMember.trip_id == trip_id, TripMember.user_id == user.id
        )
    )
    if membership is None:
        raise HTTPException(status_code=403, detail="Not a member of this trip")
    rows = (
        await db.execute(
            select(TripMember, User)
            .join(User, User.id == TripMember.user_id)
            .where(TripMember.trip_id == trip_id)
            .order_by(TripMember.joined_at.asc())
        )
    ).all()
    return [
        {
            "user_id": u.id,
            "display_name": u.display_name,
            "vehicle_name": u.vehicle_name or "",
            "rider_type": u.rider_type,
            "role": tm.role,
            "joined_at": tm.joined_at.isoformat(),
        }
        for tm, u in rows
    ]


@app.post("/v1/trips/{trip_id}/leave", status_code=204)
async def leave_trip(
    trip_id: str,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> None:
    membership = await db.scalar(
        select(TripMember).where(
            TripMember.trip_id == trip_id, TripMember.user_id == user.id
        )
    )
    if membership is None:
        raise HTTPException(status_code=404, detail="Not a member of this trip")
    await db.delete(membership)
    await db.commit()


@app.put("/v1/trips/{trip_id}")
async def update_trip(
    trip_id: str,
    body: TripIn,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    trip = await db.get(Trip, trip_id)
    if trip is None or trip.owner_id != user.id:
        raise HTTPException(status_code=404, detail="Trip not found or forbidden")
    trip.title = body.title.strip()
    trip.vehicle_type = body.vehicle_type
    trip.start_point = body.start_point.strip()
    trip.destination = body.destination.strip()
    trip.dest_lat = body.dest_lat
    trip.dest_lng = body.dest_lng
    if body.start_time is not None:
        trip.start_time = body.start_time
    trip.invite_only = body.invite_only
    await db.commit()
    await db.refresh(trip)
    return _trip_out(trip)


@app.delete("/v1/trips/{trip_id}", status_code=204)
async def delete_trip(
    trip_id: str,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> None:
    trip = await db.get(Trip, trip_id)
    if trip is None or trip.owner_id != user.id:
        raise HTTPException(status_code=404, detail="Trip not found or forbidden")
    await db.delete(trip)
    await db.commit()


@app.post("/v1/trips/join")
async def join_trip(
    body: JoinTripIn,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    if not _check_rate_limit(_join_rate_limit, user.id, max_requests=15, window_seconds=60.0):
        raise HTTPException(status_code=429, detail="Too many join attempts. Please wait a minute.")
    trip = await db.scalar(
        select(Trip).where(Trip.room_code == body.room_code.upper())
    )
    if trip is None:
        raise HTTPException(status_code=404, detail="Room code not found")
    existing = await db.scalar(
        select(TripMember).where(
            TripMember.trip_id == trip.id, TripMember.user_id == user.id
        )
    )
    if existing is None:
        db.add(TripMember(trip_id=trip.id, user_id=user.id, role="member"))
        await db.commit()
    return _trip_out(trip)


def _trip_out(t: Trip, member_count: int = 1) -> dict[str, Any]:
    return {
        "id": t.id,
        "room_code": t.room_code,
        "title": t.title,
        "vehicle_type": t.vehicle_type,
        "start_point": t.start_point,
        "destination": t.destination,
        "dest_lat": t.dest_lat,
        "dest_lng": t.dest_lng,
        "start_time": t.start_time.isoformat(),
        "invite_only": t.invite_only,
        "owner_id": t.owner_id,
        "member_count": member_count,
    }


def _expense_out(e: Expense) -> dict[str, Any]:
    try:
        split = json.loads(e.split_among) if e.split_among else []
        if not isinstance(split, list):
            split = []
    except Exception:
        split = []
    try:
        custom = json.loads(e.custom_shares) if e.custom_shares else {}
        if not isinstance(custom, dict):
            custom = {}
    except Exception:
        custom = {}
    paise = int(e.amount_paise) if getattr(e, "amount_paise", None) else round(float(e.amount) * 100)
    return {
        "id": e.id,
        "trip_id": e.trip_id,
        "title": e.title,
        "category": e.category,
        "amount_paise": paise,
        "amount": paise / 100.0,
        "paid_by_user_id": e.paid_by_user_id,
        "split_among": [str(u) for u in split],
        "custom_shares_paise": {str(k): int(v) for k, v in custom.items()},
        "is_settlement": bool(e.is_settlement),
        "created_at": e.created_at.isoformat(),
    }


# --- Shareable Room Invite Landing Page ---
@app.get("/join/{room_code}", response_class=HTMLResponse)
async def join_landing(
    room_code: str,
    db: AsyncSession = Depends(get_db),
) -> HTMLResponse:
    import html as _html

    clean_code = "".join(c for c in room_code.upper() if c.isalnum())[:6]
    trip = await db.scalar(select(Trip).where(Trip.room_code == clean_code))
    title = _html.escape(trip.title) if trip else f"Room {clean_code}"
    subtitle = (
        "Tap below to open this ride room in Alongside."
        if trip
        else "Enter this room code inside the Alongside app to join."
    )
    deep_link = f"alongside://join/{clean_code}"
    play_url = "https://play.google.com/apps/internaltest/4701683512662989105"
    page = f"""<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>Join {title} · Alongside</title>
  <style>
    body {{ font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif;
           background:#0F0E0C; color:#F3F1EA; display:flex; align-items:center;
           justify-content:center; min-height:100vh; margin:0; padding:24px; }}
    .card {{ background:#1B1A17; border:1px solid #33312C; border-radius:20px;
            max-width:380px; width:100%; padding:28px; text-align:center; }}
    .brand {{ color:#F95E13; font-weight:800; letter-spacing:1.2px; font-size:12px;
              text-transform:uppercase; margin-bottom:10px; }}
    h1 {{ margin:0 0 8px; font-size:22px; }}
    p {{ color:#A9A69D; font-size:14px; line-height:1.45; margin:0 0 20px; }}
    .code {{ font-family:ui-monospace,monospace; font-size:28px; font-weight:800;
             letter-spacing:4px; background:#0F0E0C; border:1px dashed #F95E13;
             border-radius:12px; padding:12px; margin-bottom:20px; }}
    .btn {{ display:block; width:100%; box-sizing:border-box; padding:14px 16px;
            border-radius:12px; font-weight:700; font-size:15px; text-decoration:none;
            border:none; cursor:pointer; margin-bottom:10px; }}
    .primary {{ background:#F95E13; color:#FFFFFF; }}
    .secondary {{ background:#2A2823; color:#F3F1EA; border:1px solid #3A3832; }}
  </style>
</head>
<body>
  <div class="card">
    <div class="brand">Alongside · Group Ride</div>
    <h1>{title}</h1>
    <p>{subtitle}</p>
    <div class="code" id="code">{clean_code}</div>
    <a class="btn primary" href="{deep_link}">Open in Alongside App</a>
    <button class="btn secondary" onclick="navigator.clipboard?.writeText('{clean_code}').then(()=>this.textContent='Copied {clean_code}!')">Copy Room Code</button>
    <a class="btn secondary" href="{play_url}">Install Alongside (Play Store)</a>
  </div>
  <script>setTimeout(()=>{{ window.location.href = "{deep_link}"; }}, 300);</script>
</body>
</html>"""
    return HTMLResponse(content=page)


# --- Expenses ---
@app.post("/v1/trips/{trip_id}/expenses", status_code=201)
async def add_expense(
    trip_id: str,
    body: ExpenseIn,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    member = await db.scalar(
        select(TripMember).where(
            TripMember.trip_id == trip_id, TripMember.user_id == user.id
        )
    )
    if member is None:
        raise HTTPException(status_code=403, detail="Not a member of this trip")

    if body.amount_paise is not None:
        paise = int(body.amount_paise)
    elif body.amount is not None and math.isfinite(body.amount):
        paise = round(body.amount * 100)
    else:
        raise HTTPException(status_code=422, detail="Provide a finite positive amount or amount_paise.")
    if paise <= 0:
        raise HTTPException(status_code=422, detail="Amount must be greater than zero.")

    paid_by = body.paid_by_user_id.strip() if body.paid_by_user_id else user.id
    if paid_by != user.id:
        payer_member = await db.scalar(
            select(TripMember).where(
                TripMember.trip_id == trip_id, TripMember.user_id == paid_by
            )
        )
        if payer_member is None:
            raise HTTPException(status_code=422, detail="paid_by_user_id must be a member of this trip.")

    custom_shares = {str(k): int(v) for k, v in body.custom_shares_paise.items()}
    if custom_shares:
        if any(v < 0 for v in custom_shares.values()):
            raise HTTPException(status_code=422, detail="Custom shares cannot be negative.")
        if sum(custom_shares.values()) != paise:
            raise HTTPException(
                status_code=422,
                detail="Custom shares must sum exactly to amount_paise.",
            )

    dedup_split = list(dict.fromkeys(str(u) for u in body.split_among))

    exp = Expense(
        trip_id=trip_id,
        title=body.title.strip(),
        category=body.category,
        amount=paise / 100.0,
        amount_paise=paise,
        paid_by_user_id=paid_by,
        split_among=json.dumps(dedup_split),
        custom_shares=json.dumps(custom_shares),
        is_settlement=body.is_settlement,
    )
    db.add(exp)
    await db.commit()
    await db.refresh(exp)
    return _expense_out(exp)


@app.get("/v1/trips/{trip_id}/expenses")
async def list_expenses(
    trip_id: str,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[dict[str, Any]]:
    member = await db.scalar(
        select(TripMember).where(
            TripMember.trip_id == trip_id, TripMember.user_id == user.id
        )
    )
    if member is None:
        raise HTTPException(status_code=403, detail="Not a member of this trip")
    rows = (
        await db.scalars(
            select(Expense)
            .where(Expense.trip_id == trip_id)
            .order_by(Expense.created_at.desc())
        )
    ).all()
    return [_expense_out(e) for e in rows]


# --- Trip Pins (fuel, chai, hazard, regroup, SOS) ---
@app.post("/v1/trips/{trip_id}/pins", status_code=201)
async def add_trip_pin(
    trip_id: str,
    body: TripPinIn,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    member = await db.scalar(
        select(TripMember).where(
            TripMember.trip_id == trip_id, TripMember.user_id == user.id
        )
    )
    if member is None:
        raise HTTPException(status_code=403, detail="Not a member of this trip")
    pin = TripPin(
        trip_id=trip_id,
        user_id=user.id,
        pin_type=body.pin_type.strip(),
        label=body.label.strip(),
        lat=body.lat,
        lng=body.lng,
    )
    db.add(pin)
    await db.commit()
    await db.refresh(pin)
    out = {
        "id": pin.id,
        "trip_id": pin.trip_id,
        "user_id": pin.user_id,
        "pin_type": pin.pin_type,
        "label": pin.label,
        "lat": pin.lat,
        "lng": pin.lng,
        "created_at": pin.created_at.isoformat(),
    }
    trip = await db.get(Trip, trip_id)
    if trip is not None:
        ws_msg = json.dumps({"kind": "trip_pin", **out})
        vk: redis.Redis | None = app.state.valkey
        if vk is not None:
            try:
                await vk.publish(f"room:{trip.room_code.upper()}", ws_msg)
            except Exception:
                pass
        else:
            for peer in list(_in_memory_rooms.get(trip.room_code.upper(), ())):
                try:
                    await peer.send_text(ws_msg)
                except Exception:
                    pass
    return out


@app.get("/v1/trips/{trip_id}/pins")
async def list_trip_pins(
    trip_id: str,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[dict[str, Any]]:
    member = await db.scalar(
        select(TripMember).where(
            TripMember.trip_id == trip_id, TripMember.user_id == user.id
        )
    )
    if member is None:
        raise HTTPException(status_code=403, detail="Not a member of this trip")
    rows = (
        await db.scalars(
            select(TripPin)
            .where(TripPin.trip_id == trip_id)
            .order_by(TripPin.created_at.desc())
        )
    ).all()
    return [
        {
            "id": p.id,
            "trip_id": p.trip_id,
            "user_id": p.user_id,
            "pin_type": p.pin_type,
            "label": p.label,
            "lat": p.lat,
            "lng": p.lng,
            "created_at": p.created_at.isoformat(),
        }
        for p in rows
    ]


# --- Provider-Agnostic SOS Relay ---
@app.post("/v1/sos")
async def trigger_sos(
    body: SosAlertIn,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
    settings: Settings = Depends(get_settings),
) -> dict[str, Any]:
    message = build_sos_text(
        sender_name=user.display_name,
        lat=body.lat,
        lng=body.lng,
        silent=body.silent,
        medical_summary=body.medical_summary,
    )
    contacts = [
        SosContactPayload(name=c.name, phone=c.phone, email=c.email)
        for c in body.contacts
    ]

    # 1. Broadcast to active room members via WebSocket / Valkey pub/sub.
    room_delivery: ChannelDelivery
    code = body.room_code.strip().upper()
    trip: Trip | None = None
    if code:
        trip = await db.scalar(select(Trip).where(Trip.room_code == code))
    elif body.trip_id.strip():
        trip = await db.get(Trip, body.trip_id.strip())
        if trip is not None:
            code = trip.room_code.upper()

    if trip is not None:
        membership = await db.scalar(
            select(TripMember).where(
                TripMember.trip_id == trip.id, TripMember.user_id == user.id
            )
        )
        if membership is None:
            raise HTTPException(status_code=403, detail="Not a member of this trip room")
            
    if not code or trip is None:
        room_delivery = ChannelDelivery(
            status="skipped",
            detail="No active trip room specified.",
        )
    else:
        payload = json.dumps(
            {
                "kind": "sos_alert",
                "from_uid": user.id,
                "from_name": user.display_name,
                "room_code": code,
                "lat": body.lat,
                "lng": body.lng,
                "silent": body.silent,
                "message": message,
                "timestamp": datetime.now(timezone.utc).isoformat(),
            }
        )
        vk: redis.Redis | None = app.state.valkey
        if vk is not None:
            try:
                await vk.publish(f"room:{code}", payload)
                room_delivery = ChannelDelivery(
                    status="sent",
                    sent_to=[f"room:{code}"],
                    detail=f"SOS broadcast to room {code}.",
                )
            except Exception as exc:
                room_delivery = ChannelDelivery(
                    status="failed",
                    failed_to=[f"room:{code}"],
                    detail=f"Room broadcast failed: {type(exc).__name__}.",
                )
        else:
            peers = list(_in_memory_rooms.get(code, ()))
            delivered = 0
            failed_peers = 0
            for ws in peers:
                try:
                    await ws.send_text(payload)
                    delivered += 1
                except Exception:
                    failed_peers += 1
            if delivered > 0 and failed_peers == 0:
                room_delivery = ChannelDelivery(
                    status="sent",
                    sent_to=[f"{delivered} connected room peer(s)"],
                    detail=f"SOS sent live to {delivered} room member(s) in {code}.",
                )
            elif delivered > 0:
                room_delivery = ChannelDelivery(
                    status="partial",
                    sent_to=[f"{delivered} connected room peer(s)"],
                    failed_to=[f"{failed_peers} peer(s)"],
                    detail=f"SOS sent to {delivered} room member(s); {failed_peers} failed.",
                )
            else:
                room_delivery = ChannelDelivery(
                    status="skipped",
                    detail=f"No members currently connected to room {code}.",
                )

    # 2. Email delivery via configurable SMTP.
    email_provider = SmtpEmailProvider(
        host=settings.smtp_host,
        port=settings.smtp_port,
        username=settings.smtp_user,
        password=settings.smtp_pass,
        from_addr=settings.smtp_from,
        use_tls=settings.smtp_use_tls,
    )
    subject = f"{'Silent SOS' if body.silent else 'SOS Alert'} from {user.display_name} (Alongside)"
    email_delivery = await email_provider.send_sos_email(contacts, subject, message)

    # 3. SMS gateway stub (no keys required; honest not_configured status).
    sms_provider = StubSmsProvider()
    sms_delivery = await sms_provider.send_sos_sms(contacts, message)

    return {
        "ok": True,
        "message": message,
        "channels": {
            "room_live": room_delivery.to_dict(),
            "email": email_delivery.to_dict(),
            "sms": sms_delivery.to_dict(),
        },
    }


# --- Ephemeral TURN credentials (rate-limited via Valkey) ---
@app.post("/v1/rtc/turn-credentials")
async def turn_credentials(
    user: User = Depends(get_current_user),
    settings: Settings = Depends(get_settings),
) -> dict[str, Any]:
    vk: redis.Redis | None = app.state.valkey
    rl_key = f"rl:turn:{user.id}"
    if vk is not None:
        try:
            count = await vk.incr(rl_key)
            if count == 1:
                await vk.expire(rl_key, 60)
            if count > 10:
                raise HTTPException(status_code=429, detail="Rate limit exceeded")
        except HTTPException:
            raise
        except Exception:
            pass
    return generate_turn_credentials(
        user_id=user.id,
        shared_secret=settings.turn_shared_secret,
        turn_host=settings.turn_host,
        ttl_seconds=settings.turn_ttl_seconds,
    )


# --- Cached Overpass POIs (30-min rounded-grid cache in Valkey) ---
@app.get("/v1/pois")
async def get_pois(
    request: Request,
    lat: float = Query(..., ge=-90, le=90),
    lng: float = Query(..., ge=-180, le=180),
    radius_km: float = Query(5.0, gt=0, le=25),
    settings: Settings = Depends(get_settings),
) -> list[dict[str, Any]]:
    client_ip = request.client.host if request.client else "unknown"
    if not _check_rate_limit(_pois_rate_limit, client_ip, max_requests=30, window_seconds=60.0):
        raise HTTPException(status_code=429, detail="Rate limit exceeded for POI lookups.")
    vk: redis.Redis | None = app.state.valkey
    cache_key = f"pois:{lat:.2f}:{lng:.2f}:{int(radius_km)}"
    if vk is not None:
        try:
            cached = await vk.get(cache_key)
            if cached:
                return json.loads(cached)
        except Exception:
            pass

    radius_m = int(radius_km * 1000)
    query = (
        f"[out:json][timeout:10];("
        f'node["amenity"="fuel"](around:{radius_m},{lat},{lng});'
        f'node["amenity"~"cafe|restaurant|fast_food|hospital"](around:{radius_m},{lat},{lng});'
        f'node["shop"="tea"](around:{radius_m},{lat},{lng});'
        f");out body;"
    )
    try:
        async with httpx.AsyncClient(timeout=12.0) as client:
            resp = await client.post(
                settings.overpass_endpoint,
                data={"data": query},
                headers={"User-Agent": "Alongside/1.0 (https://alongside.app)"},
            )
    except httpx.HTTPError as exc:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=f"Upstream POI provider unreachable: {type(exc).__name__}",
        ) from exc
    if resp.status_code != 200:
        return []
    elements = resp.json().get("elements", [])
    pois: list[dict[str, Any]] = []
    for el in elements[:60]:
        tags = el.get("tags", {})
        amenity = tags.get("amenity", "")
        if amenity == "fuel":
            category = "fuel"
        elif amenity == "hospital":
            category = "hospital"
        else:
            category = "food"
        pois.append(
            {
                "id": str(el.get("id", "")),
                "name": tags.get("name") or category.title(),
                "category": category,
                "lat": el.get("lat"),
                "lng": el.get("lon"),
            }
        )
    if vk is not None:
        try:
            await vk.set(cache_key, json.dumps(pois), ex=1800)
        except Exception:
            pass
    return pois


# --- Live GPS & Signaling WebSocket (Valkey Pub/Sub with in-memory fallback) ---
@app.websocket("/v1/ws/rooms/{room_code}")
async def room_ws(
    websocket: WebSocket,
    room_code: str,
    token: str = Query(default=""),
    db: AsyncSession = Depends(get_db),
    settings: Settings = Depends(get_settings),
) -> None:
    if not token:
        await websocket.close(code=1008, reason="Missing auth token")
        return
    try:
        payload = decode_access_token(
            token, settings.jwt_secret, settings.jwt_algorithm
        )
        user_id = str(payload["sub"])
    except Exception:
        await websocket.close(code=1008, reason="Invalid token")
        return

    code = room_code.upper()
    trip = await db.scalar(select(Trip).where(Trip.room_code == code))
    if trip is None:
        await websocket.close(code=1008, reason="Room not found")
        return
    member = await db.scalar(
        select(TripMember).where(
            TripMember.trip_id == trip.id, TripMember.user_id == user_id
        )
    )
    if member is None:
        await websocket.close(code=1008, reason="Not a member of this room")
        return

    await websocket.accept()
    channel = f"room:{code}"
    vk: redis.Redis | None = app.state.valkey
    if vk is None:
        peers = _in_memory_rooms.setdefault(code, set())
        peers.add(websocket)
        try:
            while True:
                raw = await websocket.receive_text()
                for peer in list(peers):
                    if peer is not websocket:
                        await peer.send_text(raw)
        except WebSocketDisconnect:
            pass
        finally:
            peers.discard(websocket)
            if not peers:
                _in_memory_rooms.pop(code, None)
        return

    import uuid as _uuid

    conn_id = _uuid.uuid4().hex
    pubsub = vk.pubsub()
    await pubsub.subscribe(channel)

    async def reader() -> None:
        async for message in pubsub.listen():
            if message["type"] == "message":
                data = message["data"]
                try:
                    env = json.loads(data)
                    if isinstance(env, dict) and "_sender" in env and "raw" in env:
                        if env["_sender"] == conn_id:
                            continue
                        await websocket.send_text(str(env["raw"]))
                        continue
                except Exception:
                    pass
                await websocket.send_text(data)

    task = asyncio.create_task(reader())
    try:
        while True:
            raw = await websocket.receive_text()
            envelope = json.dumps({"_sender": conn_id, "raw": raw})
            await vk.publish(channel, envelope)
    except WebSocketDisconnect:
        pass
    finally:
        task.cancel()
        await pubsub.unsubscribe(channel)
        await pubsub.aclose()
