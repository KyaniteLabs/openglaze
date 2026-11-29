---
name: openglaze
description: Use OpenGlaze for ceramic glaze recipe analysis, UMF calculation, CTE estimation, batch scaling, material substitution research, and self-hosted pottery studio workflows. Trigger when an agent needs computational glaze chemistry help with real recipe strings.
---

# OpenGlaze

Use this skill when a task involves ceramic glaze recipes, UMF analysis, CTE risk, test-batch scaling, material substitutions, or OpenGlaze project work.

## Start Here

- Read `../../README.md` for setup, self-hosting, and safety framing.
- Use the CLI for direct local calculations: `python -m openglaze_cli`.
- Use the MCP server when an agent host should call glaze tools directly: `python -m openglaze_mcp`.
- Core chemistry lives under `../../core/chemistry/`.

## Workflow

1. Normalize the recipe string before analysis. Include material names and percentages.
2. Use `umf` or the `analyze_glaze_recipe` MCP tool before making chemistry claims.
3. Check `limit_warnings`, `unchecked_oxides`, `missing_materials`, `thermal_expansion`, and `surface_confidence`.
4. Read `limits_source` and `cone_note` before quoting limits: a cone without its own row (4, 06, 12) is judged against a stand-in row, named there and in each range warning ("the cone 04 range (0.15-0.4), used for cone 05").
5. Read `unchecked_oxides` before calling a glaze in range: those oxides (Li2O, SrO, PbO above 0.05) have no limits row and were not checked. Say so instead of reporting the glaze as within limits.
6. Use batch scaling only after the recipe parses successfully.
7. Treat substitutions as test-tile candidates, not one-shot replacements.

## CLI Examples

```bash
python -m openglaze_cli brief
python -m openglaze_cli umf --recipe "Custer Feldspar 45, Silica 25, Whiting 18, EPK 12" --cone 10
python -m openglaze_cli batch --recipe "Custer Feldspar 45, Silica 25, Whiting 18, EPK 12" --size 500
python -m openglaze_cli substitutions --recipe "Custer Feldspar 50, Unobtainium 25, Silica 25"
```

Spell low-fire cones with the leading zero (`--cone 04`); `--cone 4` is the mid-fire cone 4. `--cone "Cone 6"` and `--cone 5.5` also work.

## MCP Setup

```json
{
  "mcpServers": {
    "openglaze": {
      "command": "python",
      "args": ["-m", "openglaze_mcp"]
    }
  }
}
```

## Guardrails

- Do not present computed glaze fit as a substitute for fired test tiles.
- Do not make food-safety guarantees from UMF, CTE, or recipe data alone.
- When parsing fails or materials are missing, say so directly before offering alternatives.
- Do not say a glaze is within limits while `unchecked_oxides` is not empty: those oxides were not checked.
- Keep advice practical for potters: next test, expected risk, and what to observe.
