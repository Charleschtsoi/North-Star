"""Share-card asset storage — S3 when configured, else local share-assets dir.

Aligns with infra ``s3_cdn`` module purpose ``share-cards`` / ``share-assets`` (NS-02).
"""

from __future__ import annotations

import os
import threading
from dataclasses import dataclass
from pathlib import Path
from typing import Protocol

from app.config import get_settings

# In-memory registry for tests (resettable).
_memory_objects: dict[str, bytes] = {}
_lock = threading.Lock()


@dataclass(frozen=True, slots=True)
class UploadedObject:
    """Result of putting a share-card PNG."""

    key: str
    url: str
    backend: str  # "s3" | "local" | "memory"


class ShareStorage(Protocol):
    def build_key(self, *, user_key: str, card_id: str, card_kind: str) -> str: ...

    def put_bytes(
        self, key: str, data: bytes, *, content_type: str = "image/png"
    ) -> UploadedObject: ...


class MemoryShareStorage:
    """Test double — no disk / AWS."""

    def build_key(self, *, user_key: str, card_id: str, card_kind: str) -> str:
        safe_user = "".join(c for c in user_key if c.isalnum() or c in "-_")[:64] or "anon"
        return f"share-cards/{safe_user}/{card_kind}/{card_id}.png"

    def put_bytes(
        self, key: str, data: bytes, *, content_type: str = "image/png"
    ) -> UploadedObject:
        with _lock:
            _memory_objects[key] = data
        return UploadedObject(
            key=key,
            url=f"memory://share-assets/{key}",
            backend="memory",
        )


class LocalShareStorage:
    """Write under a local directory that mirrors the S3 share-assets bucket."""

    def __init__(self, root: Path, public_base_url: str) -> None:
        self.root = root
        self.public_base_url = public_base_url.rstrip("/")
        self.root.mkdir(parents=True, exist_ok=True)

    def build_key(self, *, user_key: str, card_id: str, card_kind: str) -> str:
        safe_user = "".join(c for c in user_key if c.isalnum() or c in "-_")[:64] or "anon"
        return f"share-cards/{safe_user}/{card_kind}/{card_id}.png"

    def put_bytes(
        self, key: str, data: bytes, *, content_type: str = "image/png"
    ) -> UploadedObject:
        path = self.root / key
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        return UploadedObject(
            key=key,
            url=f"{self.public_base_url}/{key}",
            backend="local",
        )


class S3ShareStorage:
    """Upload to AWS S3 share-assets bucket (CloudFront URL when configured)."""

    def __init__(
        self,
        *,
        bucket: str,
        region: str,
        public_base_url: str,
    ) -> None:
        import boto3

        self.bucket = bucket
        self.region = region
        self.public_base_url = public_base_url.rstrip("/")
        self._client = boto3.client("s3", region_name=region)

    def build_key(self, *, user_key: str, card_id: str, card_kind: str) -> str:
        safe_user = "".join(c for c in user_key if c.isalnum() or c in "-_")[:64] or "anon"
        return f"share-cards/{safe_user}/{card_kind}/{card_id}.png"

    def put_bytes(
        self, key: str, data: bytes, *, content_type: str = "image/png"
    ) -> UploadedObject:
        self._client.put_object(
            Bucket=self.bucket,
            Key=key,
            Body=data,
            ContentType=content_type,
            CacheControl="public, max-age=86400",
        )
        if self.public_base_url:
            url = f"{self.public_base_url}/{key}"
        else:
            url = f"https://{self.bucket}.s3.{self.region}.amazonaws.com/{key}"
        return UploadedObject(key=key, url=url, backend="s3")


_override: ShareStorage | None = None


def reset_share_storage() -> None:
    """Clear test override + memory objects."""
    global _override
    _override = None
    with _lock:
        _memory_objects.clear()


def set_share_storage(storage: ShareStorage | None) -> None:
    global _override
    _override = storage


def get_memory_object(key: str) -> bytes | None:
    with _lock:
        return _memory_objects.get(key)


def get_share_storage() -> ShareStorage:
    """Resolve storage backend from settings (S3 → local → memory)."""
    if _override is not None:
        return _override

    settings = get_settings()
    bucket = (getattr(settings, "share_s3_bucket", "") or "").strip()
    if bucket:
        region = (getattr(settings, "share_s3_region", "") or "ap-southeast-1").strip()
        cdn = (getattr(settings, "share_cdn_base_url", "") or "").strip()
        return S3ShareStorage(bucket=bucket, region=region, public_base_url=cdn)

    local_dir = (getattr(settings, "share_local_dir", "") or "").strip()
    if local_dir:
        root = Path(local_dir)
    else:
        root = Path(os.getenv("TMPDIR", "/tmp")) / "northstar-share-assets"
    base = (getattr(settings, "share_cdn_base_url", "") or "").strip()
    if not base:
        base = f"{settings.api_base_url.rstrip('/')}/share/assets"
    return LocalShareStorage(root=root, public_base_url=base)
