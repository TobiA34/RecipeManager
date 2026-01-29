# Scripts

Command-line tools for Recipe Manager.

## scrape_recipe_url.py

Scrapes a recipe URL the same way the app does: fetches HTML, extracts **og:description**, **og:title**, **og:image**, and **JSON-LD Recipe** (structured ingredients and steps). Use this to see what the app would scrape from a given URL.

**Requirements:** Python 3.10+ (for `str | None` type hints; use `Optional[str]` on older Python if needed), network access.

**Usage:**

```bash
python Scripts/scrape_recipe_url.py "https://example.com/recipe"
python Scripts/scrape_recipe_url.py https://www.allrecipes.com/recipe/12345/
```

**Output:** JSON with `url`, `og:description`, `og:title`, `og:image`, and `scraped_recipe` (title, ingredients, steps when the page has JSON-LD Recipe schema), or `scraped_recipe: null` when no structured recipe is found.

If you see an SSL error, fix your Python certs (e.g. macOS: run the "Install Certificates.command" in your Python folder, or use `pip install certifi` and set `SSL_CERT_FILE`).

---

## parse_recipe_text.py

Parses free-form recipe text (e.g. from a video caption or pasted note) into structured **title**, **ingredients**, and **steps**. Uses the same heuristics as the app (`RecipeManager/Models.swift`) so output stays consistent.

**Requirements:** Python 3.6+

**Usage:**

```bash
# From stdin
echo "Chocolate Cake\nIngredients:\n2 cups flour\n...\nInstructions:\nMix dry ingredients\n..." | python parse_recipe_text.py

# From a file
python parse_recipe_text.py recipe.txt

# macOS: paste from clipboard
pbpaste | python parse_recipe_text.py
```

**Output:** JSON with `title`, `ingredients`, and `steps`:

```json
{
  "title": "Chocolate Cake",
  "ingredients": ["2 cups flour", "1 cup sugar", "..."],
  "steps": ["Mix dry ingredients.", "Add wet ingredients.", "..."]
}
```

Use this script to test parsing, batch-convert text files, or pipe into other tools.
