#!/usr/bin/env python3
"""Create a minimal, path-bound Codex workstream and kickoff checkpoint."""
import argparse
import datetime
import re
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project", type=Path)
    parser.add_argument("name")
    parser.add_argument("--owner", required=True)
    args = parser.parse_args()
    if not re.fullmatch(r"[a-z0-9]+(?:-[a-z0-9]+)*", args.name):
        parser.error("name must be lowercase kebab-case")
    if not args.owner.strip() or "\n" in args.owner or "\r" in args.owner:
        parser.error("owner must be a nonempty single line")
    project = args.project.resolve(strict=True)
    if not (project / "PROJECT.md").is_file():
        parser.error("project must contain PROJECT.md")
    day = datetime.date.today().isoformat()
    workstream = project / "workstreams" / args.name
    checkpoint = project / "docs" / "checkpoints" / f"{day}-{args.name}-kickoff.md"
    archived = project / "workstreams" / "archived" / args.name
    if workstream.exists() or archived.exists() or checkpoint.exists():
        parser.error("workstream, archived workstream, or checkpoint already exists")
    workstream.parent.mkdir(parents=True, exist_ok=True)
    checkpoint.parent.mkdir(parents=True, exist_ok=True)
    workstream.mkdir()  # Exclusive: never overwrite an existing workstream.
    (workstream / "docs").mkdir()
    brief = f"# BRIEF: {args.name}\n\nproject: {project.name}\nworkstream: {args.name}\nowner: {args.owner}\nstatus: active\ncreated: {day}\n\n## Objective\n\nTo be completed.\n\n## In scope\n\nTo be completed.\n\n## Out of scope\n\nTo be completed.\n\n## Rules\n\nTo be completed.\n"
    status = f"# STATUS: {args.name}\n\n> **Pick-up checkpoint:** ../../docs/checkpoints/{checkpoint.name}\n\nphase: kickoff\nowner: {args.owner}\nlast_updated: {day}\n\n## Next\n\nComplete and verify the kickoff checkpoint.\n"
    handoff = f"# Kickoff: {args.name}\n\nWorkstream: `{workstream}`\nOwner: {args.owner}\n\n## Goal and evidence\n\n## Locked decisions\n\n## Code map and verified revision\n\n## Open decisions\n\n## Build order\n\n## References and hazards\n\n## Pickup line\n"
    for path, content in ((workstream / "BRIEF.md", brief), (workstream / "STATUS.md", status), (workstream / "DECISIONS.md", f"# DECISIONS: {args.name}\n"), (workstream / "SESSIONS.md", f"# SESSIONS: {args.name}\n"), (checkpoint, handoff)):
        with path.open("x", encoding="utf-8") as output:
            output.write(content)
    print(f"Created {workstream}\nCheckpoint {checkpoint}\nComplete the placeholders before handoff.")


if __name__ == "__main__":
    main()
