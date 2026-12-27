import asyncio
import json
import random
import string
from contextlib import asynccontextmanager
from datetime import datetime, timezone
from typing import Any

import httpx
import redis.asyncio as redis
from fastapi import (
    Depends,
    FastAPI,
    HTTPException,
    Query,
    WebSocket,
    WebSocketDisconnect,
    status,
)
from fastapi.middleware.cors import CORSMiddleware
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from pydantic import BaseModel, EmailStr, Field
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from .config import Settings, get_settings
from .db import get_db, init_db
from .models import Expense, Trip, TripMember, User
from .security import (
    create_access_token,
    decode_access_token,
    generate_turn_credentials,
    hash_password,
    verify_password,
)

bearer = HTTPBearer(auto_error=False)
_in_memory_rooms: dict[str, set[WebSocket]] = {}


def _room_code() -> str:
    chars = string.ascii_uppercase + string.digits
    return "".join(random.choices(chars, k=6))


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

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # Tighten to CORS_ORIGINS env in production behind Caddy/CF.
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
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
    amount: float = Field(gt=0)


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
    return [_trip_out(t) for t in rows]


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


def _trip_out(t: Trip) -> dict[str, Any]:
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
    }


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
    exp = Expense(
        trip_id=trip_id,
        title=body.title.strip(),
        category=body.category,
        amount=body.amount,
        paid_by_user_id=user.id,
    )
    db.add(exp)
    await db.commit()
    await db.refresh(exp)
    return {
        "id": exp.id,
        "trip_id": exp.trip_id,
        "title": exp.title,
        "category": exp.category,
        "amount": float(exp.amount),
        "paid_by_user_id": exp.paid_by_user_id,
        "created_at": exp.created_at.isoformat(),
    }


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
    return [
        {
            "id": e.id,
            "trip_id": e.trip_id,
            "title": e.title,
            "category": e.category,
            "amount": float(e.amount),
            "paid_by_user_id": e.paid_by_user_id,
            "created_at": e.created_at.isoformat(),
        }
        for e in rows
    ]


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
    lat: float = Query(..., ge=-90, le=90),
    lng: float = Query(..., ge=-180, le=180),
    radius_km: float = Query(5.0, gt=0, le=25),
    settings: Settings = Depends(get_settings),
) -> list[dict[str, Any]]:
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
    async with httpx.AsyncClient(timeout=12.0) as client:
        resp = await client.post(
            settings.overpass_endpoint,
            data={"data": query},
            headers={"User-Agent": "Alongside/1.0 (https://alongside.app)"},
        )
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
async def room_ws(websocket: WebSocket, room_code: str) -> None:
    await websocket.accept()
    code = room_code.upper()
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

    pubsub = vk.pubsub()
    await pubsub.subscribe(channel)

    async def reader() -> None:
        async for message in pubsub.listen():
            if message["type"] == "message":
                await websocket.send_text(message["data"])

    task = asyncio.create_task(reader())
    try:
        while True:
            raw = await websocket.receive_text()
            await vk.publish(channel, raw)
    except WebSocketDisconnect:
        pass
    finally:
        task.cancel()
        await pubsub.unsubscribe(channel)
        await pubsub.aclose()
