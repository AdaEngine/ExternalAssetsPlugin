// Fab catalog, Epic sign-in and GLB downloads. Requests follow the GodotFab
// adapter: public listing search, the Epic Launcher authorization-code flow,
// and per-file download-info for owned glTF listings. These Fab endpoints are
// undocumented and may change; Studio owns tokens, signed URLs and files.
class FabProvider {
    static func host() { return "https://www.fab.com"; }

    // MARK: Plugin state

    static func open(state, change) {
        var result = ["state": [
            "catalogMode": true, "savedMode": false, "query": "", "format": "glb",
            "formats": [["label": "GLB", "value": "glb"]], "results": [], "next": "", "generation": 1,
            "detailOpen": false, "gridVisible": true, "backVisible": false, "signedIn": false, "awaitingCode": false,
            "code": "", "transfers": [:], "models": [], "file": "", "message": "", "searching": true, "empty": false,
            "language": state["language"]
        ]];
        result["operations"] = [["kind": "session"], FabProvider.searchOperation("", "", 1)];
        var paused = null;
        if (change != null) { paused = change["transfers"]; }
        if (paused != null) {
            var transfers = [:];
            for (var item in paused) {
                transfers[item["id"]] = ["status": "paused", "fraction": item["fraction"], "bytesText": item["bytesText"],
                    "totalText": item["totalText"]];
            }
            result["state"]["transfers"] = transfers;
        }
        return FabProvider.refresh(result, null);
    }

    static func mode(state, catalog) {
        return ["state": ["catalogMode": catalog, "savedMode": !catalog]];
    }

    static func search(state) {
        var generation = state["generation"] + 1;
        var result = ["state": ["generation": generation, "searching": true, "results": [], "next": "", "empty": false,
            "detailOpen": false, "gridVisible": true, "backVisible": false],
            "operations": [FabProvider.searchOperation(state["query"], "", generation)]];
        return FabProvider.refresh(result, state);
    }

    static func more(state) {
        if (state["next"] == null || state["next"] == "") { return ["state": [:]]; }
        return ["state": ["searching": true], "operations": [FabProvider.searchOperation("", state["next"], state["generation"])]];
    }

    static func searchOperation(query, next, generation) {
        var context = ["step": "search", "generation": generation, "append": next != ""];
        if (next != "") { return ["kind": "json", "url": next, "context": context, "group": "search", "supersedes": ["search"]]; }
        return ["kind": "json", "url": FabProvider.host() + "/i/listings/search", "context": context,
            "group": "search", "supersedes": ["search", "thumbs"], "query": [
            "asset_formats": "gltf", "listing_types": "3d-model", "q": query, "sort_by": "-relevance"
        ]];
    }

    static func select(state, uid, wide) {
        var active = null;
        for (var row in state["results"]) {
            if (row["id"] == uid) { active = row; }
        }
        if (active == null) { return ["state": [:]]; }
        var result = ["state": ["active": active, "detailOpen": true, "models": [], "message": "",
            "results": FabProvider.marked(state["results"], uid)]];
        return FabProvider.refresh(FabProvider.layout(state, result, wide), state);
    }

    static func back(state) {
        return ["state": ["detailOpen": false, "gridVisible": true, "backVisible": false,
            "results": FabProvider.marked(state["results"], "")]];
    }

    static func layout(state, result, wide) {
        var open = result["state"]["detailOpen"];
        if (open == null) { open = state["detailOpen"] == true; }
        result["state"]["gridVisible"] = wide || !open;
        result["state"]["backVisible"] = !wide && open;
        return result;
    }

    static func marked(rows, uid) {
        var output = [];
        for (var row in rows) {
            output.push(["id": row["id"], "name": row["name"], "meta": row["meta"], "thumb": row["thumb"],
                "link": row["link"], "selected": row["id"] == uid]);
        }
        return output;
    }

    // MARK: Primary action

