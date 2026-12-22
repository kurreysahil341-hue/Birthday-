import importlib
from datetime import datetime

import pytest
from fastapi.testclient import TestClient

import main


@pytest.fixture()
def client(monkeypatch: pytest.MonkeyPatch) -> TestClient:
    monkeypatch.delenv("SYNC_API_KEY", raising=False)
    monkeypatch.setenv("ALLOWED_ORIGINS", "https://allowed.example.com")
    reloaded = importlib.reload(main)
    reloaded.birthdays.clear()
    reloaded._next_id = 1
    return TestClient(reloaded.app, raise_server_exceptions=False)


def test_root_health_check(client: TestClient) -> None:
    response = client.get("/")
    assert response.status_code == 200
    assert response.json() == {
        "status": "online",
        "app": "Birthday Reminder App",
        "creator": "Sahil Kurre",
    }


def test_cors_restricts_origins_without_wildcard(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    monkeypatch.setenv("ALLOWED_ORIGINS", "*, https://app.example.com")
    reloaded = importlib.reload(main)
    test_client = TestClient(reloaded.app)

    allowed = test_client.options(
        "/api/birthdays",
        headers={
            "Origin": "https://app.example.com",
            "Access-Control-Request-Method": "GET",
            "Access-Control-Request-Headers": "Content-Type, X-Sync-Key",
        },
    )
    assert allowed.headers.get("access-control-allow-origin") == "https://app.example.com"
    allow_headers = (allowed.headers.get("access-control-allow-headers") or "").lower()
    assert "x-sync-key" in allow_headers

    disallowed = test_client.options(
        "/api/birthdays",
        headers={
            "Origin": "https://evil.example.com",
            "Access-Control-Request-Method": "GET",
        },
    )
    assert disallowed.headers.get("access-control-allow-origin") is None
    assert disallowed.headers.get("access-control-allow-origin") != "*"


def test_transfer_endpoint_returns_timestamped_response(client: TestClient) -> None:
    response = client.post("/api/transfer", json={"data": "  Hello Flutter  "})
    assert response.status_code == 200
    body = response.json()
    assert body["status"] == "processed"
    assert body["processed"] == "Hello Flutter"
    assert body["length"] == len("Hello Flutter")
    parsed_ts = datetime.fromisoformat(body["timestamp"])
    assert parsed_ts.tzinfo is not None


def test_transfer_rejects_blank_or_oversized_payloads(client: TestClient) -> None:
    blank = client.post("/api/transfer", json={"data": "   "})
    assert blank.status_code == 422

    oversized = client.post("/api/transfer", json={"data": "x" * 10001})
    assert oversized.status_code == 422

    malformed = client.post("/api/transfer", json={"wrong": 123})
    assert malformed.status_code == 422


def test_birthdays_create_and_list(client: TestClient) -> None:
    empty_res = client.get("/api/birthdays")
    assert empty_res.status_code == 200
    assert empty_res.json() == []

    create_res = client.post(
        "/api/birthdays",
        json={"name": "Aarav Patel", "date": "1998-05-14", "note": "  Friend \x00 "},
    )
    assert create_res.status_code == 201
    created = create_res.json()
    assert created["id"] == 1
    assert created["name"] == "Aarav Patel"
    assert created["date"] == "1998-05-14"
    assert created["note"] == "Friend"

    list_res = client.get("/api/birthdays")
    assert list_res.status_code == 200
    assert list_res.json() == [created]


def test_birthdays_rejects_invalid_and_oversized_payloads(client: TestClient) -> None:
    blank_name = client.post(
        "/api/birthdays",
        json={"name": "   ", "date": "1998-05-14"},
    )
    assert blank_name.status_code == 422

    missing_date = client.post("/api/birthdays", json={"name": "Priya"})
    assert missing_date.status_code == 422

    long_name = client.post(
        "/api/birthdays",
        json={"name": "a" * 121, "date": "1998-05-14"},
    )
    assert long_name.status_code == 422

    long_note = client.post(
        "/api/birthdays",
        json={"name": "Priya", "date": "1998-05-14", "note": "n" * 501},
    )
    assert long_note.status_code == 422


def test_optional_sync_api_key_enforcement(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("SYNC_API_KEY", "test-ephemeral-key")
    reloaded = importlib.reload(main)
    test_client = TestClient(reloaded.app)

    assert test_client.get("/").status_code == 200
    assert test_client.get("/api/birthdays").status_code == 401
    assert (
        test_client.get("/api/birthdays", headers={"X-Sync-Key": "wrong"}).status_code
        == 401
    )
    assert (
        test_client.post("/api/transfer", json={"data": "blocked"}).status_code == 401
    )
    assert (
        test_client.post(
            "/api/birthdays",
            json={"name": "Blocked", "date": "1999-01-01"},
        ).status_code
        == 401
    )
    assert (
        test_client.get(
            "/api/birthdays",
            headers={"X-Sync-Key": "test-ephemeral-key"},
        ).status_code
        == 200
    )
    assert (
        test_client.post(
            "/api/transfer",
            headers={"X-Sync-Key": "test-ephemeral-key"},
            json={"data": "ok"},
        ).status_code
        == 200
    )
    assert (
        test_client.post(
            "/api/birthdays",
            headers={"X-Sync-Key": "test-ephemeral-key"},
            json={"name": "Allowed", "date": "1999-01-01"},
        ).status_code
        == 201
    )


def test_unhandled_error_does_not_leak_traceback(client: TestClient) -> None:
    @main.app.get("/_test_boom")
    def boom() -> None:
        raise RuntimeError("sensitive internal detail")

    response = client.get("/_test_boom")
    assert response.status_code == 500
    assert response.json() == {"detail": "Internal server error."}
    assert "Traceback" not in response.text
    assert "sensitive internal detail" not in response.text


def test_metrics_logging_excludes_sensitive_data(
    monkeypatch: pytest.MonkeyPatch,
    caplog: pytest.LogCaptureFixture,
) -> None:
    secret_key = "super-secret-sync-token"
    monkeypatch.setenv("SYNC_API_KEY", secret_key)
    monkeypatch.setenv("ALLOWED_ORIGINS", "https://allowed.example.com")
    reloaded = importlib.reload(main)
    test_client = TestClient(reloaded.app)

    caplog.set_level("INFO", logger="birthday_reminder.metrics")
    bday_res = test_client.post(
        "/api/birthdays",
        headers={"X-Sync-Key": secret_key},
        json={
            "name": "Priya Verma",
            "date": "1995-08-22",
            "note": "Private gift idea",
        },
    )
    assert bday_res.status_code == 201

    transfer_res = test_client.post(
        "/api/transfer",
        headers={"X-Sync-Key": secret_key},
        json={"data": "Confidential transfer payload"},
    )
    assert transfer_res.status_code == 200

    log_text = "\n".join(record.getMessage() for record in caplog.records)
    assert "method=POST path=/api/birthdays status=201 duration_ms=" in log_text
    assert "method=POST path=/api/transfer status=200 duration_ms=" in log_text
    assert "total=2" in log_text
    assert "err_4xx=0 err_5xx=0" in log_text

    # Ensure zero PII, birthday fields, transfer payloads, or secrets are logged.
    for forbidden in (
        "Priya Verma",
        "1995-08-22",
        "Private gift idea",
        "Confidential transfer payload",
        secret_key,
    ):
        assert forbidden not in log_text

