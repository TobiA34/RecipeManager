#!/usr/bin/env python3
"""
Scrape a recipe URL: fetch HTML, extract og:meta and JSON-LD Recipe schema,
and print the scraped recipe (same logic as Recipe Manager app).

Usage:
  python scrape_recipe_url.py "https://example.com/recipe"
  python scrape_recipe_url.py https://www.allrecipes.com/recipe/12345/

Output: JSON with title, ingredients, steps, og:description, og:title, og:image (URL).
Use this to verify what the app would scrape from a given URL.
"""

import json
import re
import sys
import urllib.request
from html import unescape
from urllib.parse import urljoin

USER_AGENT = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"


def fetch_html(url: str) -> str | None:
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT, "Accept-Language": "en-US,en;q=0.9"})
    try:
        with urllib.request.urlopen(req, timeout=15) as resp:
            return resp.read().decode("utf-8", errors="replace")
    except Exception as e:
        print(json.dumps({"error": str(e)}), file=sys.stderr)
        return None


def extract_meta_content(html: str, property_name: str) -> str | None:
    patterns = [
        rf'<meta[^>]+property=["\']{re.escape(property_name)}["\'][^>]+content=["\']([^"\']*)["\']',
        rf'<meta[^>]+content=["\']([^"\']*)["\'][^>]+property=["\']{re.escape(property_name)}["\']',
        rf'<meta[^>]+name=["\']{re.escape(property_name)}["\'][^>]+content=["\']([^"\']*)["\']',
        rf'<meta[^>]+content=["\']([^"\']*)["\'][^>]+name=["\']{re.escape(property_name)}["\']',
    ]
    for pat in patterns:
        m = re.search(pat, html, re.IGNORECASE | re.DOTALL)
        if m:
            s = m.group(1).replace("&amp;", "&").replace("&quot;", '"').strip()
            return unescape(s) if s else None
    return None


def extract_og(html: str) -> dict:
    return {
        "og:description": extract_meta_content(html, "og:description") or extract_meta_content(html, "twitter:description"),
        "og:title": extract_meta_content(html, "og:title") or extract_meta_content(html, "twitter:title"),
        "og:image": extract_meta_content(html, "og:image") or extract_meta_content(html, "twitter:image"),
    }


def parse_jsonld_recipe(html: str) -> dict | None:
    pattern = r'<script[^>]*type\s*=\s*["\']application/ld\+json["\'][^>]*>([\s\S]*?)</script>'
    for m in re.finditer(pattern, html, re.IGNORECASE):
        blob = m.group(1).strip()
        try:
            data = json.loads(blob)
        except json.JSONDecodeError:
            continue
        for item in ([data] if isinstance(data, dict) else (data if isinstance(data, list) else [])):
            if not isinstance(item, dict):
                continue
            atype = item.get("@type")
            if isinstance(atype, str) and "recipe" in atype.lower():
                pass
            elif isinstance(atype, list) and any("recipe" in str(t).lower() for t in atype):
                pass
            else:
                continue
            name = item.get("name")
            ingredients = item.get("recipeIngredient")
            if isinstance(ingredients, str):
                ingredients = [ingredients]
            if not isinstance(ingredients, list):
                ingredients = []
            instructions = item.get("recipeInstructions")
            steps = []
            if isinstance(instructions, list):
                for inst in instructions:
                    if isinstance(inst, dict) and "text" in inst:
                        steps.append(inst["text"].strip())
                    elif isinstance(inst, str):
                        steps.append(inst.strip())
            elif isinstance(instructions, str):
                steps = [s.strip() for s in instructions.splitlines() if s.strip()]
            if ingredients or steps:
                return {
                    "title": name.strip() if isinstance(name, str) and name else None,
                    "ingredients": [str(i).strip() for i in ingredients if i],
                    "steps": steps,
                }
    return None


def main() -> None:
    if len(sys.argv) < 2:
        print("Usage: python scrape_recipe_url.py <url>", file=sys.stderr)
        sys.exit(1)
    url = sys.argv[1].strip()
    if not url.startswith("http"):
        url = "https://" + url

    html = fetch_html(url)
    if not html:
        sys.exit(1)

    og = extract_og(html)
    recipe = parse_jsonld_recipe(html)

    out = {
        "url": url,
        "og:description": og["og:description"],
        "og:title": og["og:title"],
        "og:image": og["og:image"],
    }
    if recipe:
        out["scraped_recipe"] = recipe
    else:
        out["scraped_recipe"] = None

    print(json.dumps(out, indent=2))


if __name__ == "__main__":
    main()
