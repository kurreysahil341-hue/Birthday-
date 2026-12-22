import hmac
import logging
import os
import re
import time
from datetime import datetime, timezone
from threading import Lock
from typing import Optional

import uvicorn
from fastapi import Depends, FastAPI, Header, HTTPException, Request, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field, field_validator

logger = logging.getLogger("birthday_reminder.metrics")
if not logger.handlers:
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(message)s")

_metrics_lock = Lock()
_total_requests = 0
_total_4xx = 0
_total_5xx = 0
_total_slow = 0
_SLOW_REQUEST_MS = 2000.0

_CONTROL_CHARS_RE = re.compile(r"[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]")


def _sanitize_text(value: str) -> str:
    return _CONTROL_CHARS_RE.sub("", value).strip()


def _load_allowed_origins() -> list[str]:
    raw = os.environ.get("ALLOWED_ORIGINS", "")
    origins: list[str] = []
    for entry in raw.split(","):
        origin = entry.strip().rstrip("/")
        if origin and origin != "*" and origin.startswith(("https://", "http://")):
            origins.append(origin)
    return origins


def _verify_sync_key(
    x_sync_key: Optional[str] = Header(default=None, alias="X-Sync-Key"),
) -> None:
    expected = os.environ.get("SYNC_API_KEY", "").strip()
    if not expected:
        return
    if not x_sync_key or not hmac.compare_digest(x_sync_key, expected):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Unauthorized.",
        )


app = FastAPI(title="Birthday Reminder App")

app.add_middleware(
    CORSMiddleware,
    allow_origins=_load_allowed_origins(),
    allow_credentials=False,
    allow_methods=["GET", "POST", "OPTIONS"],
    allow_headers=["Content-Type", "X-Sync-Key"],
)


@app.middleware("http")
async def record_non_sensitive_metrics(request: Request, call_next):
    global _total_requests, _total_4xx, _total_5xx, _total_slow
    start = time.perf_counter()
    status_code = 500
    try:
        response = await call_next(request)
        status_code = response.status_code
        return response
    finally:
        duration_ms = round((time.perf_counter() - start) * 1000.0, 2)
        with _metrics_lock:
            _total_requests += 1
            if 400 <= status_code < 500:
                _total_4xx += 1
            elif status_code >= 500:
                _total_5xx += 1
            if duration_ms >= _SLOW_REQUEST_MS:
                _total_slow += 1
            total_req = _total_requests
            total_4xx = _total_4xx
            total_5xx = _total_5xx
            total_slow = _total_slow

        # Privacy-safe: logs aggregate counts & HTTP metadata only (never bodies, PII, or headers).
        route = request.scope.get("route")
        safe_path = getattr(route, "path", request.url.path)
        logger.info(
            "method=%s path=%s status=%d duration_ms=%.2f total=%d err_4xx=%d err_5xx=%d slow=%d",
            request.method,
            safe_path,
            status_code,
            duration_ms,
            total_req,
            total_4xx,
            total_5xx,
            total_slow,
        )


@app.exception_handler(Exception)
async def unhandled_exception_handler(
    _request: Request,
    _exc: Exception,
) -> JSONResponse:
    return JSONResponse(
        status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
        content={"detail": "Internal server error."},
    )


class TransferRequest(BaseModel):
    data: str = Field(..., min_length=1, max_length=10000)

    @field_validator("data")
    @classmethod
    def validate_data(cls, value: str) -> str:
        cleaned = _sanitize_text(value)
        if not cleaned:
            raise ValueError("Data cannot be blank.")
        return cleaned


class TransferResponse(BaseModel):
    status: str
    data: str
    processed: str
    length: int
    timestamp: str


class BirthdayCreate(BaseModel):
    name: str = Field(..., min_length=1, max_length=120)
    date: str = Field(..., min_length=1, max_length=64)
    note: Optional[str] = Field(default=None, max_length=500)

    @field_validator("name", "date")
    @classmethod
    def validate_non_empty(cls, value: str) -> str:
        cleaned = _sanitize_text(value)
        if not cleaned:
            raise ValueError("Field cannot be blank.")
        return cleaned

    @field_validator("note")
    @classmethod
    def normalize_note(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        cleaned = _sanitize_text(value)
        return cleaned or None


class BirthdayItem(BaseModel):
    id: int
    name: str
    date: str
    note: Optional[str] = None


_birthdays_lock = Lock()
birthdays: list[BirthdayItem] = []
_next_id = 1


@app.get("/")
def root() -> dict[str, str]:
    return {
        "status": "online",
        "app": "Birthday Reminder App",
        "creator": "Sahil Kurre",
    }


@app.post("/api/transfer", response_model=TransferResponse)
def transfer_data(
    payload: TransferRequest,
    _auth: None = Depends(_verify_sync_key),
) -> TransferResponse:
    processed = _sanitize_text(payload.data)
    return TransferResponse(
        status="processed",
        data=payload.data,
        processed=processed,
        length=len(processed),
        timestamp=datetime.now(timezone.utc).isoformat(),
    )


@app.get("/api/birthdays", response_model=list[BirthdayItem])
def get_birthdays(_auth: None = Depends(_verify_sync_key)) -> list[BirthdayItem]:
    with _birthdays_lock:
        return list(birthdays)


@app.post(
    "/api/birthdays",
    response_model=BirthdayItem,
    status_code=status.HTTP_201_CREATED,
)
def add_birthday(
    payload: BirthdayCreate,
    _auth: None = Depends(_verify_sync_key),
) -> BirthdayItem:
    global _next_id
    with _birthdays_lock:
        item = BirthdayItem(
            id=_next_id,
            name=payload.name,
            date=payload.date,
            note=payload.note,
        )
        _next_id += 1
        birthdays.append(item)
        return item


if __name__ == "__main__":
    port = int(os.environ.get("PORT", 8000))
    uvicorn.run("main:app", host="0.0.0.0", port=port)