    static func primary(state, value) {
        var active = state["active"];
        if (active == null) { return ["state": [:]]; }
        if (value != "" && state["file"] != "" && state["fileListing"] == active["id"]) {
            return ["state": ["message": "@checking"], "operations": [FabProvider.attach(state, value)]];
        }
        if (state["signedIn"] != true) {
            return ["state": ["awaitingCode": true, "code": ""], "operations": [["kind": "signIn"]]];
        }
        var transfer = FabProvider.transfer(state, "fab-" + active["id"]);
        var running = false;
        if (transfer != null) { running = transfer["status"] == "running" || transfer["status"] == "queued"; }
        if (running) {
            return ["state": [:], "operations": [["kind": "pause", "id": "fab-" + active["id"]]]];
        }
        return ["state": ["message": ""], "operations": [FabProvider.formatsOperation(active)]];
    }

    static func submitCode(state) {
        var code = state["code"];
        if (code == null || code == "") { return ["state": ["message": "@pasteCode"]]; }
        return ["state": ["code": ""], "operations": [["kind": "signInCode", "code": code]]];
    }

    static func signOut(state) {
        var result = ["state": ["signedIn": false, "credential": "", "account": "", "awaitingCode": false, "transfers": [:]],
            "operations": [["kind": "signOut"]]];
        return FabProvider.refresh(result, state);
    }

    static func discard(state) {
        var active = state["active"];
        if (active == null) { return ["state": [:]]; }
        var transfers = state["transfers"];
        transfers["fab-" + active["id"]] = null;
        var result = ["state": ["transfers": transfers], "operations": [["kind": "cancel", "id": "fab-" + active["id"]]]];
        return FabProvider.refresh(result, state);
    }

    static func openListing(state) {
        var active = state["active"];
        if (active == null) { return ["state": [:]]; }
        return ["state": [:], "operations": [["kind": "openURL", "url": active["link"]]]];
    }

    static func formatsOperation(active) {
        return ["kind": "json", "url": FabProvider.host() + "/i/listings/" + active["id"] + "/asset-formats/gltf",
            "context": ["step": "formats", "listing": active["id"]]];
    }

    static func attach(state, model) {
        var active = state["active"];
        var operation = ["kind": "attach", "file": state["file"], "title": active["name"], "link": active["link"],
            "cover": active["thumb"], "context": ["listing": active["id"]]];
        if (model != "") { operation["model"] = model; }
        return operation;
    }

    // MARK: Results

    static func result(state, change, wide) {
        var kind = change["kind"];
        var context = change["context"];
        var step = "";
        if (context != null) { step = context["step"]; }
        var result = ["state": [:]];
        if (change["status"] == "cancelled" && (kind == "json" || kind == "image")) { return FabProvider.layout(state, result, wide); }
        if (kind == "open") { return FabProvider.layout(state, FabProvider.open(state, change), wide); }
        if (kind == "layout") { return FabProvider.layout(state, result, wide); }
        if (kind == "session" || kind == "signInCode" || kind == "signOut") { result = FabProvider.sessionResult(change); }
        else if (kind == "signIn") { result = FabProvider.signInResult(change); }
        else if (kind == "image") { result = ["state": [:]]; }
        else if (kind == "json" && step == "search") { result = FabProvider.searchResult(state, change); }
        else if (kind == "json" && step == "formats") { result = FabProvider.formatsResult(state, change); }
        else if (kind == "json" && step == "info") { result = FabProvider.infoResult(state, change); }
        else if (kind == "download") { result = FabProvider.downloadResult(state, change); }
        else if (kind == "attach") { result = FabProvider.attachResult(change); }
        else if (change["status"] == "failed" && change["error"] != null) { result = ["state": ["message": change["error"]]]; }
        return FabProvider.refresh(FabProvider.layout(state, result, wide), state);
    }

    static func sessionResult(change) {
        if (change["status"] == "failed") {
            return ["state": ["message": change["error"], "awaitingCode": change["kind"] == "signInCode"]];
        }
        if (change["status"] != "completed") { return ["state": [:]]; }
        var response = change["response"];
        var signedIn = response["signedIn"] == true;
        var credential = "";
        if (signedIn) { credential = response["credential"]; }
        var name = response["name"];
        if (name == null) { name = ""; }
        return ["state": ["signedIn": signedIn, "credential": credential, "account": name, "awaitingCode": false, "message": ""]];
    }

