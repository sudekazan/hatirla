"""Uygulama fabrikası."""

from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import FastAPI, Request
from fastapi.encoders import jsonable_encoder
from fastapi.exception_handlers import http_exception_handler
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse, RedirectResponse
from fastapi.staticfiles import StaticFiles
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import sessionmaker
from starlette.exceptions import HTTPException as StarletteHTTPException
from starlette.middleware.sessions import SessionMiddleware

from app.api import router as api_router
from app.config import Settings, get_settings
from app.db import make_engine
from app.panel import router as panel_router
from app.panel.auth import LoginRequired, current_user, templates
from app.panel.common import render
from app.ratelimit import SlidingWindowLimiter


PANEL_ERROR_TITLES = {403: "Erişim yok", 404: "Bulunamadı"}
PANEL_ERROR_DEFAULTS = {404: "Aradığınız sayfa bulunamadı."}


def _panel_error_page(request: Request, exc: StarletteHTTPException):
    user = None
    db = request.app.state.sessionmaker()
    try:
        user = current_user(request, db)
    except LoginRequired:
        user = None
    detail = exc.detail if isinstance(exc.detail, str) and exc.detail not in ("Not Found", "Forbidden") else None
    message = detail or PANEL_ERROR_DEFAULTS.get(exc.status_code, "Bir hata oluştu.")
    response = render(
        request,
        user,
        "hata.html",
        {"title": PANEL_ERROR_TITLES.get(exc.status_code, "Hata"), "message": message},
        status=exc.status_code,
    )
    db.close()
    if exc.headers:
        response.headers.update(exc.headers)
    return response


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

    @app.exception_handler(StarletteHTTPException)
    async def http_error(request: Request, exc: StarletteHTTPException):
        # /panel altında hata JSON değil, Türkçe bir sayfa olarak gösterilir.
        if not request.url.path.startswith("/panel"):
            return await http_exception_handler(request, exc)
        return _panel_error_page(request, exc)

    @app.get("/", include_in_schema=False)
    def root() -> RedirectResponse:
        return RedirectResponse("/panel/", status_code=303)

    # Mağazaların istediği herkese açık sayfa. Metin, kodun topladığı alanlarla birlikte
    # güncellenir (tests/test_privacy_page.py).
    @app.api_route("/gizlilik", methods=["GET", "HEAD"], include_in_schema=False)
    def privacy(request: Request):
        return templates.TemplateResponse(request, "gizlilik.html")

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
