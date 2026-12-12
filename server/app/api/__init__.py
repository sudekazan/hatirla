"""Mobil API: /api/v1."""

from fastapi import APIRouter, Depends

from app.api import enroll, sessions
from app.api.deps import require_app_version

router = APIRouter(prefix="/api/v1", dependencies=[Depends(require_app_version)])
router.include_router(enroll.router)
router.include_router(sessions.router)