    static func signInResult(change) {
        if (change["status"] == "failed") { return ["state": ["message": change["error"], "awaitingCode": false]]; }
        if (change["status"] != "completed") { return ["state": [:]]; }
        if (change["response"]["opened"] != true) {
            return ["state": ["message": "@noBrowser"]];
        }
        return ["state": ["awaitingCode": true]];
    }

    static func searchResult(state, change) {
        var context = change["context"];
        if (context["generation"] != state["generation"]) { return ["state": [:]]; }
        if (change["status"] == "running" || change["status"] == "queued") { return ["state": [:]]; }
        var response = change["response"];
        if (change["status"] != "completed" || response == null) {
            return ["state": ["searching": false, "message": FabProvider.errorText(change, "@searchFailed")]];
        }
        if (response["status"] == 429) {
            return ["state": ["searching": false, "message": "@searchLimited"]];
        }
        var body = response["body"];
        var items = null;
        if (body != null) { items = body["results"]; }
        if (response["status"] != 200 || items == null) {
            return ["state": ["searching": false, "message": "@badCatalog"]];
        }
        var rows = [];
        if (context["append"] == true) { rows = state["results"]; }
        var images = [];
        for (var item in items) {
            var uid = item["uid"];
            if (uid != null && item["title"] != null && rows.count < 240) {
                var thumb = "fab:" + uid;
                var meta = "Fab · GLB";
                if (item["isFree"] == true) { meta = meta + " · " + FabText.text(state["language"], "@free"); }
                rows.push(["id": uid, "name": item["title"], "meta": meta,
                    "thumb": thumb, "link": FabProvider.host() + "/listings/" + uid, "selected": false]);
                var url = FabProvider.thumbnail(item);
                if (url != "" && images.count < 24) { images.push(["kind": "image", "url": url, "id": thumb, "group": "thumbs"]); }
            }
        }
        var next = body["next"];
        if (next == null) { next = ""; }
        return ["state": ["results": rows, "next": next, "searching": false, "empty": rows.count == 0,
            "message": ""], "operations": images];
    }

    static func formatsResult(state, change) {
        var listing = change["context"]["listing"];
        if (change["status"] == "running" || change["status"] == "queued") { return ["state": [:]]; }
        var response = change["response"];
        var ok = false;
        if (change["status"] == "completed" && response != null) { ok = response["status"] == 200; }
        if (!ok) { return ["state": ["message": FabProvider.errorText(change, "@formatsFailed")]]; }
        var chosen = null;
        var files = null;
        if (response["body"] != null) { files = response["body"]["files"]; }
        if (files != null) {
            for (var entry in files) {
                if (chosen == null && entry["uid"] != null && entry["status"] == "ready") { chosen = entry; }
            }
        }
        if (chosen == null) { return ["state": ["message": "@noGLTF"]]; }
        return ["state": ["message": ""], "operations": [[
            "kind": "json", "credential": state["credential"], "capture": ["downloadUrl"],
            "url": FabProvider.host() + "/p/egl/listings/" + listing + "/asset-formats/gltf/files/" + chosen["uid"] + "/download-info",
            "context": ["step": "info", "listing": listing, "length": chosen["size"]]
        ]]];
    }

    static func infoResult(state, change) {
        var context = change["context"];
        if (change["status"] == "running" || change["status"] == "queued") { return ["state": [:]]; }
        var response = change["response"];
        if (change["status"] != "completed" || response == null) {
            return ["state": ["message": FabProvider.errorText(change, "@noAuthorized")]];
        }
        var status = response["status"];
        if (status == 401) {
            return ["state": ["signedIn": false, "credential": "", "message": "@expired"],
                "operations": [["kind": "signOut"]]];
        }
        if (status == 404) { return ["state": ["message": "@unowned"]]; }
        if (status == 403 || status == 429) { return ["state": ["message": "@downloadLimited"]]; }
        var reference = null;
        if (status == 200 && response["body"] != null) {
            var infos = response["body"]["downloadInfo"];
            if (infos != null) {
                if (infos.count > 0) { reference = infos[0]["downloadUrl"]; }
            }
        }
        if (reference == null) {
            return ["state": ["message": "@noDirect"]];
        }
        var options = ["maximumBytes": 134217728];
        return ["state": ["message": ""], "operations": [[
            "kind": "download", "reference": reference, "id": "fab-" + context["listing"], "options": options,
            "context": ["step": "download", "listing": context["listing"]]
        ]]];
    }

