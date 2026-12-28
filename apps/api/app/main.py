from contextlib import asynccontextmanager
from uuid import UUID
from fastapi import FastAPI, Depends, APIRouter
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from fastapi.security import HTTPBearer
from fastapi.staticfiles import StaticFiles
from sqlalchemy import text

from . import play, schemas
from .db import engine_for
from .publication import list_cases, bootstrap
from .settings import API, origins


def create_app(engine=None):
    db = engine if engine is not None else engine_for()

    @asynccontextmanager
    async def lifespan(_):
        bootstrap(db)
        try:
            yield
        finally:
            if engine is None:
                db.dispose()

    api = FastAPI(title="DEADFEED · Local Preview", version="0.1.0", lifespan=lifespan)
    api.add_middleware(CORSMiddleware, allow_origins=origins(), allow_methods=["GET","POST"],
                       allow_headers=["Authorization","Content-Type"])
    router = APIRouter(prefix="/api/v1")
    bearer = HTTPBearer()

    @api.exception_handler(play.PlayError)
    async def play_error(_, exc):
        return JSONResponse({"detail": exc.detail}, status_code=exc.status)

    @api.exception_handler(RequestValidationError)
    async def invalid_request(_, exc):
        # Missing fields can attach the entire body (including a start key) to an error.
        # Even an unknown field name is caller-supplied. Return only known locations.
        fields = {"body", "path", "run_id", *schemas.Start.model_fields, *schemas.SelectChoice.model_fields,
                  *schemas.SubmitProof.model_fields}
        messages = {"missing": "필수 항목이 없습니다.", "extra_forbidden": "허용되지 않은 항목입니다."}
        detail = [
            {"loc": [part for part in error["loc"] if part in fields],
             "type": error["type"], "msg": messages.get(error["type"], "요청 형식을 확인해 주세요.")}
            for error in exc.errors()
        ]
        return JSONResponse({"detail": detail}, status_code=422)

    @api.middleware("http")
    async def private_content(request, call_next):
        response = await call_next(request)
        response.headers["Cache-Control"] = "no-store"
        response.headers["X-Content-Type-Options"] = "nosniff"
        if request.url.path in {"/", "/index.html"}:
            response.headers["Content-Security-Policy"] = (
                "default-src 'self'; img-src 'self' data:; object-src 'none'; "
                "base-uri 'none'; frame-ancestors 'none'; form-action 'none'")
        return response

    @router.get("/health")
    def health():
        with db.connect() as conn:
            conn.execute(text("SELECT 1"))
        return {"status": "ok", "database": db.dialect.name, "mode": "preview"}

    @router.get("/cases", response_model=list[schemas.Listing])
    def cases():
        return list_cases(db)

    @router.post("/runs", response_model=schemas.Started)
    def start(body: schemas.Start):
        return play.start(db, body.case_id, body.request_id)

    @router.get("/runs/{run_id}", response_model=schemas.PublicState)
    def resume(run_id: UUID, credentials=Depends(bearer)):
        return play.read(db, run_id, credentials.credentials)

    @router.post("/runs/{run_id}/choices", response_model=schemas.PublicState)
    def choose(run_id: UUID, body: schemas.SelectChoice, credentials=Depends(bearer)):
        return play.choose(db, run_id, credentials.credentials, **body.model_dump())

    @router.post("/runs/{run_id}/proofs", response_model=schemas.PublicState)
    def prove(run_id: UUID, body: schemas.SubmitProof, credentials=Depends(bearer)):
        return play.prove(db, run_id, credentials.credentials, **body.model_dump())

    api.include_router(router)
    # The player never receives the repository root, operator tools, or raw cases.
    api.mount("/", StaticFiles(directory=API / "web", html=True), name="player")
    return api


app = create_app()
