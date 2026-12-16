"""CallOps Lab - a tiny contact-center "call summary" API.

What it does:
  - POST /calls      -> accept a call transcript, return an AI (or rule-based) summary
  - GET  /calls/{id} -> fetch a stored call
  - GET  /health     -> health check for load balancers / Kubernetes probes
  - GET  /metrics    -> Prometheus metrics

AI mode:
  If AZURE_OPENAI_ENDPOINT and AZURE_OPENAI_DEPLOYMENT are set and auth is available,
  summaries come from Azure OpenAI. Otherwise a free rule-based summarizer is used,
  so the whole project runs locally at $0.
  AZURE_OPENAI_AUTH picks how the app authenticates (phase 4: no API keys in Azure):
    managed-identity - token from the VM's managed identity (Azure Instance Metadata Service)
    token            - a short-lived Entra ID token in AZURE_OPENAI_TOKEN (local testing)
    key              - legacy API key in AZURE_OPENAI_KEY (disabled on the hardened account)
"""

import os
import time
import uuid

import httpx
from fastapi import FastAPI, HTTPException, Request, Response
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest
from pydantic import BaseModel, Field

APP_VERSION = os.getenv("APP_VERSION", "dev")

app = FastAPI(title="CallOps Lab", version=APP_VERSION)

# ---- Metrics (Phase 6: monitoring) ----
REQUESTS = Counter("callops_requests_total", "HTTP requests", ["method", "path", "status"])
LATENCY = Histogram("callops_request_seconds", "Request latency", ["path"])
SUMMARIES = Counter("callops_summaries_total", "Summaries created", ["mode"])

# In-memory store. Fine for a lab; in production this would be a managed DB.
CALLS: dict[str, dict] = {}

NEGATIVE_WORDS = {"angry", "cancel", "refund", "broken", "terrible", "complaint", "frustrated"}


class CallIn(BaseModel):
    caller: str = Field(..., min_length=1, max_length=100)
    transcript: str = Field(..., min_length=1, max_length=20000)


class CallOut(BaseModel):
    id: str
    caller: str
    summary: str
    sentiment: str
    mode: str


@app.middleware("http")
async def record_metrics(request: Request, call_next):
    start = time.perf_counter()
    response = await call_next(request)
    path = request.scope.get("route").path if request.scope.get("route") else request.url.path
    LATENCY.labels(path=path).observe(time.perf_counter() - start)
    REQUESTS.labels(method=request.method, path=path, status=response.status_code).inc()
    return response


def rule_based_summary(transcript: str) -> tuple[str, str]:
    """Free fallback: first sentence + simple keyword sentiment."""
    first = transcript.strip().split(".")[0].strip()
    summary = (first[:200] + "...") if len(first) > 200 else first
    words = {w.strip(".,!?").lower() for w in transcript.split()}
    sentiment = "negative" if words & NEGATIVE_WORDS else "neutral"
    return summary, sentiment


def azure_openai_summary(transcript: str) -> tuple[str, str]:
    """Phase 8: AI deployment. Calls an Azure OpenAI chat deployment."""
    endpoint = os.environ["AZURE_OPENAI_ENDPOINT"].rstrip("/")
    deployment = os.environ["AZURE_OPENAI_DEPLOYMENT"]
    url = f"{endpoint}/openai/deployments/{deployment}/chat/completions?api-version={os.getenv('AZURE_OPENAI_API_VERSION', '2025-04-01-preview')}"
    body = {
        "messages": [
            {
                "role": "system",
                "content": "Summarize this contact-center call in one sentence, then on a new "
                "line write only one word for sentiment: positive, neutral, or negative.",
            },
            {"role": "user", "content": transcript},
        ],
        "max_completion_tokens": 1000,  # GPT-5 family: reasoning tokens count toward this limit
    }
    r = httpx.post(url, json=body, headers=_auth_headers(), timeout=20)
    r.raise_for_status()
    text = r.json()["choices"][0]["message"]["content"].strip()
    lines = [l.strip() for l in text.splitlines() if l.strip()]
    sentiment = lines[-1].lower() if len(lines) > 1 else "neutral"
    if sentiment not in {"positive", "neutral", "negative"}:
        sentiment = "neutral"
    return lines[0], sentiment


_MI_TOKEN = {"value": "", "expires": 0.0}
_COGNITIVE_SCOPE = "https://cognitiveservices.azure.com/"


def _auth_headers() -> dict:
    """Auth header for Azure OpenAI, based on AZURE_OPENAI_AUTH (default: key)."""
    mode = os.getenv("AZURE_OPENAI_AUTH", "key")
    if mode == "key":
        return {"api-key": os.environ["AZURE_OPENAI_KEY"]}
    if mode == "token":
        return {"Authorization": f"Bearer {os.environ['AZURE_OPENAI_TOKEN']}"}
    # managed-identity: ask the Azure Instance Metadata Service; cache until 5 min before expiry
    if not _MI_TOKEN["value"] or time.time() > _MI_TOKEN["expires"] - 300:
        r = httpx.get(
            "http://169.254.169.254/metadata/identity/oauth2/token",
            params={"api-version": "2018-02-01", "resource": _COGNITIVE_SCOPE},
            headers={"Metadata": "true"},
            timeout=5,
        )
        r.raise_for_status()
        data = r.json()
        _MI_TOKEN.update(value=data["access_token"], expires=float(data["expires_on"]))
    return {"Authorization": f"Bearer {_MI_TOKEN['value']}"}


def ai_enabled() -> bool:
    if not (os.getenv("AZURE_OPENAI_ENDPOINT") and os.getenv("AZURE_OPENAI_DEPLOYMENT")):
        return False
    mode = os.getenv("AZURE_OPENAI_AUTH", "key")
    if mode == "key":
        return bool(os.getenv("AZURE_OPENAI_KEY"))
    if mode == "token":
        return bool(os.getenv("AZURE_OPENAI_TOKEN"))
    return mode == "managed-identity"


@app.get("/health")
def health():
    return {"status": "ok", "version": APP_VERSION, "ai_mode": "azure-openai" if ai_enabled() else "rule-based"}


@app.post("/calls", response_model=CallOut, status_code=201)
def create_call(call: CallIn):
    mode = "rule-based"
    if ai_enabled():
        try:
            summary, sentiment = azure_openai_summary(call.transcript)
            mode = "azure-openai"
        except Exception:
            # Graceful degradation: if the AI service fails, keep serving.
            summary, sentiment = rule_based_summary(call.transcript)
            mode = "rule-based-fallback"
    else:
        summary, sentiment = rule_based_summary(call.transcript)

    call_id = str(uuid.uuid4())
    record = {"id": call_id, "caller": call.caller, "summary": summary, "sentiment": sentiment, "mode": mode}
    CALLS[call_id] = record
    SUMMARIES.labels(mode=mode).inc()
    return record


@app.get("/calls/{call_id}", response_model=CallOut)
def get_call(call_id: str):
    if call_id not in CALLS:
        raise HTTPException(status_code=404, detail="call not found")
    return CALLS[call_id]


@app.get("/metrics")
def metrics():
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)
