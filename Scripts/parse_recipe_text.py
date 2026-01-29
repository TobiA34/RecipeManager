#!/usr/bin/env python3
"""
Parse free-form recipe text into structured title, ingredients, and steps.
Matches the heuristics used in RecipeManager/Models.swift so output is consistent.

Usage:
  python parse_recipe_text.py                    # read from stdin
  python parse_recipe_text.py recipe.txt         # read from file
  pbpaste | python parse_recipe_text.py           # macOS: paste from clipboard

Output: JSON with keys "title", "ingredients", "steps".
"""

import json
import sys


INGREDIENT_HEADERS = ("ingredients", "ingredient")
STEP_HEADERS = (
    "instructions", "instruction", "directions", "direction",
    "steps", "step", "method", "directions:",
)

UNITS = (
    "cup", "cups", "tbsp", "tb ", "tsp", "teaspoon", "tablespoon",
    "gram", "grams", " g ", "kg", "ml", " l ", "oz", "ounce", "ounces",
    "lb", "pound", "pinch", "clove", "cloves", "can", "cans", "package",
    "slice", "slices", "handful", "bunch", "sprig", "leaf", "piece",
)
DESCRIPTORS = ("chopped", "diced", "minced", "sliced", "grated", "optional")


def _is_ingredient_header(line: str) -> bool:
    lower = line.lower().strip()
    for h in INGREDIENT_HEADERS:
        if lower == h or lower.startswith(h + ":") or lower == h + " list":
            return True
    return False


def _is_step_header(line: str) -> bool:
    lower = line.lower().strip()
    for h in STEP_HEADERS:
        if lower == h or lower.startswith(h + ":"):
            return True
    return False


def _looks_like_step(line: str) -> bool:
    t = line.strip()
    if not t:
        return False
    if t[0].isdigit():
        return True
    if t.lower().startswith("step "):
        return True
    return False


def _looks_like_ingredient(line: str) -> bool:
    if not line.strip():
        return False
    c = line.strip()[0]
    if c in "-•*–—":
        return True
    if line[0].isdigit():
        return True
    lower = line.lower()
    for u in UNITS:
        if u in lower:
            return True
    for d in DESCRIPTORS:
        if d in lower:
            return True
    if "/" in line[:3]:
        return True
    return False


def parse_recipe_lines(lines: list[str]) -> dict:
    title = None
    ingredients = []
    steps = []
    current_section = None
    title_lines = []

    for line in lines:
        line = line.strip()
        if not line:
            continue
        lower = line.lower()

        if _is_ingredient_header(line):
            current_section = "ingredients"
            if title is None and title_lines:
                title = " ".join(title_lines).strip()
            continue
        if _is_step_header(line):
            current_section = "steps"
            if title is None and title_lines:
                title = " ".join(title_lines).strip()
            continue

        if current_section == "ingredients":
            ingredients.append(line)
        elif current_section == "steps":
            steps.append(line)
        else:
            if title is None:
                if _looks_like_ingredient(line):
                    current_section = "ingredients"
                    ingredients.append(line)
                elif _looks_like_step(line):
                    current_section = "steps"
                    steps.append(line)
                else:
                    title_lines.append(line)

    if title is None and title_lines:
        title = " ".join(title_lines).strip()
    if title is None and lines:
        title = lines[0].strip()

    # No section headers found: use heuristics on body
    if not ingredients and not steps and len(lines) > 1:
        body = lines[1:] if title else lines
        for line in body:
            line = line.strip()
            if not line:
                continue
            if _looks_like_ingredient(line):
                ingredients.append(line)
            else:
                steps.append(line)

    if not ingredients and not steps:
        steps = [ln.strip() for ln in lines if ln.strip()]

    return {
        "title": title or "New Recipe",
        "ingredients": ingredients,
        "steps": steps,
    }


def main() -> None:
    if len(sys.argv) > 1:
        path = sys.argv[1]
        try:
            with open(path, "r", encoding="utf-8") as f:
                text = f.read()
        except OSError as e:
            print(json.dumps({"error": str(e)}), file=sys.stderr)
            sys.exit(1)
    else:
        text = sys.stdin.read()

    lines = [ln.strip() for ln in text.splitlines() if ln.strip()]
    if not lines:
        print(json.dumps({"title": "New Recipe", "ingredients": [], "steps": []}))
        return

    result = parse_recipe_lines(lines)
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
