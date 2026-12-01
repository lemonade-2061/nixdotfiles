# kit-vpn.nix — KIT Remote-VPN (Fortinet SSL-VPN) を openfortivpn で使うモジュール
#
# 使い方:
#   configuration.nix の imports に追加するだけ:
#     imports = [ ./kit-vpn.nix ];
#
# なぜ openfortivpn か:
#   - 公式FortiClientのLinux版は nixpkgs に無い(プロプライエタリ配布)
#   - openfortivpn は FortiGate の SSL-VPN プロトコル互換のOSS実装で、
#     KITのように「ユーザ名+パスワード認証・証明書なし」の構成ならこれで十分
#   - ppp ベースで tun デバイスを作るだけなので軽い

{ config, pkgs, ... }:

{
  environment.systemPackages = [ pkgs.openfortivpn ];

  # 接続設定を /etc/openfortivpn/kit として宣言的に配置する。
  # environment.etc を使う理由:
  #   設定ファイルも Nix 管理下に置けば、再インストールしても
  #   configuration.nix から丸ごと再現できる(NixOSの旨味)。
  environment.etc."openfortivpn/kit" = {
    text = ''
      host = ras2.kanazawa-it.ac.jp
      port = 10443
      username = a1502972
      set-dns = 0
      pppd-ipparam = kit
    '';
    # set-dns = 0 の理由:
    #   openfortivpn は /etc/resolv.conf に直接書き込むが、このマシンの
    #   名前解決は systemd-resolved なので無視される。すると自宅ルーターの
    #   DNS64 が学内ホストを 64:ff9b:: の IPv6 で返し、通信がVPN外に出て
    #   学外扱いで弾かれる。DNS は下の /etc/ppp/ip-up で resolved に登録する。
    # pppd-ipparam = kit は ip-up 側で「KIT VPN の ppp か」を見分けるための目印。
    # ⚠ username の aXXXXXXX は自分の「a + 学籍番号」に書き換えて。
    #
    # ⚠ password はここに書かないこと。
    #   Nixストア(/nix/store)は全ユーザーが読める world-readable なので、
    #   平文パスワードを .nix に書くとシステム全員に漏れる。
    #   接続時に毎回プロンプトで入力するのが一番安全。
    mode = "0644";
  };

  # pppd がリンク確立時に root で呼ぶフック。引数は
  #   $1=インターフェース名 ... $6=ipparam
  # 学内ドメインの問い合わせだけを ppp 側の学内DNSに流す(split DNS)。
  # リンクが消えれば resolved 側の設定も消えるので ip-down は不要。
  environment.etc."ppp/ip-up" = {
    mode = "0755";
    text = ''
      #!${pkgs.runtimeShell}
      [ "$6" = kit ] || exit 0
      ${pkgs.systemd}/bin/resolvectl dns "$1" 202.13.160.200 202.13.160.222
      ${pkgs.systemd}/bin/resolvectl domain "$1" '~kanazawa-it.ac.jp'
    '';
  };

  # openfortivpn は tun デバイスを作るため root 権限が要る。
  # 毎回 sudo でもいいけど、sudo ルールを絞っておくと
  # 「VPN接続コマンドだけはパスワード無しで実行可」にできて楽。
  # (不要ならこのブロックごと消してOK。その場合は普通に sudo で叩く)
  security.sudo.extraRules = [{
    users = [ "lemonade" ];   # ← 自分のNixOS上のユーザ名に変更
    commands = [{
      command = "${pkgs.openfortivpn}/bin/openfortivpn -c /etc/openfortivpn/kit";
      options = [ "NOPASSWD" ];
    }];
  }];
}
