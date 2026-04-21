import json
import subprocess

def handle_request(data):
    payload = json.loads(data)
    action = payload.get("action")

    if action == "ping":
        host = payload.get("host")
        result = subprocess.call(f"ping -c 1 {host}", shell=True)
        return {"status": "ok" if result == 0 else "fail"}

    elif action == "read_file":
        path = payload.get("path")
        with open(path, "r") as f:
            return {"content": f.read()}

    elif action == "eval":
        expr = payload.get("expression")
        return {"result": eval(expr)}

    return {"error": "unknown action"}
