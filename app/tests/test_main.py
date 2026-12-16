from fastapi.testclient import TestClient

from main import app, rule_based_summary

client = TestClient(app)


def test_health():
    r = client.get("/health")
    assert r.status_code == 200
    assert r.json()["status"] == "ok"


def test_create_and_get_call():
    r = client.post("/calls", json={"caller": "Jane", "transcript": "My internet is broken. Please help."})
    assert r.status_code == 201
    body = r.json()
    assert body["sentiment"] == "negative"
    r2 = client.get(f"/calls/{body['id']}")
    assert r2.status_code == 200
    assert r2.json()["caller"] == "Jane"


def test_missing_call_returns_404():
    assert client.get("/calls/does-not-exist").status_code == 404


def test_rejects_empty_transcript():
    assert client.post("/calls", json={"caller": "Jane", "transcript": ""}).status_code == 422


def test_rule_based_summary_neutral():
    summary, sentiment = rule_based_summary("I want to update my address. Thanks.")
    assert summary == "I want to update my address"
    assert sentiment == "neutral"


def test_metrics_endpoint():
    r = client.get("/metrics")
    assert r.status_code == 200
    assert "callops_requests_total" in r.text


# ---------- Phase 4: Azure OpenAI auth modes (no API keys on the hardened account) ----------
import main as app_main


def _clear_ai_env(monkeypatch):
    for k in ("AZURE_OPENAI_ENDPOINT", "AZURE_OPENAI_DEPLOYMENT", "AZURE_OPENAI_KEY",
              "AZURE_OPENAI_TOKEN", "AZURE_OPENAI_AUTH"):
        monkeypatch.delenv(k, raising=False)
    monkeypatch.setenv("AZURE_OPENAI_ENDPOINT", "https://example.openai.azure.com")
    monkeypatch.setenv("AZURE_OPENAI_DEPLOYMENT", "callops-chat")


def test_ai_enabled_key_mode_needs_key(monkeypatch):
    _clear_ai_env(monkeypatch)
    assert app_main.ai_enabled() is False
    monkeypatch.setenv("AZURE_OPENAI_KEY", "k")
    assert app_main.ai_enabled() is True
    assert app_main._auth_headers() == {"api-key": "k"}


def test_ai_enabled_token_mode_uses_bearer(monkeypatch):
    _clear_ai_env(monkeypatch)
    monkeypatch.setenv("AZURE_OPENAI_AUTH", "token")
    assert app_main.ai_enabled() is False
    monkeypatch.setenv("AZURE_OPENAI_TOKEN", "t")
    assert app_main.ai_enabled() is True
    assert app_main._auth_headers() == {"Authorization": "Bearer t"}


def test_managed_identity_token_is_fetched_and_cached(monkeypatch):
    _clear_ai_env(monkeypatch)
    monkeypatch.setenv("AZURE_OPENAI_AUTH", "managed-identity")
    assert app_main.ai_enabled() is True
    calls = []

    class FakeResp:
        def raise_for_status(self):
            pass

        def json(self):
            return {"access_token": "mi-token", "expires_on": str(app_main.time.time() + 3600)}

    def fake_get(url, **kw):
        calls.append(url)
        assert kw["headers"] == {"Metadata": "true"}
        return FakeResp()

    app_main._MI_TOKEN.update(value="", expires=0.0)
    monkeypatch.setattr(app_main.httpx, "get", fake_get)
    assert app_main._auth_headers() == {"Authorization": "Bearer mi-token"}
    assert app_main._auth_headers() == {"Authorization": "Bearer mi-token"}
    assert len(calls) == 1  # cached, not fetched twice
