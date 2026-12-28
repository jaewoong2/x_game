"""Session transactions. All graph navigation happens here, never on the client."""
from hashlib import sha256
from secrets import compare_digest, token_hex
from uuid import uuid4
import sqlalchemy as sa

from .content import project_state
from .db import releases, runs, receipts, catalog, write


class PlayError(Exception):
    def __init__(self, status, detail):
        super().__init__(detail)
        self.status, self.detail = status, detail


def _digest(value):
    return sha256(value.encode()).hexdigest()


def _token(salt, key):
    # The high-entropy creation UUID acts as a retry credential. Never log it.
    return _digest(f"deadfeed.local.v1/{salt}/{key}")


def _payload(conn, row):
    return conn.scalar(sa.select(releases.c.payload).where(
        releases.c.case_id == row["case_id"], releases.c.version == row["version"]))


def _alias(row, kind, key):
    # Descriptive author IDs may themselves contain the solution.
    return "v_" + _digest(f'{row["salt"]}/{kind}/{key}')[:32]


def _state(case, row, seq=None):
    count = row["seq"] if seq is None else seq
    history = row["history"][:count + 1]
    view = project_state(case, history[-1], history)
    for kind, items in view.items():
        for item in ([items] if kind == "scene" else items):
            item["id"] = _alias(row, kind, item["id"])
            if kind == "posts" and item["parent"]:
                item["parent"] = _alias(row, "posts", item["parent"])
    return {
        "run_id": row["run_id"], "case_id": row["case_id"], "title": case["title"],
        "version": row["version"], "seq": count,
        **view,
    }


def _owned(conn, run_id, token, *, lock=False):
    stmt = sa.select(runs).where(runs.c.run_id == str(run_id))
    row = conn.execute(stmt.with_for_update() if lock else stmt).mappings().first()
    if not row or not compare_digest(row["token_hash"], _digest(token)):
        raise PlayError(404, "이 회차를 열 수 없습니다.")
    return row


def start(engine, case_id, request_id):
    key = str(request_id)
    try:
        with write(engine) as conn:
            entry = conn.execute(sa.select(catalog).where(catalog.c.case_id == case_id)
                                 .with_for_update()).mappings().first()
            existing = conn.execute(sa.select(runs).where(runs.c.start_hash == _digest(key))).mappings().first()
            if existing:
                if existing["case_id"] != case_id:
                    raise PlayError(409, "이미 다른 사건에 사용한 요청입니다.")
                return {"token": _token(existing["salt"], key),
                        "state": _state(_payload(conn, existing), existing, 0)}
            if not entry or not entry["visible"]:
                raise PlayError(404, "해당 사건은 지금 시작할 수 없습니다.")
            case = _payload(conn, entry)
            salt = token_hex(24)
            token = _token(salt, key)
            row = dict(run_id=str(uuid4()), case_id=case_id, version=entry["version"],
                       start_hash=_digest(key), salt=salt, token_hash=_digest(token),
                       seq=0, history=[case["start"]])
            conn.execute(runs.insert().values(**row))
            return {"token": token, "state": _state(case, row)}
    except sa.exc.IntegrityError as exc:
        raise PlayError(409, "시작 요청이 충돌했습니다. 같은 요청으로 재시도하세요.") from exc


def read(engine, run_id, token):
    with engine.connect() as conn:
        row = _owned(conn, run_id, token)
        return _state(_payload(conn, row), row)


def choose(engine, run_id, token, choice_id, request_id, expected_seq):
    run_id, key = str(run_id), str(request_id)
    with write(engine) as conn:
        row = _owned(conn, run_id, token, lock=True)
        case = _payload(conn, row)
        prior = conn.execute(sa.select(receipts).where(
            receipts.c.run_id == run_id, receipts.c.request_id == key)).mappings().first()
        if prior:
            if prior["choice_id"] != choice_id or prior["result_seq"] != expected_seq + 1:
                raise PlayError(409, "같은 요청 번호로 다른 선택을 보냈습니다.")
            return _state(case, row, prior["result_seq"])
        if row["seq"] != expected_seq:
            raise PlayError(409, "다른 화면에서 진행된 회차입니다. 새로 불러오세요.")
        edge = next((e for e in case["choices"] if e["from"] == row["history"][-1]
                     and _alias(row, "choices", e["id"]) == choice_id), None)
        if edge is None:
            raise PlayError(422, "현재 장면에서 선택할 수 없습니다.")
        change = {"history": [*row["history"], edge["to"]], "seq": row["seq"] + 1}
        conn.execute(runs.update().where(runs.c.run_id == run_id).values(**change))
        conn.execute(receipts.insert().values(run_id=run_id, request_id=key,
                     result_seq=change["seq"], choice_id=choice_id))
        return _state(case, {**row, **change})
