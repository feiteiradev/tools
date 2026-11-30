import Foundation
import MenuBoardCore

// Stdio MCP server: newline-delimited JSON-RPC over stdin/stdout. A thin adapter over MenuBoardCore.
// MENUBOARD_DATA_FILE overrides the data file (for testing without touching real data).

let store = ProcessInfo.processInfo.environment["MENUBOARD_DATA_FILE"].map { Store(url: URL(filePath: $0)) } ?? Store()

struct ToolError: Error { let message: String }

func schema(_ properties: [String: String], required: [String] = []) -> [String: Any] {
    ["type": "object", "required": required,
     "properties": properties.mapValues { ["type": "string", "description": $0] }]
}

let tools: [[String: Any]] = [
    ["name": "list_sessions",
     "description": "List Saved Sessions newest first, with folder, Context, Resume Command and whether each is Expired.",
     "inputSchema": schema(["query": "Only sessions whose Context contains this text."])],
    ["name": "save_session",
     "description": "Save a Claude Code session to MenuBoard (or update it if already saved). Pass a short summary of the work as context; its first line is the title.",
     "inputSchema": schema(["context": "Free text about the session; first line is the title. If omitted, keeps the saved Context or uses the folder name.",
                            "id": "Session ID or `claude --resume <id>` line. Defaults to the current session."])],
    ["name": "edit_session_context",
     "description": "Replace the Context of a Saved Session.",
     "inputSchema": schema(["id": "Session ID.", "context": "New Context."], required: ["id", "context"])],
    ["name": "delete_session",
     "description": "Remove a Saved Session from MenuBoard.",
     "inputSchema": schema(["id": "Session ID."], required: ["id"])],
    ["name": "list_cards",
     "description": "List Board Cards in order: To do, Doing, Done, each top to bottom.",
     "inputSchema": schema(["query": "Only Cards whose title or description contains this text."])],
    ["name": "add_card",
     "description": "Add a Card at the bottom of a column.",
     "inputSchema": schema(["title": "Card title.", "column": "todo, doing or done. Defaults to todo.",
                            "description": "Optional Markdown description."], required: ["title"])],
    ["name": "move_card",
     "description": "Move a Card to the bottom of another column.",
     "inputSchema": schema(["id": "Card ID.", "column": "todo, doing or done."], required: ["id", "column"])],
    ["name": "rename_card",
     "description": "Change a Card's title.",
     "inputSchema": schema(["id": "Card ID.", "title": "New title."], required: ["id", "title"])],
    ["name": "set_card_description",
     "description": "Replace a Card's Markdown description; empty text removes it.",
     "inputSchema": schema(["id": "Card ID.", "description": "New description."], required: ["id", "description"])],
    ["name": "delete_card",
     "description": "Delete a Card.",
     "inputSchema": schema(["id": "Card ID."], required: ["id"])],
    ["name": "list_docs",
     "description": "List Docs (id, title, updatedAt) most recently updated first. Use read_doc for the body.",
     "inputSchema": schema(["query": "Only Docs whose title or body contains this text."])],
    ["name": "read_doc",
     "description": "Read a Doc's title and Markdown body.",
     "inputSchema": schema(["id": "Doc ID."], required: ["id"])],
    ["name": "create_doc",
     "description": "Create a Doc.",
     "inputSchema": schema(["title": "Doc title.", "body": "Markdown body."], required: ["title", "body"])],
    ["name": "update_doc",
     "description": "Change a Doc's title and/or body; omitted fields stay as they are.",
     "inputSchema": schema(["id": "Doc ID.", "title": "New title.", "body": "New Markdown body."], required: ["id"])],
    ["name": "delete_doc",
     "description": "Delete a Doc.",
     "inputSchema": schema(["id": "Doc ID."], required: ["id"])],
]

func string(_ args: [String: Any], _ key: String) throws -> String {
    guard let value = args[key] as? String else { throw ToolError(message: "Missing argument: \(key)") }
    return value
}

/// Resolves a pasted ID and checks it is saved in `document`; call it inside the coordinated write, like requireCard.
func savedID(_ args: [String: Any], in document: MenuBoardDocument) throws -> String {
    let id = try parseSessionID(try string(args, "id"))
    guard document.savedSessions.contains(where: { $0.id == id }) else { throw ToolError(message: "No Saved Session \(id)") }
    return id
}

func uuid(_ args: [String: Any]) throws -> UUID {
    let raw = try string(args, "id")
    guard let id = UUID(uuidString: raw) else { throw ToolError(message: "Not a valid id: \(raw)") }
    return id
}

func column(_ args: [String: Any]) throws -> Column {
    let raw = try string(args, "column")
    guard let column = Column(rawValue: raw) else { throw ToolError(message: "Unknown column \(raw); use todo, doing or done.") }
    return column
}

// Core Card/Doc methods ignore unknown ids; checked inside the same coordinated write so a reply never claims a change that did not happen.
func requireCard(_ id: UUID, in document: MenuBoardDocument) throws -> Card {
    guard let card = document.cards.first(where: { $0.id == id }) else { throw ToolError(message: "No Card \(id)") }
    return card
}

func requireDoc(_ id: UUID, in document: MenuBoardDocument) throws -> Doc {
    guard let doc = document.doc(id) else { throw ToolError(message: "No Doc \(id)") }
    return doc
}

func describe(_ c: Card) -> [String: Any] {
    ["id": c.id.uuidString, "title": c.title, "column": c.column.rawValue, "description": c.description ?? ""]
}

