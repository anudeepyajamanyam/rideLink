from collections.abc import AsyncGenerator

from sqlalchemy import text
from sqlalchemy.ext.asyncio import (
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)

from .config import get_settings
from .models import Base

_engine = None
_session_factory = None


def _normalize_db_url(url: str) -> str:
    # Render provides postgres:// or postgresql://; SQLAlchemy async needs postgresql+asyncpg://.
    if url.startswith("postgres://"):
        return url.replace("postgres://", "postgresql+asyncpg://", 1)
    if url.startswith("postgresql://") and "+asyncpg" not in url:
        return url.replace("postgresql://", "postgresql+asyncpg://", 1)
    return url


def _get_factory() -> async_sessionmaker[AsyncSession]:
    global _engine, _session_factory
    if _session_factory is None:
        settings = get_settings()
        _engine = create_async_engine(
            _normalize_db_url(settings.database_url), pool_pre_ping=True
        )
        _session_factory = async_sessionmaker(_engine, expire_on_commit=False)
    return _session_factory


async def init_db() -> None:
    _get_factory()
    assert _engine is not None
    async with _engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
        await conn.execute(
            text(
                "ALTER TABLE expenses "
                "ADD COLUMN IF NOT EXISTS split_among TEXT DEFAULT '[]'"
            )
        )
        await conn.execute(
            text(
                "ALTER TABLE expenses "
                "ADD COLUMN IF NOT EXISTS is_settlement BOOLEAN DEFAULT FALSE"
            )
        )


async def get_db() -> AsyncGenerator[AsyncSession, None]:
    factory = _get_factory()
    async with factory() as session:
        yield session
