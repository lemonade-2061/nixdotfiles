# Claude のメモリと ~/school をラップトップ⇔デスクトップで同期する。
#
# 直接つながず、pve 上の LXC 104 `sync` (192.168.11.202) をハブにする。
# 新しい端末を足すときは、その端末で syncthing を起動したあとハブ側で
#   pct exec 104 -- runuser -u syncthing -- syncthing cli --home /var/lib/syncthing/.local/state/syncthing \
#     config devices add --device-id <ID> --name <name>
# して、各フォルダの devices にも追加する。
{ config, ... }:

let
  home = config.home.homeDirectory;
in
{
  services.syncthing = {
    enable = true;
    settings = {
      devices.sync = {
        id = "QYOZCDV-MAXQL5X-I5LNMA2-AYENRLX-SFN7EBH-HISRI4T-FCBJ2V5-XPFXBQR";
        # 外出先では Tailscale のサブネットルート経由で届く
        addresses = [ "tcp://192.168.11.202:22000" "dynamic" ];
      };
      folders = {
        claude-memory = {
          path = "${home}/.claude/projects/-home-lemonade/memory";
          devices = [ "sync" ];
        };
        school = {
          path = "${home}/school";
          devices = [ "sync" ];
        };
      };
      options = {
        urAccepted = -1; # 使用統計は送らない
        relaysEnabled = false;
      };
    };
  };

  # ビルド成果物や仮想環境は同期しない
  home.file."school/.stignore".text = ''
    (?d)node_modules
    (?d)target
    (?d)build
    (?d)dist
    (?d).venv
    (?d)__pycache__
    (?d).direnv
    (?d)result
    (?d)*.o
  '';
}
