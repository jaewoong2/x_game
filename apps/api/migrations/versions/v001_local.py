"""Versioned preview releases and idempotent play sessions."""
from alembic import op
import sqlalchemy as sa

revision = "v001_local"
down_revision = None
branch_labels = None
depends_on = None


def upgrade():
    col = sa.Column
    op.create_table("releases",
        col("case_id", sa.String(64), primary_key=True),
        col("version", sa.Integer, primary_key=True),
        col("title", sa.Text, nullable=False),
        col("description", sa.Text, nullable=False),
        col("digest", sa.String(64), nullable=False),
        col("payload", sa.JSON, nullable=False),
        col("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.UniqueConstraint("case_id", "digest"), sa.CheckConstraint("version > 0"))
    ref = lambda: sa.ForeignKeyConstraint(["case_id","version"],["releases.case_id","releases.version"])
    op.create_table("catalog",
        col("case_id", sa.String(64), primary_key=True),
        col("version", sa.Integer, nullable=False),
        col("visible", sa.Boolean, nullable=False), ref())
    op.create_table("runs",
        col("run_id", sa.String(36), primary_key=True),
        col("case_id", sa.String(64), nullable=False),
        col("version", sa.Integer, nullable=False),
        col("start_hash", sa.String(64), unique=True, nullable=False),
        col("salt", sa.String(48), nullable=False),
        col("token_hash", sa.String(64), nullable=False),
        col("seq", sa.Integer, nullable=False),
        col("history", sa.JSON, nullable=False),
        col("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        ref(), sa.CheckConstraint("seq >= 0"))
    op.create_table("choice_receipts",
        col("run_id", sa.String(36), sa.ForeignKey("runs.run_id"), primary_key=True),
        col("request_id", sa.String(36), primary_key=True),
        col("choice_id", sa.String(64), nullable=False),
        col("result_seq", sa.Integer, nullable=False),
        sa.UniqueConstraint("run_id", "result_seq"))


def downgrade():
    for name in ("choice_receipts", "runs", "catalog", "releases"):
        op.drop_table(name)
