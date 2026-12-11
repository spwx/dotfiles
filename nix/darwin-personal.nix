# nix-darwin settings for the personal Mac only, layered on top of
# darwin.nix. The work laptop doesn't load this. Lists like homebrew.casks
# merge with darwin.nix's, so this only holds the extras.
{ ... }:

{
  homebrew.casks = [
    "8bitdo-ultimate-software-v2"
    "claude-code"
    "moonlight"
    "signal"
  ];
}
