import string

from app.main import _check_rate_limit, _parse_cors_config, _room_code


def test_room_code_length_charset_and_entropy():
    allowed = set(string.ascii_uppercase + string.digits)
    codes = {_room_code() for _ in range(100)}
    assert len(codes) >= 99
    for code in codes:
        assert len(code) == 6
        assert set(code).issubset(allowed)


def test_parse_cors_config_disables_credentials_for_wildcard():
    origins, allow_creds = _parse_cors_config("*")
    assert origins == ["*"]
    assert allow_creds is False

    origins2, allow_creds2 = _parse_cors_config("https://alongside.app, https://admin.alongside.app")
    assert origins2 == ["https://alongside.app", "https://admin.alongside.app"]
    assert allow_creds2 is True

    origins3, allow_creds3 = _parse_cors_config("")
    assert origins3 == ["https://alongside.app"]
    assert allow_creds3 is True


def test_check_rate_limit_enforces_cap():
    bucket: dict[str, list[float]] = {}
    assert _check_rate_limit(bucket, "u1", max_requests=3, window_seconds=60.0) is True
    assert _check_rate_limit(bucket, "u1", max_requests=3, window_seconds=60.0) is True
    assert _check_rate_limit(bucket, "u1", max_requests=3, window_seconds=60.0) is True
    assert _check_rate_limit(bucket, "u1", max_requests=3, window_seconds=60.0) is False
    # Separate key is unaffected
    assert _check_rate_limit(bucket, "u2", max_requests=3, window_seconds=60.0) is True
