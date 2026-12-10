# #0001 Codex node_repl and cua_repl MCP startup fail with missing path (os error 3).

- 2026-12-10T06:42:40Z `issue`: Codex node_repl and cua_repl MCP startup fail with missing path (os error 3). [C:/Users/rakes/.codex/config.toml]
- 2026-12-10T06:45:23Z `attempt`: Backed up config.toml and unified-computer-use .mcp.json; replaced removed 26.1120.6357.0 installation paths with installed 26.1201.5006.0 paths. Startup verification pending. (partial)
- 2026-12-10T06:45:33Z `fix`: Updated stale Codex installation paths in config.toml and unified-computer-use .mcp.json, with backups. Both node_repl and cua_repl passed direct MCP initialize handshakes (rmcp 3.5.1). Restart client to reload.
