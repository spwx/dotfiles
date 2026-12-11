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

  # The work laptop's GitHub key isn't one of ssh's default names, so
  # point github.com at it explicitly.
  programs.ssh.settings."github.com" = {
    IdentityFile = "~/.ssh/id_github";
    IdentitiesOnly = "yes";
  };
}
