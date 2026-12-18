"""A Codex statusline provider using newline-delimited MCP over stdio."""

import json
import math
import subprocess
import sys
import time


URI = "ui://codex-countdown/footer"
TOOL = {
    "name": "statusline",
    "title": "Quota countdown",
    "description": "Show quota reset countdowns and thread usage in the Codex footer.",
    "inputSchema": {"type": "object", "properties": {}},
    "_meta": {
        "openai/ui": {"entrypoints": [{"type": "statusline", "resourceUri": URI}]}
    },
}


def countdown(seconds):
    if seconds <= 0:
        return "0m"
    if seconds < 60:
        return "<1m"
    hours, minutes = divmod(math.ceil(seconds / 60), 60)
    if hours >= 24:
        days, hours = divmod(hours, 24)
        return f"{days}d{hours}h"
    return f"{hours}h{minutes:02d}m" if hours else f"{minutes}m"


def limits(snapshots, now):
    # Skip additional limits for individual models or tools.
    snapshot = next((s for s in snapshots if s.get("limit_id") == "codex"), None)
    if not snapshot:
        if len(snapshots) != 1:
            return
        snapshot = snapshots[0]
    for key, duration in (("primary_limit", 300), ("secondary_limit", 10080)):
        window = snapshot.get(key)
        if not window:
            continue
        minutes = window.get("window_minutes") or duration
        if minutes not in (300, 10080):
            continue
        label = "5h" if minutes == 300 else "weekly"
        remaining = max(0, 100 - window["used_percent"])
        reset = window.get("resets_at")
        suffix = f" ({countdown(reset - now)})" if reset is not None else ""
        yield f"{label} {remaining:.0f}% left{suffix}"


# The snapshot supplies the working directory but no branch name.
_branch_cache = (None, 0, "")


def branch(cwd):
    global _branch_cache
    if not cwd:
        return ""
    last_cwd, expires, name = _branch_cache
    if cwd != last_cwd or time.monotonic() >= expires:
        try:
            result = subprocess.run(
                ["git", "symbolic-ref", "--quiet", "--short", "HEAD"],
                cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                timeout=0.5, text=True, errors="replace",
            )
            name = result.stdout.strip()
        except (OSError, subprocess.TimeoutExpired):
            name = ""
        _branch_cache = (cwd, time.monotonic() + 5, name)
    return name


def render(state):
    thread = state.get("thread", {})
    model = thread.get("model", {})
    context = thread.get("usage", {}).get("context", {})
    children = []

    def add(color, text):
        parts = [text]
        if children:
            parts.insert(0, {"type": "text", "props": {"color": "accent", "weight": "bold"},
                             "children": ["· "]})
        props = {"color": color, "preserveWhitespace": True}
        children.append({"type": "text", "props": props, "children": parts})

    name = model.get("display_name") or "Codex"
    effort = model.get("reasoning_level")
    add("status-model", f"{name} {effort}" if effort else name)
    if (used := context.get("used_percentage")) is not None:
        add("status-usage", f"ctx {used:.0f}%")
    for quota in limits(state.get("account", {}).get("rate_limits", []), time.time()):
        add("status-limit", quota)
    if (tokens := context.get("used_tokens")) is not None:
        count = f"{tokens / 1000:.1f}k" if tokens >= 1000 else str(tokens)
        add("status-usage", f"{count} tokens")
    if git_branch := branch(thread.get("workspace", {}).get("cwd")):
        add("status-branch", git_branch)

    return {
        "type": "row",
        "props": {"gap": 1, "rowGap": 0, "wrap": "wrap"},
        "children": children,
    }


def respond(method, params):
    if method == "initialize":
        return {
            "protocolVersion": "2025-06-18",
            "capabilities": {"tools": {}, "resources": {}},
            "serverInfo": {"name": "codex-countdown", "version": "1.0"},
        }
    if method == "ping":
        return {}
    if method == "tools/list":
        return {"tools": [TOOL]}
    if method == "tools/call":
        if params.get("name") != TOOL["name"]:
            raise ValueError("Unknown tool name")
        return {
            "content": [{"type": "text", "text": f"The statusline resource is {URI}."}]
        }
    if method == "resources/list":
        return {
            "resources": [
                {"name": "footer", "uri": URI, "mimeType": "application/json"}
            ]
        }
    if method == "resources/templates/list":
        return {"resourceTemplates": []}
    if method == "resources/read":
        if params.get("uri") != URI:
            raise ValueError("Unknown resource URI")
        state = params.get("_meta", {}).get("com.openai/codex-statusline-state", {})
        return {
            "contents": [
                {
                    "uri": URI,
                    "mimeType": "application/json",
                    "text": json.dumps(render(state), ensure_ascii=False),
                }
            ]
        }
    raise KeyError(method)


def main():
    for line in sys.stdin.buffer:
        reply = {"jsonrpc": "2.0", "id": None}
        try:
            request = json.loads(line)
            if not isinstance(request, dict) or not isinstance(
                request.get("method"), str
            ):
                reply["error"] = {"code": -32600, "message": "Invalid request"}
            elif "id" not in request:
                continue
            else:
                reply["id"] = request["id"]
                reply["result"] = respond(request["method"], request.get("params", {}))
        except json.JSONDecodeError:
            reply["error"] = {"code": -32700, "message": "Parse error"}
        except KeyError:
            reply["error"] = {"code": -32601, "message": "Method not found"}
        except (TypeError, ValueError, AttributeError):
            reply["error"] = {"code": -32602, "message": "Invalid parameters"}
        print(json.dumps(reply), flush=True)


if __name__ == "__main__":
    main()
