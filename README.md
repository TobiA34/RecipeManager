## Recipe Manager / RecipeSnap-style App

This SwiftUI app lets you quickly save recipes from social media or the web, similar to the **Recipe Manager – RecipeSnap** app. The idea is:

- **Share from any app** (Instagram, TikTok, YouTube, Safari, Pinterest, etc.) into this app.
- **Auto-tag the source** (Instagram / TikTok / Web…) and store the shared URL and text.
- **Open the app** to organize, edit, and cook from your saved recipes.
- **Unique twist**: a full-screen **Cook Mode** that walks through your steps with large text and per-step timers.

### Share extension setup (required for “Save to Recipe Manager” to work)

1. **App Groups (required)**  
   - Open the project in Xcode.  
   - Select the **RecipeManager** target → **Signing & Capabilities** → **+ Capability** → **App Groups**.  
   - Add the group: **`group.com.tobiadegoroye.recipemanager`** (or create it and note the exact id).  
   - Select the **TriplyWidgetExtension** target → **Signing & Capabilities** → **+ Capability** → **App Groups**.  
   - Enable the **same** group: **`group.com.tobiadegoroye.recipemanager`**.  
   Without this, the share extension cannot pass the recipe URL/text to the app.

2. **URL scheme (required for share sheet to open the app)**  
   - Select the **RecipeManager** target → **Info** tab (or **Build Settings** → search “Info.plist”).  
   - Under **URL Types**, click **+** and set:  
     - **Identifier:** e.g. `Recipe Manager Import`  
     - **URL Schemes:** `recipemanager`  
     - **Role:** Editor  
   Without this, tapping Save in the share sheet won’t open the app (you can still open the app manually and it will import the pending recipe).

3. **Test**  
   Build and run on a device. Share a link from Safari or TikTok → choose **Recipe Manager** → tap **Save**. The app should open and the recipe should appear in the list. If the app doesn’t open automatically, open Recipe Manager manually; it will still import the pending recipe when it becomes active.

### How to wire up the Share Extension

The codebase already has a helper on `RecipeStore`:

- `RecipeStore.importSharedRecipe(titleHint:url:text:sourceBundleID:)`
  - Figures out the `sourceType` (Instagram, TikTok, YouTube, Pinterest, Web, etc.).
  - Builds a `Recipe` from the title/url/text.
  - Saves it into the same JSON store as the main app.

To connect this like Apple Shortcuts / Share Sheet:

1. **Add a Share Extension Target**
   - In Xcode: **File → New → Target… → iOS → Share Extension**.
   - Name it something like `RecipeKeeperShareExtension`.
   - Make sure it is added to the same project as the main app.

2. **Use an App Group for shared storage**
   - Go to the **main app target → Signing & Capabilities**.
   - Add **App Groups**, create something like `group.com.yourname.recipekeeper`.
   - Enable the SAME app group on the **Share Extension target**.
   - Update `RecipeStore.storageURL()` to use the shared container instead of `.documentDirectory` (example is commented in the source).

3. **In the Share Extension’s view/controller**
   - Read the incoming `NSExtensionItem`:
     - Grab the shared `URL` if present.
     - Grab any shared text / caption.
     - Optionally derive a title hint from the page title or first line of text.
   - Call into `RecipeStore` (or a light-weight wrapper that writes to the shared JSON file in the app-group container) using:

     ```swift
     RecipeStore.shared.importSharedRecipe(
         titleHint: title,
         url: url,
         text: text,
         sourceBundleID: sourceBundleID
     )
     ```

   - When the user taps **Post/Save** in the share sheet, dismiss the extension.

4. **Test from a social app / Safari**
   - Build & run the app once.
   - In Safari or a social app, open **Share → More…** and enable your extension.
   - Share a recipe link; you should see it appear in the main app’s list the next time you open it.

### Main Features in the App

- **Recipe list**
  - Shows all saved recipes, newest first.
  - Icon + label based on `sourceType` (Manual, Web, Instagram, TikTok, YouTube, Pinterest, Other).

- **Detail view**
  - Title, source info, ingredients, steps, notes.
  - Link back to the original post or website.
  - Actions: **Edit** and **Start Cook Mode**.

- **Edit / Create**
  - Add or edit:
    - Title
    - Source type & URL
    - Ingredients (quick add list)
    - Steps (with optional per-step duration in minutes)
    - Free-form notes

- **Cook Mode (unique twist)**
  - Full-screen, distraction-free UI.
  - Large text step cards.
  - Per-step suggested timer (based on `estimatedMinutes`).
  - Start / pause / reset countdown per step.
  - Next / Back navigation and step counter.

This gives you a working clone of the core idea of RecipeSnap, plus a differentiated **Cook Mode** experience. From here you can polish the UI, add iCloud sync, tags, images, or AI-based ingredient extraction if you want to go further.

### Scripts

The **Scripts/** folder contains command-line tools:

- **parse_recipe_text.py** — Parses free-form recipe text (e.g. from a caption or pasted note) into structured JSON (`title`, `ingredients`, `steps`). Same heuristics as the app. Use from stdin, a file, or pipe (e.g. `pbpaste | python Scripts/parse_recipe_text.py`). See [Scripts/README.md](Scripts/README.md).

