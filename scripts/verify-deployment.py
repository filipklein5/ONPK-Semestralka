#!/usr/bin/env python3
"""Verify the deployed public API and clean up only the test's own todo."""

import json
import re
import sys
import time
import urllib.error
import urllib.request
import uuid
from pathlib import Path


def image_tag(root, component):
    content = (root / "deploy" / f"{component}-image.yaml").read_text()
    match = re.search(r'^  tag:\s*["\']?([0-9A-Za-z.-]+)["\']?\s*$', content, re.M)
    if not match:
        raise ValueError(f"Missing {component} image tag")
    return match.group(1)


def request(base, path, status=200, method="GET", data=None):
    payload = None if data is None else json.dumps(data).encode()
    req = urllib.request.Request(
        base.rstrip("/") + path,
        data=payload,
        headers={"Content-Type": "application/json", "Connection": "close"},
        method=method,
    )
    try:
        with urllib.request.urlopen(req, timeout=8) as response:
            if response.status != status:
                raise RuntimeError(f"{path}: expected HTTP {status}, got {response.status}")
            return json.load(response) if status != 204 else None
    except urllib.error.HTTPError as error:
        raise RuntimeError(f"{method} {base}{path}: HTTP {error.code}") from None
    except (OSError, ValueError) as error:
        raise RuntimeError(f"{method} {path}: {type(error).__name__}") from None


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def verify(base, web, api, timeout):
    deadline = time.monotonic() + timeout
    while True:
        try:
            require(request(base, "/healthz").get("status") == "ok", "Frontend health failed")
            require(request(base, "/version").get("version") == web, "Wrong frontend version")
            info = request(base, "/api/info")
            require(info.get("version") == api and info.get("instance"), "Wrong backend version or instance")
            require(info.get("databaseConnected") is True, "Database not connected")
            require(isinstance(request(base, "/api/todos"), list), "Database read failed")
            break
        except RuntimeError as error:
            if time.monotonic() >= deadline:
                raise
            print(f"Waiting for {base}: {error}", flush=True)
            time.sleep(5)

    marker = f"ONPK smoke {uuid.uuid4()}"
    todo_id = None
    try:
        item = request(base, "/api/todos", 201, "POST", {"title": marker})
        require(item.get("title") == marker, "Unexpected test todo")
        candidate = item.get("_id")
        require(isinstance(candidate, str) and re.fullmatch(r"[a-f0-9]{24}", candidate), "Invalid todo ID")
        todo_id = candidate
        path = "/api/todos/" + todo_id
        require(request(base, path, 200, "PATCH", {"done": True}).get("done") is True, "Update failed")
        require(any(row.get("_id") == todo_id and row.get("done") is True for row in request(base, "/api/todos")), "Stored update not found")
    finally:
        if todo_id and re.fullmatch(r"[a-f0-9]{24}", todo_id):
            request(base, "/api/todos/" + todo_id, 204, "DELETE")
        elif todo_id is None:
            for row in request(base, "/api/todos"):
                if row.get("title") == marker and re.fullmatch(r"[a-f0-9]{24}", row.get("_id", "")):
                    request(base, "/api/todos/" + row["_id"], 204, "DELETE")
        require(all(row.get("title") != marker for row in request(base, "/api/todos")), "Test todo cleanup failed")

    instances = {request(base, "/api/info").get("instance") for _ in range(20)}
    require(all(instances), "Missing backend instance")
    print(f"PASS frontend={web} backend={api}; CRUD passed; backend instances: {', '.join(sorted(instances))}")


if __name__ == "__main__":
    try:
        root, url, timeout = sys.argv[1:]
        root = Path(root)
        verify(url, image_tag(root, "frontend"), image_tag(root, "backend"), int(timeout))
    except (RuntimeError, ValueError, KeyError, TypeError) as error:
        print(f"Verification failed: {error}", file=sys.stderr)
        sys.exit(1)
