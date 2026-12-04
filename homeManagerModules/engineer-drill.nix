{ inputs, ... }:
{
  imports = [ inputs.engineer-drill.homeManagerModules.default ];

  programs.engineer-drill = {
    enable = true;
    server.url = "http://11.125.37.175:8765";
  };
}