    static func downloadResult(state, change) {
        var listing = change["context"]["listing"];
        var key = "fab-" + listing;
        var transfers = state["transfers"];
        if (transfers == null) { transfers = [:]; }
        var fraction = change["fraction"];
        if (fraction == null) { fraction = 0; }
        transfers[key] = ["status": change["status"], "fraction": fraction,
            "bytesText": change["bytesText"], "totalText": change["totalText"]];
        var result = ["state": ["transfers": transfers]];
        if (change["status"] == "failed") { result["state"]["message"] = change["error"]; }
        if (change["status"] == "cancelled" || change["status"] == "completed") { transfers[key] = null; }
        if (change["status"] == "completed" && change["file"] != null) {
            result["state"]["file"] = change["file"];
            result["state"]["fileListing"] = listing;
            var active = state["active"];
            var current = false;
            if (active != null) { current = active["id"] == listing; }
            if (current) {
                result["state"]["message"] = "@checking";
                state["file"] = change["file"];
                result["operations"] = [FabProvider.attach(state, "")];
            }
        }
        return result;
    }

    static func attachResult(change) {
        if (change["status"] == "completed") {
            return ["state": ["catalogMode": false, "savedMode": true, "models": [], "file": "", "message": ""],
                "operations": [["kind": "showListing", "listing": change["listing"]]]];
        }
        var models = change["models"];
        if (models == null) { models = []; }
        if (models.count > 0) {
            var choices = [];
            for (var name in models) { choices.push(["name": name]); }
            return ["state": ["models": choices, "message": "@chooseModel"]];
        }
        return ["state": ["message": change["error"]]];
    }

    // MARK: Derived detail state

    static func transfer(state, uid) {
        var transfers = state["transfers"];
        if (transfers == null) { return null; }
        return transfers[uid];
    }

    static func value(next, previous, key) {
        var current = next[key];
        if (current == null && previous != null) { current = previous[key]; }
        return current;
    }

    // Derives button titles and progress from the merged state so the UI needs no logic.
    static func refresh(result, previous) {
        var next = result["state"];
        var active = FabProvider.value(next, previous, "active");
        var transfers = FabProvider.value(next, previous, "transfers");
        var transfer = null;
        if (active != null) {
            if (transfers != null) { transfer = transfers["fab-" + active["id"]]; }
        }
        var status = "";
        var fraction = 0;
        var progressText = "";
        if (transfer != null) {
            status = transfer["status"];
            if (transfer["fraction"] != null) { fraction = transfer["fraction"]; }
            if (transfer["bytesText"] != null) {
                var total = "?";
                if (transfer["totalText"] != null) { total = transfer["totalText"]; }
                progressText = transfer["bytesText"] + " / " + total;
            }
        }
        var running = status == "running" || status == "queued";
        var paused = status == "paused";
        var signedIn = FabProvider.value(next, previous, "signedIn") == true;
        var models = FabProvider.value(next, previous, "models");
        var message = FabProvider.value(next, previous, "message");
        var more = FabProvider.value(next, previous, "next");
        var language = FabProvider.value(next, previous, "language");
        var title = "@download";
        if (!signedIn) { title = "@signIn"; }
        else if (running) { title = "@pause"; }
        else if (paused) { title = "@resume"; }
        title = FabText.text(language, title);
        next["messageText"] = FabText.text(language, message);
        next["primaryTitle"] = title;
        next["showProgress"] = running || paused;
        next["showDiscard"] = paused;
        next["progress"] = fraction;
        next["progressText"] = progressText;
        next["progressTitle"] = FabText.text(language, paused ? "@paused" : "@downloading");
        next["hint"] = FabText.text(language, signedIn ? "@signedIn" : "@signInHint");
        var hasModels = false;
        if (models != null) { hasModels = models.count > 0; }
        next["hasModels"] = hasModels;
        next["hasMessage"] = message != null && message != "";
        next["hasMore"] = more != null && more != "";
        return result;
    }

