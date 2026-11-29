from sqlalchemy import inspect
from sqlmodel import SQLModel, create_engine, Session
from app.core.config import settings

engine = create_engine(
    settings.DATABASE_URL, 
    echo=True, 
    connect_args={"check_same_thread": False}
)

def create_db_and_tables():
    SQLModel.metadata.create_all(engine)
    if "user" not in inspect(engine).get_table_names():
        return

    user_columns = {
        column["name"] for column in inspect(engine).get_columns("user")
    }
    missing_columns = {
        "subscription_plan": "VARCHAR NOT NULL DEFAULT 'Free'",
        "security_alerts_enabled": "BOOLEAN NOT NULL DEFAULT 1",
        "weekly_report_enabled": "BOOLEAN NOT NULL DEFAULT 0",
    }
    columns_to_add = {
        name: definition
        for name, definition in missing_columns.items()
        if name not in user_columns
    }
    if columns_to_add:
        with engine.begin() as connection:
            for name, definition in columns_to_add.items():
                connection.exec_driver_sql(
                    f'ALTER TABLE "user" ADD COLUMN {name} {definition}'
                )

def get_session():
    with Session(engine) as session:
        yield session
