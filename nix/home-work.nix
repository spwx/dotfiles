# Home-manager settings for the work laptop only, layered on top of
# home.nix. The personal machines don't load this.
{ ... }:

{
  # Amazon Toolbox tools (claude and the rest) and AIM's MCP servers.
  # Merged into home.nix's sessionPath (these end up first).
  home.sessionPath = [
    "$HOME/.toolbox/bin"
    "$HOME/.aim/mcp-servers"
  ];
}