    // MARK: Helpers

    static func thumbnail(listing) {
        var thumbs = listing["thumbnails"];
        if (thumbs == null) { return ""; }
        if (thumbs.count == 0) { return ""; }
        var images = thumbs[0]["images"];
        var best = null;
        if (images != null) {
            for (var image in images) {
                if (image["url"] != null && image["width"] != null) {
                    if (image["width"] >= 320) {
                        if (best == null) { best = image; }
                        else if (image["width"] < best["width"]) { best = image; }
                    }
                }
            }
        }
        if (best == null) { return ""; }
        return best["url"];
    }

    static func errorText(change, fallback) {
        if (change["error"] != null && change["error"] != "") { return change["error"]; }
        return fallback;
    }
}

// Localized provider texts. Messages from Studio arrive already localized.
class FabText {
    static func entries() {
        return [
        "@checking": ["en": "Checking the downloaded model…", "ru": "Проверяем скачанную модель…"],
        "@chooseModel": ["en": "Choose which model to import from the download.", "ru": "Выберите модель из скачанного архива."],
        "@formatsFailed": ["en": "Could not read the listing's glTF files.", "ru": "Не удалось получить файлы glTF этой карточки."],
        "@searchFailed": ["en": "Fab catalog search failed.", "ru": "Не удалось выполнить поиск в каталоге Fab."],
        "@downloadLimited": ["en": "Fab is limiting downloads. Wait a minute and retry.", "ru": "Fab ограничил скачивание. Подождите минуту и повторите."],
        "@searchLimited": ["en": "Fab is limiting searches. Wait a moment and search again.", "ru": "Fab ограничил поиск. Подождите и повторите поиск."],
        "@badCatalog": ["en": "Fab returned an unexpected catalog response.", "ru": "Fab вернул неожиданный ответ каталога."],
        "@noAuthorized": ["en": "Fab returned no authorized download.", "ru": "Fab не выдал разрешённую ссылку на скачивание."],
        "@noDirect": ["en": "Fab returned no direct file download for this listing.", "ru": "Fab не выдал прямую ссылку на файл этой карточки."],
        "@pasteCode": ["en": "Paste the authorizationCode shown by Epic.", "ru": "Вставьте authorizationCode, который показал Epic."],
        "@signInHint": ["en": "Sign in to check download access.", "ru": "Войдите, чтобы проверить доступ к скачиванию."],
        "@signedIn": ["en": "Signed in to Epic.", "ru": "Вход в Epic выполнен."],
        "@noBrowser": ["en": "Studio could not open the browser. Sign in at epicgames.com and retry.", "ru": "Studio не удалось открыть браузер. Войдите на epicgames.com и повторите."],
        "@noGLTF": ["en": "This Fab listing has no downloadable glTF file.", "ru": "У этой карточки Fab нет файла glTF для скачивания."],
        "@unowned": ["en": "This asset is not in your Fab library. Acquire it in Fab, then download again.", "ru": "Этого ассета нет в вашей библиотеке Fab. Получите его в Fab и скачайте снова."],
        "@expired": ["en": "Your Epic session expired. Sign in again.", "ru": "Сессия Epic истекла. Войдите снова."],
        "@download": ["en": "Download GLB", "ru": "Скачать GLB"],
        "@paused": ["en": "Download paused", "ru": "Скачивание приостановлено"],
        "@downloading": ["en": "Downloading", "ru": "Идёт скачивание"],
        "@pause": ["en": "Pause download", "ru": "Приостановить"],
        "@resume": ["en": "Resume download", "ru": "Продолжить скачивание"],
        "@signIn": ["en": "Sign in to Epic", "ru": "Войти в Epic"],
        "@free": ["en": "Free", "ru": "Бесплатно"]
        ];
    }

    // Translates an "@key" token. Other text (Studio errors) is already localized.
    static func text(language, value) {
        if (value == null) { return ""; }
        var entry = FabText.entries()[value];
        if (entry == null) { return value; }
        if (language == "ru") { return entry["ru"]; }
        return entry["en"];
    }
}
