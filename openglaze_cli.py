#!/usr/bin/env python3
"""OpenGlaze command-line interface."""

from __future__ import annotations

import argparse
import json
import sys
from typing import Any, NoReturn

from core.chemistry.batch import calculate_batch
from core.chemistry.substitutions import suggest_substitutions
from core.chemistry.cones import parse_cone
from core.chemistry.umf import calculate_umf
from core.errors import retry_message


def _print_json(payload: dict[str, Any]) -> None:
    print(json.dumps(payload, indent=2, sort_keys=True))


def _print_json_result(payload: dict[str, Any]) -> None:
    """Print a result payload and exit non-zero when the calculation failed."""
    _print_json(payload)
    if payload.get("success") is False:
        sys.exit(1)


def _split_materials(entries: list[str] | None) -> list[str] | None:
    """Flatten repeatable --materials values; comma-separated lists allowed."""
    if not entries:
        return None
    names = [part.strip() for entry in entries for part in entry.split(",")]
    return [name for name in names if name] or None


def _parse_cone(value: Any) -> str:
    """The canonical spelling of a cone ("04", "6", "5.5"); ValueError when not a cone."""
    cone = parse_cone(value)
    if cone is None:
        raise ValueError(f"Invalid cone: {value}")
    return cone.text


def _project_brief() -> dict[str, Any]:
    return {
        "name": "OpenGlaze",
        "summary": (
            "Open-source ceramic glaze calculator, UMF analyzer, CTE estimator, recipe manager, and self-hosted "
            "studio tool."
        ),
        "surfaces": {
            "web": "python server.py",
            "cli": "python -m openglaze_cli",
            "mcp": "python -m openglaze_mcp",
            "skill": "skills/openglaze/SKILL.md",
        },
        "core_workflows": [
            "calculate UMF and oxide ratios from glaze recipes",
            "estimate thermal expansion and surface character",
            "scale recipes into practical test batches",
            "suggest substitutions for unavailable materials",
        ],
        "guardrail": (
            "Computational glaze analysis guides test tiles; it does not replace real firings or food-safety "
            "validation."
        ),
    }


def _fail(message: str, code: str, **context: Any) -> NoReturn:
    """Print an actionable error with a concrete retry invocation and exit."""
    print(f"error: {retry_message(message, code, **context)}", file=sys.stderr)
    raise SystemExit(2)


def _run(args: argparse.Namespace) -> dict[str, Any]:
    """Execute a chemistry command; edges raise ValueError for bad input."""
    if args.command == "umf":
        try:
            cone = _parse_cone(args.cone)
        except ValueError:
            _fail(
                f"Invalid cone {args.cone!r}. Use an integer or a zero-padded string like '04'.",
                "invalid_cone",
                recipe=args.recipe,
            )
        return calculate_umf(args.recipe, cone=cone).to_dict()
    if args.command == "batch":
        return calculate_batch(args.recipe, args.size, args.unit)
    return suggest_substitutions(
        args.recipe, materials=_split_materials(args.materials)
    ).to_dict()


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(
        description="OpenGlaze CLI for ceramic glaze analysis."
    )
    subparsers = parser.add_subparsers(dest="command", required=True)

    subparsers.add_parser("brief", help="Print a project and agent-surface brief.")

    umf = subparsers.add_parser("umf", help="Calculate UMF and CTE for a recipe.")
    umf.add_argument(
        "--recipe",
        required=True,
        help="Recipe string, e.g. 'Custer Feldspar 45, Silica 25, Whiting 18, EPK 12'.",
    )
    umf.add_argument(
        "--cone",
        default="10",
        help=(
            "Firing cone: 6, 10, '04' (leading zero = low fire), 'Cone 6', 5.5. "
            "Defaults to 10."
        ),
    )

    batch = subparsers.add_parser("batch", help="Scale a recipe to a test batch.")
    batch.add_argument("--recipe", required=True, help="Recipe string to scale.")
    batch.add_argument("--size", type=float, required=True, help="Target batch size.")
    batch.add_argument(
        "--unit", default="grams", help="grams or pounds. Defaults to grams."
    )

    substitutions = subparsers.add_parser(
        "substitutions", help="Suggest material substitutions for a recipe."
    )
    substitutions.add_argument(
        "--recipe", required=True, help="Recipe string to analyze."
    )
    substitutions.add_argument(
        "--materials",
        action="append",
        help="Known material to request alternatives for. Repeatable or comma-separated.",
    )

    args = parser.parse_args(argv)

    if args.command == "brief":
        _print_json(_project_brief())
        return

    payload = _run(args)
    _print_json(payload)
    if payload.get("error"):
        _fail(payload["error"], "unparseable_recipe")


if __name__ == "__main__":
    main()
