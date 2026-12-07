#!/usr/bin/env python3
"""
publish_roblox.py
Publishes SolsticeFjord.rbxlx to a Roblox experience using Open Cloud APIs.

Supports both:
- Legacy Place Publishing API (`universe-places:write`):
  POST https://apis.roblox.com/universes/v1/{universeId}/places/{placeId}/versions
- Assets API v1 (`universe:publish` / `universe-places:write`):
  PATCH https://apis.roblox.com/assets/v1/assets/{placeId}

Reads the API key from ROBLOX_OPEN_CLOUD_KEY first, falling back to ROBLOX_API_KEY.
Usage:
    python3 tools/publish_roblox.py --universe-id <UNIVERSE_ID> --place-id <PLACE_ID> --api assets
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import time
import urllib.error
import urllib.request
import uuid
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parent.parent
DEFAULT_PLACE_FILE = ROOT_DIR / "SolsticeFjord.rbxlx"
ASSETS_FALLBACK_STATUSES = {403, 404, 405, 410}


def get_api_key() -> str:
    return (
        os.environ.get("ROBLOX_OPEN_CLOUD_KEY", "").strip()
        or os.environ.get("ROBLOX_API_KEY", "").strip()
    )


def get_content_type(place_file: Path) -> str:
    return "application/xml" if place_file.suffix.lower() == ".rbxlx" else "application/octet-stream"


def publish_legacy(
    universe_id: str,
    place_id: str,
    place_file: Path,
    version_type: str,
    api_key: str,
) -> tuple[int, int | None, str]:
    data = place_file.read_bytes()
    content_type = get_content_type(place_file)
    url = f"https://apis.roblox.com/universes/v1/{universe_id}/places/{place_id}/versions?versionType={version_type}"

    req = urllib.request.Request(
        url,
        data=data,
        method="POST",
        headers={
            "x-api-key": api_key,
            "Content-Type": content_type,
        },
    )

    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            body = resp.read().decode("utf-8", errors="replace")
            try:
                parsed = json.loads(body)
                version_num = parsed.get("versionNumber", "unknown")
            except json.JSONDecodeError:
                version_num = body
            print(f"Successfully published {place_file.name} via Place Publishing API -> version {version_num}")
            print(f"Play URL: https://www.roblox.com/games/{place_id}")
            return 0, resp.status, ""
    except urllib.error.HTTPError as err:
        err_body = err.read().decode("utf-8", errors="replace")
        return 1, err.code, err_body
    except urllib.error.URLError as err:
        return 1, None, f"Network error connecting to apis.roblox.com: {err.reason}"


def _build_assets_multipart_body(
    place_id: str,
    place_file: Path,
    version_type: str,
) -> tuple[bytes, str]:
    boundary = f"----SolsticeBoundary{uuid.uuid4().hex}"
    request_payload = json.dumps(
        {
            "assetId": int(place_id),
            "assetType": "Place",
            "published": version_type == "Published",
        }
    ).encode("utf-8")
    file_bytes = place_file.read_bytes()
    file_content_type = get_content_type(place_file)

    parts = [
        (
            f"--{boundary}\r\n"
            f'Content-Disposition: form-data; name="request"\r\n'
            f"Content-Type: application/json\r\n\r\n"
        ).encode("utf-8")
        + request_payload
        + b"\r\n",
        (
            f"--{boundary}\r\n"
            f'Content-Disposition: form-data; name="fileContent"; filename="{place_file.name}"\r\n'
            f"Content-Type: {file_content_type}\r\n\r\n"
        ).encode("utf-8")
        + file_bytes
        + b"\r\n",
        f"--{boundary}--\r\n".encode("utf-8"),
    ]
    return b"".join(parts), f"multipart/form-data; boundary={boundary}"


def publish_assets_api(
    place_id: str,
    place_file: Path,
    version_type: str,
    api_key: str,
) -> tuple[int, int | None, str]:
    try:
        int(place_id)
    except ValueError:
        return 1, None, f"Invalid place ID (must be an integer): {place_id}"

    body_bytes, content_type_header = _build_assets_multipart_body(place_id, place_file, version_type)
    patch_url = f"https://apis.roblox.com/assets/v1/assets/{place_id}"
    req = urllib.request.Request(
        patch_url,
        data=body_bytes,
        method="PATCH",
        headers={
            "x-api-key": api_key,
            "Content-Type": content_type_header,
        },
    )

    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            resp_body = resp.read().decode("utf-8", errors="replace")
    except urllib.error.HTTPError as err:
        err_body = err.read().decode("utf-8", errors="replace")
        return 1, err.code, err_body
    except urllib.error.URLError as err:
        return 1, None, f"Network error connecting to apis.roblox.com: {err.reason}"

    try:
        op_init = json.loads(resp_body)
    except json.JSONDecodeError:
        return 1, None, f"Unexpected non-JSON response from Assets API: {resp_body}"

    op_path = op_init.get("path")
    if not op_path and op_init.get("operationId"):
        op_path = f"operations/{op_init['operationId']}"
    if not op_path:
        return 1, None, f"Missing operation path in Assets API response: {resp_body}"

    op_url = f"https://apis.roblox.com/assets/v1/{op_path.lstrip('/')}"
    print(f"Assets API upload accepted ({op_path}); polling operation status...")

    for attempt in range(1, 31):
        poll_req = urllib.request.Request(
            op_url,
            method="GET",
            headers={"x-api-key": api_key},
        )
        try:
            with urllib.request.urlopen(poll_req, timeout=30) as poll_resp:
                poll_body = poll_resp.read().decode("utf-8", errors="replace")
        except urllib.error.HTTPError as err:
            err_body = err.read().decode("utf-8", errors="replace")
            return 1, err.code, err_body
        except urllib.error.URLError as err:
            return 1, None, f"Network error polling Assets operation: {err.reason}"

        try:
            parsed = json.loads(poll_body)
        except json.JSONDecodeError:
            return 1, None, f"Unexpected non-JSON response polling Assets operation: {poll_body}"

        if parsed.get("done") is True:
            if parsed.get("error"):
                return 1, None, f"Assets API operation failed: {json.dumps(parsed['error'])}"
            response_obj = parsed.get("response", {})
            revision_id = response_obj.get("revisionId", "unknown")
            is_published = response_obj.get("isPublished")
            print(
                f"Successfully published {place_file.name} via Assets API -> "
                f"revision {revision_id} (isPublished={is_published})"
            )
            print(f"Play URL: https://www.roblox.com/games/{place_id}")
            return 0, 200, ""

        if attempt < 30:
            time.sleep(2)

    return 1, None, f"Timed out waiting for Assets API operation to finish: {op_path}"


def publish_place(
    universe_id: str,
    place_id: str,
    place_file: Path,
    version_type: str = "Published",
    api_mode: str = "auto",
) -> int:
    api_key = get_api_key()
    if not api_key:
        print(
            "Error: Neither ROBLOX_OPEN_CLOUD_KEY nor ROBLOX_API_KEY environment variable is set.",
            file=sys.stderr,
        )
        return 1

    if not place_file.exists():
        print(f"Error: Place file not found: {place_file}", file=sys.stderr)
        return 1

    if api_mode == "legacy":
        code, status, err_body = publish_legacy(universe_id, place_id, place_file, version_type, api_key)
        if code != 0:
            prefix = f"HTTP {status} publishing via Place Publishing API" if status else "Error publishing via Place Publishing API"
            print(f"{prefix}: {err_body}", file=sys.stderr)
        return code

    if api_mode == "assets":
        code, status, err_body = publish_assets_api(place_id, place_file, version_type, api_key)
        if code != 0:
            prefix = f"HTTP {status} publishing via Assets API" if status else "Error publishing via Assets API"
            print(f"{prefix}: {err_body}", file=sys.stderr)
        return code

    code, status, err_body = publish_legacy(universe_id, place_id, place_file, version_type, api_key)
    if code == 0:
        return 0

    if status == 401:
        print(f"HTTP {status} publishing to Roblox Open Cloud: {err_body}", file=sys.stderr)
        return 1

    if status in ASSETS_FALLBACK_STATUSES:
        print(
            f"Note: Legacy Place Publishing API returned HTTP {status}; falling back to Assets API v1...",
            file=sys.stderr,
        )
        code2, status2, err_body2 = publish_assets_api(place_id, place_file, version_type, api_key)
        if code2 != 0:
            prefix = f"HTTP {status2} publishing via Assets API" if status2 else "Error publishing via Assets API"
            print(f"{prefix}: {err_body2}", file=sys.stderr)
        return code2

    prefix = f"HTTP {status} publishing to Roblox Open Cloud" if status else "Error publishing to Roblox Open Cloud"
    print(f"{prefix}: {err_body}", file=sys.stderr)
    return 1


def main() -> int:
    parser = argparse.ArgumentParser(description="Publish SolsticeFjord.rbxlx via Roblox Open Cloud.")
    parser.add_argument("--universe-id", required=True, help="Roblox Universe ID (Experience ID)")
    parser.add_argument("--place-id", required=True, help="Roblox Place ID")
    parser.add_argument("--file", default=str(DEFAULT_PLACE_FILE), help="Path to .rbxlx or .rbxl file")
    parser.add_argument("--version-type", default="Published", choices=["Published", "Saved"], help="Publish live or save draft")
    parser.add_argument(
        "--api",
        default="auto",
        choices=["auto", "legacy", "assets"],
        help="Open Cloud API endpoint strategy (default: auto)",
    )
    args = parser.parse_args()

    return publish_place(args.universe_id, args.place_id, Path(args.file), args.version_type, args.api)


if __name__ == "__main__":
    sys.exit(main())
