from alembic import context
from app.db import meta, engine_for


def run(connection):
    context.configure(connection=connection, target_metadata=meta, compare_type=True,
                      render_as_batch=connection.dialect.name == "sqlite")
    with context.begin_transaction():
        context.run_migrations()


provided = context.config.attributes.get("connection")
if provided is not None:
    run(provided)
else:
    with engine_for().begin() as conn:
        run(conn)
