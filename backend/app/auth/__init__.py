"""Authentication package — Sign in with Apple + JWT sessions (NS-04)."""

from app.auth.deps import get_current_user, require_user
from app.auth.service import AuthService, get_auth_service

__all__ = [
    "AuthService",
    "get_auth_service",
    "get_current_user",
    "require_user",
]
