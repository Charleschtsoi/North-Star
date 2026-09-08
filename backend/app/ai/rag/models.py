"""Knowledge chunk models for the 命理 RAG corpus (NS-39)."""

from __future__ import annotations

from dataclasses import asdict, dataclass, field
from typing import Any, Literal

SystemKind = Literal["ziwei", "bazi"]
ReviewStatus = Literal["approved", "pending", "rejected"]


@dataclass(frozen=True, slots=True)
class KnowledgeChunk:
    """One curated interpretation fragment.

    Chunks are keyed by (star, palace, aspect) for 紫微 and by 十神 themes
    for 八字. Only ``approved`` chunks enter retrieval.
    """

    id: str
    system: SystemKind
    text_zh: str
    text_en: str
    star: str | None = None
    palace: str | None = None
    aspect: str | None = None
    shishen: str | None = None
    tags: tuple[str, ...] = ()
    review_status: ReviewStatus = "approved"
    reviewer_note: str = ""

    def to_dict(self) -> dict[str, Any]:
        payload = asdict(self)
        payload["tags"] = list(self.tags)
        return payload

    @classmethod
    def from_dict(cls, raw: dict[str, Any]) -> KnowledgeChunk:
        tags = raw.get("tags") or []
        return cls(
            id=str(raw["id"]),
            system=raw["system"],  # type: ignore[arg-type]
            text_zh=str(raw["text_zh"]),
            text_en=str(raw.get("text_en") or ""),
            star=raw.get("star") or None,
            palace=raw.get("palace") or None,
            aspect=raw.get("aspect") or None,
            shishen=raw.get("shishen") or None,
            tags=tuple(str(t) for t in tags),
            review_status=raw.get("review_status") or "approved",  # type: ignore[arg-type]
            reviewer_note=str(raw.get("reviewer_note") or ""),
        )

    def index_text(self) -> str:
        """Text used for embedding — bilingual + key metadata tokens."""
        parts = [
            self.system,
            self.star or "",
            self.palace or "",
            self.aspect or "",
            self.shishen or "",
            self.text_zh,
            self.text_en,
            " ".join(self.tags),
        ]
        return " ".join(p for p in parts if p)


@dataclass
class EmbeddedChunk:
    """Chunk plus its dense embedding vector (pgvector-compatible float list)."""

    chunk: KnowledgeChunk
    embedding: list[float] = field(default_factory=list)

    @property
    def id(self) -> str:
        return self.chunk.id
