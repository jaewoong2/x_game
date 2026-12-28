"""SQLAlchemy Core schema. Change this and add a frozen Alembic migration together."""
from contextlib import contextmanager

import sqlalchemy as sa
from alembic import command
from alembic.config import Config

from .settings import API, LOCAL, database_url

meta = sa.MetaData()
C = sa.Column
releases = sa.Table("releases", meta,
    C("case_id", sa.String(64), primary_key=True),
    C("version", sa.Integer, primary_key=True),
    C("title", sa.Text, nullable=False),
    C("description", sa.Text, nullable=False),
    C("digest", sa.String(64), nullable=False),
    C("payload", sa.JSON, nullable=False),
    C("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
    sa.UniqueConstraint("case_id", "digest"),
    sa.CheckConstraint("version > 0"),
)
catalog = sa.Table("catalog", meta,
    C("case_id", sa.String(64), primary_key=True),
    C("version", sa.Integer, nullable=False),
    C("visible", sa.Boolean, nullable=False),
    sa.ForeignKeyConstraint(["case_id","version"],["releases.case_id","releases.version"]),
)
runs = sa.Table("runs", meta,
    C("run_id", sa.String(36), primary_key=True),
    C("case_id", sa.String(64), nullable=False),
    C("version", sa.Integer, nullable=False),
    C("start_hash", sa.String(64), unique=True, nullable=False),
    C("salt", sa.String(48), nullable=False),
    C("token_hash", sa.String(64), nullable=False),
    C("seq", sa.Integer, nullable=False),
    C("history", sa.JSON, nullable=False),
    C("ruleset_version", sa.Integer, nullable=False, server_default="1"),
    C("save_version", sa.Integer, nullable=False, server_default="1"),
    C("proofs", sa.JSON, nullable=False, server_default="{}"),
    C("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
    sa.ForeignKeyConstraint(["case_id","version"],["releases.case_id","releases.version"]),
    sa.CheckConstraint("seq >= 0"),
)
receipts = sa.Table("choice_receipts", meta,
    C("run_id", sa.String(36), sa.ForeignKey("runs.run_id"), primary_key=True),
    C("request_id", sa.String(36), primary_key=True),
    C("choice_id", sa.String(64), nullable=False),
    C("result_seq", sa.Integer, nullable=False),
    sa.UniqueConstraint("run_id", "result_seq"),
)


def engine_for(url=None):
    url = url or database_url()
    if url.startswith("postgresql://"):
        url = url.replace("postgresql://", "postgresql+psycopg://", 1)
    opts = {}
    if url.startswith("sqlite"):
        LOCAL.mkdir(exist_ok=True)
        opts = {"connect_args": {"check_same_thread": False, "timeout": 10}}
        if url.endswith(":memory:"):
            opts["poolclass"] = sa.pool.StaticPool
    engine = sa.create_engine(url, pool_pre_ping=True, **opts)
    if engine.dialect.name == "sqlite":
        @sa.event.listens_for(engine, "connect")
        def foreign_keys(dbapi, _):
            dbapi.execute("PRAGMA foreign_keys=ON")
    return engine


@contextmanager
def write(engine):
    with engine.begin() as conn:
        if engine.dialect.name == "sqlite":
            conn.exec_driver_sql("BEGIN IMMEDIATE")
        yield conn


def upgrade(engine):
    cfg = Config()
    cfg.set_main_option("script_location", str(API / "migrations").replace("%", "%%"))
    with engine.begin() as conn:
        cfg.attributes["connection"] = conn
        command.upgrade(cfg, "head")
