"""기존 회차에는 최초 진행 규칙과 저장 형식을 유지한다."""
from alembic import op
import sqlalchemy as sa

revision = "v002_proofs"
down_revision = "v001_local"
branch_labels = None
depends_on = None


def upgrade():
    for name in ("ruleset_version", "save_version"):
        op.add_column("runs", sa.Column(name, sa.Integer, nullable=False, server_default="1"))
    op.add_column("runs", sa.Column("proofs", sa.JSON, nullable=False, server_default="{}"))


def downgrade():
    # 새 형식의 이력에는 장면 이동이 아닌 근거 제출도 들어 있다.
    if op.get_bind().scalar(sa.text("SELECT count(*) FROM runs WHERE save_version > 1")):
        raise RuntimeError("새 저장 형식의 회차가 있어 이전 버전으로 되돌릴 수 없습니다.")
    for name in ("proofs", "save_version", "ruleset_version"):
        op.drop_column("runs", name)
