{pkgs, ...}: {
  programs.neovim = {
    enable = true;
    defaultEditor = false;
    viAlias = false;
    vimAlias = false;
    # Lua中心の構成でRuby/Pythonプロバイダは未使用（26.05以降のデフォルトを先取り）
    withRuby = false;
    withPython3 = false;
    extraPackages = with pkgs; [
      lua-language-server
      nixd
      # snacks.picker の grep / files 用
      ripgrep
      fd
    ];
  };

  home.file.".config/nvim/".source = ./nvim;
}
