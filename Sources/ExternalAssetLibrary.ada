import { LibraryController } from "./LibraryController.ada";
import { FabProvider } from "./FabProvider.ada";

@tool(
    id: "studio.external-asset-library",
    name: "External Asset Library",
    version: "4.0.1",
    api: 4,
    platforms: ["macos", "windows", "ipados"],
    permissions: ["editor.plugins.library", "network"]
)
class ExternalAssetLibrary {
    func activate(editor) {}
    func deactivate() {}

    func identify_listing(editor, request) {
        return LibraryController.identify(request);
    }

    func filter_assets(editor, request) {
        var matches = [];
        for (var row in request["rows"]) {
            if (LibraryController.matches(row, request["query"], request["store"])) {
                matches.push(row["asset"]);
            }
        }
        return matches;
    }

    func change_attachment(editor, request) {
        var action = request["action"];
        if (action == "attach") { return ["allow": request["kind"] == "model" || request["kind"] == "cover"]; }
        if (action == "import" || action == "remove") { return ["allow": request["localFile"]]; }
        return ["allow": false];
    }

    // Workbench commands. Each returns detached state and operations; Studio performs I/O afterwards.
    func fabCatalog(editor, request) { return FabProvider.mode(ExternalAssetLibrary.state(request), true); }
    func fabSaved(editor, request) { return FabProvider.mode(ExternalAssetLibrary.state(request), false); }
    func fabSearch(editor, request) { return FabProvider.search(ExternalAssetLibrary.state(request)); }
    func fabMore(editor, request) { return FabProvider.more(ExternalAssetLibrary.state(request)); }
    func fabSelect(editor, request) { return FabProvider.select(ExternalAssetLibrary.state(request), request["value"], request["wide"]); }
    func fabBack(editor, request) { return FabProvider.back(ExternalAssetLibrary.state(request)); }
    func fabPrimary(editor, request) { return FabProvider.primary(ExternalAssetLibrary.state(request), request["value"]); }
    func fabSubmitCode(editor, request) { return FabProvider.submitCode(ExternalAssetLibrary.state(request)); }
    func fabSignOut(editor, request) { return FabProvider.signOut(ExternalAssetLibrary.state(request)); }
    func fabDiscard(editor, request) { return FabProvider.discard(ExternalAssetLibrary.state(request)); }
    func fabOpen(editor, request) { return FabProvider.openListing(ExternalAssetLibrary.state(request)); }

    func networkResult(editor, request) {
        var result = FabProvider.result(ExternalAssetLibrary.state(request), request["event"], request["wide"]);
        result["state"]["language"] = request["language"];
        return result;
    }

    static func state(request) {
        var state = request["state"];
        if (state == null) { state = [:]; }
        state["language"] = request["language"];
        return state;
    }

    func search(request) {
        var assets = [];
        for (var row in request["rows"]) {
            if (assets.count == 20) { break; }
            if (LibraryController.matches(row, request["query"], request["store"])) {
                assets.push(LibraryController.reference(row));
            }
        }
        return ["assets": assets];
    }

    func details(request) {
        for (var row in request["rows"]) {
            if (row["asset"] == request["asset"]) { return LibraryController.reference(row); }
        }
        return null;
    }
}
