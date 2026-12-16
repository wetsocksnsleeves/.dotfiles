#!/bin/bash

# @raycast.schemaVersion 1
# @raycast.title Record Screen + Webcam
# @raycast.mode silent
# @raycast.packageName OBS
# @raycast.icon 🎬
# @raycast.description Toggle separate OBS recordings of Screen and Webcam to ~/Videos/OBS. Run again to stop

read -r -d '' client <<'PY'
import base64, hashlib, json, sys
from pathlib import Path

from websockets.sync.client import connect

SOURCES = ["Screen", "Webcam"]
FILTER = "Source Record"
RECORD_MODE_ALWAYS = 1

config = json.loads((Path.home() / ".config/obs-studio/plugin_config/obs-websocket/config.json").read_text())
url = f"ws://127.0.0.1:{config['server_port']}"


def sha(b):
    return base64.b64encode(hashlib.sha256(b).digest()).decode()


def request(ws, request_type, data, rid=[0]):
    rid[0] += 1
    ws.send(json.dumps({"op": 6, "d": {"requestType": request_type, "requestId": str(rid[0]), "requestData": data}}))
    while True:
        msg = json.loads(ws.recv())
        if msg["op"] == 7 and msg["d"]["requestId"] == str(rid[0]):
            status = msg["d"]["requestStatus"]
            if not status["result"]:
                sys.exit(f"OBS: {request_type} failed: {status.get('comment', status['code'])}")
            return msg["d"].get("responseData", {})


try:
    ws = connect(url, subprotocols=["obswebsocket.json"], open_timeout=2)
except OSError:
    sys.exit("OBS is not running")

with ws:
    hello = json.loads(ws.recv())["d"]
    identify = {"rpcVersion": 1}
    if "authentication" in hello:
        auth = hello["authentication"]
        secret = sha((config["server_password"] + auth["salt"]).encode())
        identify["authentication"] = sha((secret + auth["challenge"]).encode())
    ws.send(json.dumps({"op": 1, "d": identify}))
    if json.loads(ws.recv())["op"] != 2:
        sys.exit("OBS websocket authentication failed")

    state = request(ws, "GetSourceFilter", {"sourceName": SOURCES[0], "filterName": FILTER})
    recording = state["filterSettings"].get("record_mode") == RECORD_MODE_ALWAYS
    action = "record_stop" if recording else "record_start"
    for source in SOURCES:
        response = request(ws, "CallVendorRequest", {
            "vendorName": "source-record", "requestType": action, "requestData": {"source": source},
        })
        if response.get("responseData", {}).get("success") is False:
            sys.exit(f"OBS: {action} failed for {source}: {response['responseData'].get('error')}")
    print("Stopped recording screen + webcam" if recording else "Recording screen + webcam")
PY

python3 -I -c "$client"