func describe(_ d: Doc, body: Bool = true) -> [String: Any] {
    var result: [String: Any] = ["id": d.id.uuidString, "title": d.title, "updatedAt": ISO8601DateFormatter().string(from: d.updatedAt)]
    if body { result["body"] = d.body }
    return result
}

/// Applies `change` to the Card with the id in `args` and returns the Card as saved.
func changeCard(_ args: [String: Any], _ change: (inout MenuBoardDocument, UUID) throws -> Void) throws -> String {
    let id = try uuid(args)
    let document = try store.update { _ = try requireCard(id, in: $0); try change(&$0, id) }
    return json(describe(try requireCard(id, in: document)))
}

func describe(_ s: SavedSession) -> [String: Any] {
    ["id": s.id, "folder": s.folder, "context": s.context, "title": s.title,
     "savedAt": ISO8601DateFormatter().string(from: s.savedAt),
     "resumeCommand": s.resumeCommand, "expired": s.isExpired()]
}

func json(_ value: Any) -> String {
    String(decoding: try! JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]), as: UTF8.self)
}

func callTool(_ name: String, _ args: [String: Any]) throws -> String {
    switch name {
    case "list_sessions":
        return json(try store.load().listSessions(query: args["query"] as? String).map(describe))
    case "save_session":
        guard let raw = args["id"] as? String ?? ProcessInfo.processInfo.environment["CLAUDE_CODE_SESSION_ID"] else {
            throw ToolError(message: "No id given and CLAUDE_CODE_SESSION_ID is not set.")
        }
        let id = try parseSessionID(raw)
        let document = try store.update { try $0.saveSession(id, context: args["context"] as? String ?? "") }
        return json(describe(document.savedSessions.first { $0.id == id }!))
    case "edit_session_context":
        let context = try string(args, "context")
        var id = ""
        try store.update { id = try savedID(args, in: $0); $0.editContext(id, context) }
        return "Context updated for \(id)."
    case "delete_session":
        var id = ""
        try store.update { id = try savedID(args, in: $0); $0.deleteSession(id) }
        return "Deleted \(id)."
    case "list_cards":
        return json(try store.load().listCards(query: args["query"] as? String).map(describe))
    case "add_card":
        let title = try string(args, "title"), col = args["column"] == nil ? .todo : try column(args)
        var card: Card!
        try store.update { doc in
            card = doc.addCard(title, column: col)
            if let text = args["description"] as? String { doc.setCardDescription(card.id, text) }
            card = try requireCard(card.id, in: doc)
        }
        return json(describe(card))
    case "move_card":
        let col = try column(args)
        return try changeCard(args) { $0.moveCard($1, to: col) }
    case "rename_card":
        let title = try string(args, "title")
        return try changeCard(args) { $0.renameCard($1, title) }
    case "set_card_description":
        let text = try string(args, "description")
        return try changeCard(args) { $0.setCardDescription($1, text) }
    case "delete_card":
        let id = try uuid(args)
        try store.update { _ = try requireCard(id, in: $0); $0.deleteCard(id) }
        return "Deleted Card \(id)."
    case "list_docs":
        return json(try store.load().listDocs(query: args["query"] as? String).map { describe($0, body: false) })
    case "read_doc":
        return json(describe(try requireDoc(try uuid(args), in: try store.load())))
    case "create_doc":
        let title = try string(args, "title"), body = try string(args, "body")
        var id: UUID!
        let document = try store.update { id = $0.createDoc(title: title, body: body) }
        return json(describe(try requireDoc(id, in: document)))
    case "update_doc":
        let id = try uuid(args)
        let document = try store.update {
            _ = try requireDoc(id, in: $0)
            $0.updateDoc(id, title: args["title"] as? String, body: args["body"] as? String)
        }
        return json(describe(try requireDoc(id, in: document)))
    case "delete_doc":
        let id = try uuid(args)
        try store.update { _ = try requireDoc(id, in: $0); $0.deleteDoc(id) }
        return "Deleted Doc \(id)."
    default:
        throw ToolError(message: "Unknown tool: \(name)")
    }
}

func message(_ error: Error) -> String {
    switch error {
    case let e as ToolError: e.message
    case SavedSessionError.noSessionID: "No session ID found in the given id."
    case SavedSessionError.sessionNotFound(let id): "No Claude Code transcript found for session \(id)."
    default: error.localizedDescription
    }
}

@MainActor func handle(_ request: [String: Any]) -> [String: Any]? {
    guard let id = request["id"] else { return nil } // notifications get no reply
    let params = request["params"] as? [String: Any] ?? [:]
    var reply: [String: Any] = ["jsonrpc": "2.0", "id": id]
    switch request["method"] as? String {
    case "initialize":
        reply["result"] = ["protocolVersion": params["protocolVersion"] as? String ?? "2025-06-18",
                           "capabilities": ["tools": [:]],
                           "serverInfo": ["name": "menuboard", "version": "1.0"]]
    case "ping":
        reply["result"] = [:] as [String: Any]
    case "tools/list":
        reply["result"] = ["tools": tools]
    case "tools/call":
        let text: String, isError: Bool
        do { (text, isError) = (try callTool(params["name"] as? String ?? "", params["arguments"] as? [String: Any] ?? [:]), false) }
        catch { (text, isError) = (message(error), true) }
        reply["result"] = ["content": [["type": "text", "text": text]], "isError": isError]
    default:
        reply["error"] = ["code": -32601, "message": "Method not found"]
    }
    return reply
}

while let line = readLine() {
    guard let request = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any] else { continue }
    if let reply = handle(request) {
        print(String(decoding: try! JSONSerialization.data(withJSONObject: reply), as: UTF8.self))
        fflush(stdout)
    }
}
