{
  description = "spw's system configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    nix-darwin.url = "github:nix-darwin/nix-darwin/master";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";

    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = { self, nixpkgs, nix-darwin, home-manager, ... }:
    let
      # Set once here; passed to every module as the `username` argument.
      username = "spw";

      # One Mac's config: the shared darwin.nix and home.nix, plus
      # modules (system) and homeModules (home-manager) for anything only
      # that machine gets.
      mkDarwin = { modules ? [ ], homeModules ? [ ] }: nix-darwin.lib.darwinSystem {
        specialArgs = { inherit username; };
        modules = [
          ./nix/darwin.nix
          home-manager.darwinModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.backupFileExtension = "before-home-manager";
            home-manager.extraSpecialArgs = { inherit username; };
            home-manager.users.${username}.imports = [ ./nix/home.nix ] ++ homeModules;
          }
          { system.configurationRevision = self.rev or self.dirtyRev or null; }
        ] ++ modules;
      };
    in
    {
      # Switch with the name spelled out, e.g.
      #   sudo darwin-rebuild switch --flake ~/.dotfiles#work
      darwinConfigurations = {
        # Personal laptop (named after its hostname, so the #name is optional).
        "Seans-MacBook-Pro" = mkDarwin {
          modules = [ ./nix/darwin-personal.nix ];
          homeModules = [ ./nix/home-personal.nix ];
        };
        # Work laptop.
        work = mkDarwin { homeModules = [ ./nix/home-work.nix ]; };
      };

      # Linux (any distro with Nix installed): home-manager on its own, no
      # system layer. Same home.nix; its macOS-only parts are guarded with
      # pkgs.stdenv.hostPlatform.isDarwin. Apply with:
      #   nix run home-manager -- switch --flake ~/.dotfiles#spw@linux
      # For an ARM machine, change x86_64-linux below to aarch64-linux.
      homeConfigurations."${username}@linux" = home-manager.lib.homeManagerConfiguration {
        pkgs = nixpkgs.legacyPackages.x86_64-linux;
        # nix-darwin supplies osConfig on macOS; there's no system config here.
        extraSpecialArgs = { inherit username; osConfig = null; };
        modules = [
          ./nix/home.nix
          ./nix/home-personal.nix
          {
            home.username = username;
            home.homeDirectory = "/home/${username}";
            # Standalone home-manager installs its own CLI for later switches.
            programs.home-manager.enable = true;
          }
        ];
      };
    };
}
