import os

import psycopg
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel

VERSION = os.getenv("APP_VERSION", "dev")
COLOR = os.getenv("COLOR", "none")
DB_URL = os.getenv("DATABASE_URL")
BROKEN_FLAG = "/srv/BROKEN"

app = FastAPI()


class Item(BaseModel):
    name: str


def db():
    return psycopg.connect(DB_URL, connect_timeout=3)


@app.get("/health")
def health():
    if os.path.exists(BROKEN_FLAG):
        raise HTTPException(503, "release is broken")
    if DB_URL:
        try:
            with db() as conn:
                conn.execute("SELECT count(*) FROM schema_v2_users")
        except Exception as exc:
            raise HTTPException(503, f"database unavailable: {type(exc).__name__}")
    return {"status": "ok", "version": VERSION, "color": COLOR}


@app.get("/version")
def version():
    return {"version": VERSION, "color": COLOR}


@app.get("/items")
def list_items():
    with db() as conn:
        conn.execute("CREATE TABLE IF NOT EXISTS items (id SERIAL PRIMARY KEY, name TEXT NOT NULL)")
        rows = conn.execute("SELECT id, name FROM items ORDER BY id").fetchall()
    return [{"id": r[0], "name": r[1]} for r in rows]


@app.post("/items", status_code=201)
def add_item(item: Item):
    with db() as conn:
        conn.execute("CREATE TABLE IF NOT EXISTS items (id SERIAL PRIMARY KEY, name TEXT NOT NULL)")
        conn.execute("INSERT INTO items (name) VALUES (%s)", (item.name,))
    return {"created": item.name}
