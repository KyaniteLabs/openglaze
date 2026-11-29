"""Tests for OpenGlaze CLI, MCP, and public skill surfaces."""

from pathlib import Path

import pytest

from core.chemistry.umf import get_limit_formulas
from openglaze_mcp import handle_message, handle_tool_call

ROOT = Path(__file__).resolve().parents[1]

# The card's recipe: glossy at cone 04, satin at cone 6.
NEPHELINE = "Nepheline Syenite 40, Silica 10, Whiting 20, Kaolin 30"


def test_mcp_analyzes_glaze_recipe():
    result = handle_tool_call(
        "analyze_glaze_recipe",
        {"recipe": "Custer Feldspar 45, Silica 25, Whiting 18, EPK 12", "cone": 10},
    )

    assert result["success"] is True
    assert result["thermal_expansion"] is not None


def test_mcp_lists_tools():
    response = handle_message({"jsonrpc": "2.0", "id": 1, "method": "tools/list"})

    assert response is not None
    assert any(
        tool["name"] == "scale_glaze_batch" for tool in response["result"]["tools"]
    )


def test_public_skill_exists():
    skill = ROOT / "skills" / "openglaze" / "SKILL.md"

    assert skill.exists()
    assert "python -m openglaze_mcp" in skill.read_text()


def test_agent_surfaces_preserve_low_fire_cone_values():
    result = handle_tool_call(
        "analyze_glaze_recipe",
        {"recipe": "Ferro Frit 3124 40, Silica 20, EPK 20, Whiting 20", "cone": "04"},
    )

    assert result["cone"] == "04"
    assert get_limit_formulas("04") != get_limit_formulas(4)


def _advertised_cone_schema():
    """The cone schema exactly as the server advertises it on `tools/list`."""
    response = handle_message({"jsonrpc": "2.0", "id": 1, "method": "tools/list"})
    tools = {tool["name"]: tool for tool in response["result"]["tools"]}
    return tools["analyze_glaze_recipe"]["inputSchema"]["properties"]["cone"]


def test_mcp_cone_schema_never_advertises_an_integer_type():
    """A `type` that includes "integer" lets a host rewrite "04" to 4 before the
    server sees it (measured on the Hermes path, card t_01d39805), and cone 04
    then reads as cone 4. `anyOf` of string then integer keeps the text and still
    takes an integer.
    """
    cone = _advertised_cone_schema()

    assert not (
        isinstance(cone.get("type"), list) and "integer" in cone["type"]
    ), "a type list with integer lets a host coerce '04' to 4"
    assert cone.get("type") != "integer"
    assert cone["anyOf"] == [{"type": "string"}, {"type": "integer"}]
    assert cone["default"] == 10


@pytest.mark.parametrize(
    # The server echoes every cone as its canonical text, an integer included.
    "cone, echoed, surface, source",
    [
        ("04", "04", "glossy", "cone_04"),
        ("06", "06", "glossy", "clamp:cone_04"),
        ("6", "6", "satin", "cone_6"),
        (6, "6", "satin", "cone_6"),
        (4, "4", "satin", "midpoint:cone_3+cone_5"),
        (10, "10", "satin", "cone_10"),
    ],
)
def test_mcp_cone_schema_still_takes_text_and_integers(cone, echoed, surface, source):
    result = handle_tool_call(
        "analyze_glaze_recipe", {"recipe": NEPHELINE, "cone": cone}
    )

    assert result["cone"] == echoed
    assert result["limits_source"] == source
    assert result["surface_prediction"] == surface
