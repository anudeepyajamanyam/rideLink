from app.security import (
    create_access_token,
    decode_access_token,
    generate_turn_credentials,
    hash_password,
    verify_password,
)


def test_argon2_password_roundtrip() -> None:
    hashed = hash_password("strong-pass-123")
    assert hashed != "strong-pass-123"
    assert verify_password(hashed, "strong-pass-123") is True
    assert verify_password(hashed, "wrong-pass") is False


def test_jwt_roundtrip() -> None:
    token = create_access_token("user-42", "test-secret-key-at-least-32-bytes")
    payload = decode_access_token(token, "test-secret-key-at-least-32-bytes")
    assert payload["sub"] == "user-42"


def test_turn_credentials_ephemeral() -> None:
    creds = generate_turn_credentials(
        user_id="user-42",
        shared_secret="super-secret",
        turn_host="turn.alongside.app",
        ttl_seconds=3600,
    )
    assert creds["username"].endswith(":user-42")
    assert creds["ttl"] == 3600
    assert len(creds["credential"]) > 10
    assert any("turn:turn.alongside.app:3478" in u for u in creds["uris"])
