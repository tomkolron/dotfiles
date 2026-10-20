#!/usr/bin/python3
"""Status of the nexora GitLab pipelines that run on this machine's runner.

Prints one JSON object for Panel.qml: the active pipelines with their jobs,
the most recent finished pipeline, and the runner's status. Sends one
desktop notification per pipeline when it finishes (passed, failed or
canceled), never per job.

Uses `glab api`, so it runs as the account `glab auth login` set up.
Pass --force to skip the idle cache (the panel does when it opens).
"""

import json
import os
import subprocess
import sys
import time
from pathlib import Path

PROJECT = "Tomkolron%2Fnexora"
RUNNER_ID = 57562455
# The panel runs this every 10 s. While nothing is running, only ask GitLab
# every IDLE_EVERY seconds and repeat the last answer in between.
IDLE_EVERY = 30

ACTIVE = {"created", "waiting_for_resource", "preparing", "pending", "running"}
FINISHED = {"success", "failed", "canceled"}
# Jobs that don't count towards progress: they never run unless clicked.
UNCOUNTED = {"manual", "skipped", "scheduled"}

STATE = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state")) / "gitlab-ci-widget.json"


def api(path):
    out = subprocess.run(
        ["timeout", "8", "glab", "api", path],
        capture_output=True, text=True, check=True,
    ).stdout
    return json.loads(out)


def load_state():
    try:
        return json.loads(STATE.read_text())
    except (OSError, ValueError):
        return None


def save_state(state):
    STATE.parent.mkdir(parents=True, exist_ok=True)
    tmp = STATE.with_suffix(".tmp")
    tmp.write_text(json.dumps(state))
    tmp.replace(STATE)


def ref_label(pipeline):
    ref = pipeline["ref"]
    if ref.startswith("refs/merge-requests/"):
        return "MR !" + ref.split("/")[2]
    return ref


def describe(pipeline):
    jobs = api(f"projects/{PROJECT}/pipelines/{pipeline['id']}/jobs?per_page=100")
    jobs.sort(key=lambda j: j["id"])
    counted = [j for j in jobs if j["status"] not in UNCOUNTED]
    return {
        "id": pipeline["id"],
        "iid": pipeline["iid"],
        "ref": ref_label(pipeline),
        "status": pipeline["status"],
        "url": pipeline["web_url"],
        "updated_at": pipeline["updated_at"],
        "commit": jobs[0]["commit"]["title"] if jobs else "",
        "done": sum(j["status"] in FINISHED for j in counted),
        "total": len(counted),
        "jobs": [
            {
                "name": j["name"],
                "stage": j["stage"],
                "status": j["status"],
                "started_at": j["started_at"],
                "duration": j["duration"],
                "url": j["web_url"],
                "allow_failure": j["allow_failure"],
            }
            for j in jobs
        ],
    }


def notify(p):
    title, urgency = {
        "success": (f"Pipeline passed: {p['ref']}", "normal"),
        "failed": (f"Pipeline failed: {p['ref']}", "critical"),
        "canceled": (f"Pipeline canceled: {p['ref']}", "low"),
    }[p["status"]]
    body = f"#{p['iid']} · {p['commit']}"
    failed = [j["name"] for j in p["jobs"] if j["status"] == "failed" and not j["allow_failure"]]
    if failed:
        body += "\nFailed: " + ", ".join(failed)

    # Wait for the "Open" click in the background so the panel isn't blocked.
    script = (
        'a=$(notify-send -a "GitLab CI" -u "$1" -A open=Open "$2" "$3"); '
        '[ "$a" = open ] && xdg-open "$4"'
    )
    subprocess.Popen(
        ["sh", "-c", script, "sh", urgency, title, body, p["url"]],
        stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL, start_new_session=True,
    )


def main():
    force = "--force" in sys.argv
    state = load_state()
    now = time.time()
    if (not force and state and "output" in state and not state["active"]
            and now - state["checked"] < IDLE_EVERY):
        print(state["output"])
        return

    try:
        pipelines = api(f"projects/{PROJECT}/pipelines?per_page=20")
        was_active = set(state["active"]) if state else set()
        active = [describe(p) for p in pipelines if p["status"] in ACTIVE]

        # The first run only records what's active, so nothing old notifies.
        if state is not None:
            for p in pipelines:
                if str(p["id"]) in was_active and p["status"] in FINISHED:
                    notify(describe(p))

        # Every pipeline that's been active since the runner was last idle, so
        # the bar can count how many of a burst of MR pipelines are finished.
        batch = sorted(set(state.get("batch", []) if state and was_active else [])
                       | {str(p["id"]) for p in active}) if active else []

        finished = next((p for p in pipelines if p["status"] in FINISHED), None)
        runner = api(f"runners/{RUNNER_ID}")
    except (subprocess.CalledProcessError, ValueError, KeyError):
        # Offline or glab not logged in: keep showing the last answer.
        cached = json.loads(state["output"]) if state and "output" in state else {}
        cached["error"] = "Can't reach GitLab"
        print(json.dumps(cached))
        return

    output = json.dumps({
        "checked": now,
        "runner": {"status": runner["status"]},
        "active": active,
        "batch": {"done": len(batch) - len(active), "total": len(batch)},
        "last": describe(finished) if finished else None,
    })
    save_state({"checked": now, "active": [str(p["id"]) for p in active],
                "batch": batch, "output": output})
    print(output)


if __name__ == "__main__":
    sys.exit(main())
