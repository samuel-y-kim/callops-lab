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
