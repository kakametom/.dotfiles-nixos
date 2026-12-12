{ pkgs, ... }: {
  imports = [
    ./hardware-configuration.nix
    ../../hosts/common/default.nix
    # YubiKey によるログイン・sudo 認証。vbox は検証用のため読み込まない (docs/yubikey.md)
    ../../hosts/common/yubikey.nix
    # Steam（ゲーム用。vbox には入れない）
    ../../hosts/common/steam.nix
    ./kde.nix
    # 多ボタンマウスの割り当て (xremap)
    ./mouse.nix
  ];

  networking.hostName = "minipc";

  # AMD CPU マイクロコードアップデート
  hardware.cpu.amd.updateMicrocode = true;

  # AMD GPU ドライバー（Radeon 780M / RDNA 3）
  services.xserver.videoDrivers = ["amdgpu"];

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };

  # Vulkan は Mesa の RADV を優先（安定性が高い）
  environment.variables.AMD_VULKAN_ICD = "RADV";

  environment.systemPackages = with pkgs; [
    (vivaldi.override {
      proprietaryCodecs = true;
      enableWidevine = false;
    })
  ];

  system.stateVersion = "25.11";
}
