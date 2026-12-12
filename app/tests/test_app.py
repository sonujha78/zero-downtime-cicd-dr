from fastapi.testclient import TestClient

import main

client = TestClient(main.app)


def test_health_ok():
    r = client.get("/health")
    assert r.status_code == 200
    assert r.json()["status"] == "ok"


def test_health_fails_on_broken_release(tmp_path, monkeypatch):
    flag = tmp_path / "BROKEN"
    flag.touch()
    monkeypatch.setattr(main, "BROKEN_FLAG", str(flag))
    assert client.get("/health").status_code == 503


def test_version():
    assert "version" in client.get("/version").json()
