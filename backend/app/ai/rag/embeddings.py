"""Deterministic local embeddings for RAG (NS-39).

Production can swap this for an OpenAI/Voyage embedder while keeping the same
``list[float]`` shape stored in pgvector. Local hashing keeps tests offline
and deterministic without API keys.
"""

from __future__ import annotations

import hashlib
import math
import re
from typing import Sequence

# pgvector column width used by the Alembic migration.
EMBEDDING_DIM = 64

_TOKEN_RE = re.compile(r"[\w\u4e00-\u9fff]+", re.UNICODE)


def tokenize(text: str) -> list[str]:
    """Tokenize Latin words and emit overlapping CJK character bigrams."""
    tokens: list[str] = []
    for match in _TOKEN_RE.findall(text):
        piece = match.lower().strip()
        if not piece:
            continue
        # CJK-heavy spans → unigrams + bigrams for denser overlap.
        if any("\u4e00" <= ch <= "\u9fff" for ch in piece):
            chars = list(piece)
            tokens.extend(chars)
            tokens.extend(chars[i] + chars[i + 1] for i in range(len(chars) - 1))
        else:
            tokens.append(piece)
    return tokens


def _bucket(token: str, dim: int) -> int:
    digest = hashlib.sha256(token.encode("utf-8")).digest()
    return int.from_bytes(digest[:4], "big") % dim


def embed_text(text: str, *, dim: int = EMBEDDING_DIM) -> list[float]:
    """Hashing-trick bag-of-tokens embedding, L2-normalized."""
    vec = [0.0] * dim
    tokens = tokenize(text)
    if not tokens:
        vec[0] = 1.0
        return vec
    for token in tokens:
        idx = _bucket(token, dim)
        sign = 1.0 if (hashlib.md5(token.encode("utf-8")).digest()[0] % 2 == 0) else -1.0
        vec[idx] += sign
    # Stable bias from full-string hash so near-duplicates stay correlated.
    bias_idx = int.from_bytes(hashlib.sha256(text.encode("utf-8")).digest()[:4], "big") % dim
    vec[bias_idx] += 0.25
    norm = math.sqrt(sum(v * v for v in vec)) or 1.0
    return [v / norm for v in vec]


def cosine_similarity(a: Sequence[float], b: Sequence[float]) -> float:
    if not a or not b or len(a) != len(b):
        return 0.0
    return float(sum(x * y for x, y in zip(a, b, strict=True)))
