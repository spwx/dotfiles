# Home-manager settings for personal machines only (the personal Mac and
# Linux), layered on top of home.nix. The work laptop doesn't load this.
{ pkgs, ... }:

{
  home.packages = [
    # nixpkgs' default Python, ahead of macOS's old /usr/bin/python3 (which
    # stays for Apple's tools). Read-only, so no global `pip install`:
    # use uv/venvs per project, or python3.withPackages for global libs.
    pkgs.python3
  ];

  # Home lab Proxmox host.
  programs.ssh.settings."pve proxmox".User = "root";
}
