import base64
import hashlib
import hmac
import time
from datetime import datetime, timedelta, timezone
from typing import Any

import jwt
from argon2 import PasswordHasher
from argon2.exceptions import VerifyMismatchError

ph = PasswordHasher()


def hash_password(password: str) -> str:
    return ph.hash(password)


def verify_password(password_hash: str, password: str) -> bool:
    try:
        return ph.verify(password_hash, password)
    except VerifyMismatchError:
        return False


def create_access_token(
    subject: str,
    secret: str,
    algorithm: str = "HS256",
    expire_minutes: int = 60,
) -> str:
    now = datetime.now(timezone.utc)
    payload: dict[str, Any] = {
        "sub": subject,
        "iat": int(now.timestamp()),
        "exp": int((now + timedelta(minutes=expire_minutes)).timestamp()),
    }
    return jwt.encode(payload, secret, algorithm=algorithm)


def decode_access_token(
    token: str,
    secret: str,
    algorithm: str = "HS256",
) -> dict[str, Any]:
    return jwt.decode(token, secret, algorithms=[algorithm])


def generate_turn_credentials(
    user_id: str,
    shared_secret: str,
    turn_host: str,
    ttl_seconds: int = 3600,
) -> dict[str, Any]:
    """Generates time-limited coturn REST API credentials (use-auth-secret)."""
    expires_at = int(time.time()) + ttl_seconds
    username = f"{expires_at}:{user_id}"
    digest = hmac.new(
        shared_secret.encode("utf-8"),
        username.encode("utf-8"),
        hashlib.sha1,
    ).digest()
    credential = base64.b64encode(digest).decode("utf-8")
    return {
        "username": username,
        "credential": credential,
        "ttl": ttl_seconds,
        "uris": [
            f"turn:{turn_host}:3478?transport=udp",
            f"turn:{turn_host}:3478?transport=tcp",
            f"turns:{turn_host}:5349?transport=tcp",
        ],
    }
