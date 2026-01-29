# Fix Red App Group in Xcode

The red highlight on **App Groups** → `group.com.tobiadegoroye.recipemanager` means that identifier is not yet registered (or not synced) for your Apple Developer account. Do this:

## 1. Create the App Group in Apple Developer Portal

1. Open **[developer.apple.com](https://developer.apple.com)** and sign in.
2. Go to **Certificates, Identifiers & Profiles** → **Identifiers**.
3. Click the **+** button to add a new identifier.
4. Choose **App Groups** → Continue.
5. **Description:** e.g. `Recipe Manager`.
6. **Identifier:** use **`group.com.tobiadegoroye.recipemanager`**. (Some portal UIs ask for the suffix only—if so, enter **`com.tobiadegoroye.recipemanager`**; the full id will be `group.com.tobiadegoroye.recipemanager`.)
7. Click **Continue** → **Register**.

## 2. Refresh signing in Xcode

1. In Xcode, select the **RecipeManager** target → **Signing & Capabilities**.
2. Uncheck **Automatically manage signing**, wait a second, then check it again (so Xcode regenerates the profile).
3. Or: remove the **App Groups** capability (click the **X** on the App Groups row), then click **+ Capability** and add **App Groups** again, and check **`group.com.tobiadegoroye.recipemanager`**.

## 3. Do the same for the extension

1. Select the **TriplyWidgetExtension** target.
2. Open **Signing & Capabilities**.
3. Add **App Groups** if needed and check **`group.com.tobiadegoroye.recipemanager`** (same identifier as the main app).

After the App Group exists in your account and both targets use it, the red warning should go away and sharing between the app and the extension will work.

---

## If the share shortcut still doesn't work (app doesn't open / recipe doesn't appear)

1. **App Group must be the same in both targets**
   - Main app: **RecipeManager** → Signing & Capabilities → App Groups → **`group.com.tobiadegoroye.recipemanager`**.
   - Extension: **TriplyWidgetExtension** → Signing & Capabilities → App Groups → **exactly the same** `group.com.tobiadegoroye.recipemanager`.
   - If either shows a red warning, create the App Group in the [Apple Developer Portal](https://developer.apple.com/account/resources/identifiers/list/applicationGroup) (Identifiers → + → App Groups) with that exact ID, then refresh signing in Xcode.

2. **URL scheme must be registered for the main app**
   - Main app target must use **RecipeManager/Info.plist** (already set in the project).
   - That plist must contain **CFBundleURLTypes** with scheme **`recipemanager`** (it does). If you edited the target’s Info and removed URL Types, add back: URL scheme = `recipemanager`, Role = Editor.

3. **Test on a real device**
   - Share extension + URL opening can be unreliable in the simulator. Install on an iPhone/iPad, share a link from Safari or TikTok to Recipe Manager, tap Save. The app should open and show the new recipe.

4. **Clean build**
   - In Xcode: Product → Clean Build Folder, then build and run again. Delete the app from the device/simulator and reinstall so the extension and main app are both fresh.
