from pydantic_settings import BaseSettings


class Settings(BaseSettings):
    database_url: str = "postgresql+asyncpg://alongside:change_me@db:5432/alongside"
    valkey_url: str = "redis://valkey:6379/0"
    jwt_secret: str
    jwt_algorithm: str = "HS256"
    jwt_expire_minutes: int = 60
    turn_shared_secret: str
    turn_host: str = "turn.alongside.app"
    turn_ttl_seconds: int = 3600
    overpass_endpoint: str = "https://overpass-api.de/api/interpreter"
    cors_origins: str = "https://alongside.app"

    class Config:
        env_file = ".env"
        extra = "ignore"


def get_settings() -> Settings:
    return Settings()
