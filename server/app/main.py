"""Uygulama fabrikası."""

from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import FastAPI, Request
from fastapi.encoders import jsonable_encoder
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse, RedirectResponse
from fastapi.staticfiles import StaticFiles
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import sessionmaker
from starlette.middleware.sessions import SessionMiddleware

from app.api import router as api_router
from app.config import Settings, get_settings
from app.db import make_engine
from app.panel import router as panel_router
from app.panel.auth import LoginRequired
from app.ratelimit import SlidingWindowLimiter


def create_app(settings: Settings | None = None) -> FastAPI:
    settings = settings or get_settings()
    engine = make_engine(settings.database_url)

    @asynccontextmanager
    async def lifespan(app: FastAPI):
        yield
        engine.dispose()

    app = FastAPI(
        title="Hatırla",
        docs_url="/api/docs" if settings.api_docs else None,
        openapi_url="/api/openapi.json",
        redoc_url=None,
        lifespan=lifespan,
    )
    app.state.settings = settings
    app.state.engine = engine
    app.state.sessionmaker = sessionmaker(bind=engine, expire_on_commit=False)
    app.state.enroll_limiter = SlidingWindowLimiter(
        settings.enroll_rate_limit_per_minute, window_seconds=60
    )
    app.state.login_limiter = SlidingWindowLimiter(
        settings.login_rate_limit_per_minute, window_seconds=60
    )

    app.add_middleware(
        SessionMiddleware,
        secret_key=settings.secret_key.get_secret_value(),
        session_cookie="hatirla_panel",
        path="/panel",
        max_age=settings.session_max_age_seconds,
        same_site="strict",
        https_only=True,
    )
    app.mount(
        "/panel/static",
        StaticFiles(directory=Path(__file__).parent / "panel" / "static"),
        name="panel_static",
    )
    app.include_router(api_router)
    app.include_router(panel_router)

    @app.exception_handler(LoginRequired)
    async def login_required(request: Request, exc: LoginRequired) -> RedirectResponse:
        return RedirectResponse("/panel/giris", status_code=303)

    @app.get("/", include_in_schema=False)
    def root() -> RedirectResponse:
        return RedirectResponse("/panel/", status_code=303)

    @app.exception_handler(RequestValidationError)
    async def validation_error(request: Request, exc: RequestValidationError) -> JSONResponse:
        # Gönderilen değer ('input') cevaba yazılmaz: NaN gibi değerler JSON'a çevrilemez
        # ve 400 denemelik bir gövdenin tamamı geri gönderilmemiş olur.
        errors = [{k: v for k, v in e.items() if k != "input"} for e in exc.errors()]
        return JSONResponse({"detail": jsonable_encoder(errors)}, status_code=422)

    @app.get("/healthz", include_in_schema=False)
    def healthz():
        try:
            with engine.connect() as conn:
                conn.execute(text("SELECT 1"))
        except SQLAlchemyError:
            return JSONResponse({"status": "db_unavailable"}, status_code=503)
        return {"status": "ok"}

    return app
