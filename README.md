# External Asset Library

This Ada Studio plugin adds a project-local gallery for Fab and Unity Asset Store listings. The same ZIP targets Windows, macOS, and iPadOS. It requires a Studio build with Studio Tools API 4 and workbench document version 2; earlier Studio releases require an update.

**Fab catalog** searches public Fab listings that offer glTF. Select a result to open its existing details panel. **Saved** returns to the saved Fab and Unity library. The gallery keeps local Files import, saved-listing search, model preview, and project import.

## Fab sign-in and downloads

Select **Sign in to Epic** on a Fab listing. Studio opens Epic's sign-in page in the system browser. After signing in, copy the alphanumeric `authorizationCode` shown by Epic into **Epic authorization code**, then select **Complete sign-in**. Studio exchanges the code and stores the resulting session in Keychain or Windows Credential Manager. AdaScript receives only an origin-scoped credential reference, never the access or refresh token.

Select **Download GLB** after sign-in. The plugin resolves the listing's glTF file and requests fresh authorized download information from Fab; Fab answers 404 for assets that are not in your library. Paid or unclaimed listings remain available through **Open in Fab**; acquire or claim the asset in Fab and retry. Pause preserves the partial file. Resume repeats the authorization flow to obtain a fresh URL and asks Studio to resume the same logical transfer. Cancel removes the partial file. Sign-out cancels authenticated transfers and removes the saved session.

Fab delivers its glTF format as a ZIP with a `.gltf` file, buffers and textures; Studio packs it into one self-contained GLB in memory. A completed file is attached only after Studio validates that GLB. It then opens in the existing interactive preview and **Import into project** copies it into the project's assets. Fab's web endpoints are undocumented provider interfaces and may change; this package does not automate purchases or claims. Unity files still come through Unity, and **Add GLB from Files** remains available without an Epic account.

The manifest declares the Fab metadata, Epic token, thumbnail, and CDN destinations. Review network consent when installing or updating the package. Signed download URLs are converted to host-owned opaque references and are not returned to AdaScript. Ada AI retains its separate read-only access to saved-library search and details; it cannot invoke network callbacks.

## Epic sign-in client

Sign-in uses the public Epic Games Launcher OAuth client and Launcher user agent declared in `plugin.json`, the same approach as GodotFab. Fab's web endpoints and this client are undocumented provider interfaces. Epic can change or revoke them, and its terms may restrict third-party use, so sign in only with an account you are comfortable using this way. Studio shows the token endpoint, client and receiving origins in the access review before the plugin is enabled. Tokens stay in Keychain or Windows Credential Manager and are sent only to `fab.com`.

## Build and install

Build the Ada Asset Store upload ZIP with Python 3:

```text
python package.py dist/ExternalAssetLibrary.zip
```

In an open Ada Studio project, go to **Project Settings → Studio Tools**, choose **Install Plugin ZIP**, and review and enable the package. On iPad, select the ZIP in Files. Open the gallery from the Studio Tools sidebar. Drag or pinch in the preview and select **Import into project** to copy a validated model into the project's assets.

The ZIP contains `plugin.json`, the workbench UI, and all three AdaScript sources (`ExternalAssetLibrary.ada`, `LibraryController.ada`, and `FabProvider.ada`). Install a newer package the same way and review access again. The project library is preserved when updating or uninstalling the plugin.

See the Studio Guide's Asset Store walkthrough and the Studio Tools networking guide in Ada Studio's bundled documentation.

## Releases

Push a tag such as `v0.2.0` to build `ExternalAssetLibrary-v0.2.0.zip` in GitHub Actions and attach it to a GitHub release. Upload that ZIP to the Ada Asset Store listing to update it. **Run workflow** on `main` builds the same ZIP as a downloadable run artifact without publishing a release.
