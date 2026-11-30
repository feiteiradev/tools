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
]

func string(_ args: [String: Any], _ key: String) throws -> String {
    guard let value = args[key] as? String else { throw ToolError(message: "Missing argument: \(key)") }
    return value
}

/// Resolves a pasted ID and checks it is saved.
func savedID(_ args: [String: Any]) throws -> String {
    let id = try parseSessionID(try string(args, "id"))
    guard try store.load().savedSessions.contains(where: { $0.id == id }) else { throw ToolError(message: "No Saved Session \(id)") }
    return id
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
        let id = try savedID(args), context = try string(args, "context")
        try store.update { $0.editContext(id, context) }
        return "Context updated for \(id)."
    case "delete_session":
        let id = try savedID(args)
        try store.update { $0.deleteSession(id) }
        return "Deleted \(id)."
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
