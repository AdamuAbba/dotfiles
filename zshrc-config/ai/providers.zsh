export GITHUB_TOKEN="$(security find-generic-password -a "$USER" -s github_token -w 2>/dev/null)"
export PENPOT_MCP_TOKEN="$(security find-generic-password -a "$USER" -s penpot_mcp_token -w 2>/dev/null)"
