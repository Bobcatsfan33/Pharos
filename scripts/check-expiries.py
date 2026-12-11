#!/usr/bin/env python3
"""Report every dated attestation in this repository and how long it has left.

Expiries here are human attestations: the enterprise readiness assessment and every accepted
risk in the threat model that carries a next-look date. They are deliberately not renewable by
automation, so the only useful thing a machine can do is notice early and name the owner. An
accepted risk in this repository carried a next-look date that had already passed when it was
written, and nothing noticed, which is the failure this script exists to prevent.

Exit codes:
  0  nothing expires within the warning window
  2  at least one item expires within the window, or has already expired

Printing is stable and sorted by urgency so the output can go straight into an issue body.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from dataclasses import dataclass
from datetime import date, datetime
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent


@dataclass(frozen=True)
class Item:
    """One dated attestation."""

    name: str
    expires: date
    source: str
    owner: str
    renewal: str

    def days_left(self, today: date) -> int:
        return (self.expires - today).days


def _parse(value: str) -> date:
    return datetime.strptime(value.strip(), "%Y-%m-%d").date()


def readiness_items() -> list[Item]:
    path = REPO_ROOT / "docs" / "internal" / "enterprise-readiness.json"
    if not path.is_file():
        return []
    doc = json.loads(path.read_text())
    assessment = doc.get("assessment") or {}
    review_by = assessment.get("reviewBy")
    if not review_by:
        return []
    return [
        Item(
            name="enterprise readiness evidence",
            expires=_parse(review_by),
            source="docs/internal/enterprise-readiness.json (assessment.reviewBy)",
            owner="Bobcatsfan33",
            renewal="re-review the evidence and set a new asOf and reviewBy; a human judgement, never automated",
        )
    ]


def threat_model_items() -> list[Item]:
    """Accepted risks carry a prose next-look date: `next look **YYYY-MM-DD**`."""
    path = REPO_ROOT / "docs" / "security" / "THREAT_MODEL.md"
    if not path.is_file():
        return []
    items: list[Item] = []
    pattern = re.compile(r"next look \*\*(\d{4}-\d{2}-\d{2})\*\*")
    for number, line in enumerate(path.read_text().splitlines(), start=1):
        found = pattern.search(line)
        if not found:
            continue
        issue = re.search(r"issues/(\d+)", line)
        label = f"accepted risk {'#' + issue.group(1) if issue else f'at line {number}'}"
        items.append(
            Item(
                name=label,
                expires=_parse(found.group(1)),
                source=f"docs/security/THREAT_MODEL.md:{number}",
                owner="Bobcatsfan33",
                renewal="re-assess the risk: retire the row if the condition has cleared, or record a fresh judgement and next-look date",
            )
        )
    return items


def collect() -> list[Item]:
    return readiness_items() + threat_model_items()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--warn-days", type=int, default=14)
    parser.add_argument("--today", type=_parse, default=date.today())
    args = parser.parse_args()

    items = sorted(collect(), key=lambda i: i.expires)
    if not items:
        print("no dated attestations found — check this script still knows where they live")
        return 2

    due = [i for i in items if i.days_left(args.today) <= args.warn_days]
    print(f"| item | expires | days left | owner | source |")
    print(f"|---|---|---|---|---|")
    for item in items:
        left = item.days_left(args.today)
        state = f"**{left}**" if left <= args.warn_days else str(left)
        print(f"| {item.name} | {item.expires} | {state} | @{item.owner} | `{item.source}` |")

    if not due:
        print(f"\nNothing expires within {args.warn_days} days.")
        return 0

    print(f"\n### Needs a person, within {args.warn_days} days\n")
    for item in due:
        left = item.days_left(args.today)
        when = "expired" if left < 0 else "expires"
        print(f"- **{item.name}** {when} {item.expires} ({abs(left)} days {'ago' if left < 0 else 'away'}).")
        print(f"  Owner @{item.owner}. {item.renewal}")
    return 2


if __name__ == "__main__":
    sys.exit(main())
