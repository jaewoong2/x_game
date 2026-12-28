"""Only the local operator can activate a draft. There is no HTTP import route."""
import json
from hashlib import sha256
from pathlib import Path
import sqlalchemy as sa
from .content import load_case, CaseError
from .db import catalog, releases, upgrade, write
from .settings import SEED


def read_draft(path):
    path = Path(path)
    if path.stat().st_size > 8 * 1024 * 1024:
        raise CaseError("이 개발판의 사건 원고 제한은 8 MiB입니다.")
    def unique(pairs):
        obj = dict(pairs)
        if len(obj) != len(pairs):
            raise CaseError("같은 속성이 중복되었습니다.")
        return obj
    return json.loads(path.read_text(encoding="utf-8-sig"), object_pairs_hook=unique)


def publish(engine, payload, *, only_if_empty=False):
    case = load_case(payload)
    case_id = case["id"]
    digest = sha256(json.dumps(case, ensure_ascii=False, sort_keys=True,
                               allow_nan=False, separators=(",", ":")).encode()).hexdigest()
    with write(engine) as conn:
        if only_if_empty and conn.scalar(sa.select(sa.func.count()).select_from(catalog)):
            return None
        active = conn.execute(sa.select(catalog).where(catalog.c.case_id == case_id)
                              .with_for_update()).first()
        same = conn.scalar(sa.select(releases.c.version).where(
            releases.c.case_id == case_id, releases.c.digest == digest))
        if same is None:
            latest = conn.scalar(sa.select(sa.func.max(releases.c.version))
                                 .where(releases.c.case_id == case_id))
            version = (latest or 0) + 1
            conn.execute(releases.insert().values(case_id=case_id, version=version,
                         title=case["title"], description=case["description"], digest=digest, payload=case))
        else:
            version = same
        if active:
            conn.execute(catalog.update().where(catalog.c.case_id == case_id)
                         .values(version=version, visible=True))
        else:
            conn.execute(catalog.insert().values(case_id=case_id, version=version, visible=True))
    return version


def switch(engine, case_id, version=None):
    """Hide when version is omitted. Keep all referenced releases unchanged."""
    with write(engine) as conn:
        active = conn.scalar(sa.select(catalog.c.version).where(catalog.c.case_id == case_id)
                             .with_for_update())
        if not active:
            raise CaseError("목록에 없는 사건입니다.")
        if version is not None and not conn.scalar(sa.select(releases.c.version).where(
                releases.c.case_id == case_id, releases.c.version == version)):
            raise CaseError("저장된 판본이 없습니다.")
        conn.execute(catalog.update().where(catalog.c.case_id == case_id)
                     .values(version=version or active, visible=version is not None))


def list_cases(engine, *, full=False):
    r, c = releases.c, catalog.c
    columns = [r.case_id, r.version, r.title, r.description]
    if full:
        columns.extend([c.version.label("active"), c.visible, r.created_at])
    stmt = (sa.select(*columns).select_from(releases.join(catalog, r.case_id == c.case_id))
            .order_by(r.case_id, r.version.desc()))
    if not full:
        stmt = stmt.where(c.visible.is_(True), c.version == r.version)
    with engine.connect() as conn:
        return [dict(row) for row in conn.execute(stmt).mappings()]


def bootstrap(engine):
    upgrade(engine)
    with engine.connect() as conn:
        empty = conn.scalar(sa.select(sa.func.count()).select_from(catalog)) == 0
    if empty:
        publish(engine, read_draft(SEED), only_if_empty=True)
