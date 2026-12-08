{ pkgs, config, ... }: {
  # 秘密情報の管理
  #   - sops + sops-nix: secrets/ 配下を age で暗号化してコミットし、
  #     home-manager switch 時に ~/.config/sops-nix/secrets/<name> へ復号・配置する
  #   - bitwarden-cli (bw): パスワード管理。age 秘密鍵のバックアップ先にも使う
  # 手順は docs/secrets.md を参照。
  home.packages = with pkgs; [
    sops
    age
    bitwarden-cli
  ];

  sops = {
    # 秘密鍵はリポジトリ外に置く（バックアップは Bitwarden）
    age.keyFile = "${config.xdg.configHome}/sops/age/keys.txt";
    defaultSopsFile = ../secrets/secrets.yaml;

    # 動作確認用のダミー。実際の秘密を追加したら削除する
    secrets.example = { };
  };
}
