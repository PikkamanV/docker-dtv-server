# docker-dtv-server

![docker-dtv-serverを立ち上げた時のスクリーンショット](./screenshot.webp)

Dockerで構築するMirakurun + EDCB + KonomiTVなTV視聴・録画環境

## 技術スタック

- [Mirakurun](https://github.com/Chinachu/Mirakurun)
- [kazuki0824/recisdb-rs](https://github.com/kazuki0824/recisdb-rs)
- [tsukumijima/ISDBScanner](https://github.com/tsukumijima/ISDBScanner)
- [xtne6f/EDCB](https://github.com/xtne6f/EDCB)
- [EDCB_Material_WebUI](https://github.com/EMWUI/EDCB_Material_WebUI)
- [BonDriver_LinuxMirakc](https://github.com/matching/BonDriver_LinuxMirakc)
- [KonomiTV](https://github.com/tsukumijima/KonomiTV)
- [Docker](https://www.docker.com/)

## Getting Started

### 前提条件

- ホストPC上に以下のものが必要です：
  - Docker
  - px4_drvなどのチューナードライバ
- ホストOSはUbuntu 24.04 LTSを想定しています。

### インストール

#### recisdb 

```bash
wget https://github.com/kazuki0824/recisdb-rs/releases/download/1.2.3/recisdb_1.2.3-1_amd64.deb
sudo apt install ./recisdb_1.2.3-1_amd64.deb
rm ./recisdb_1.2.3-1_amd64.deb
```

#### ISDBScanner

```bash
sudo wget https://github.com/tsukumijima/ISDBScanner/releases/download/v1.3.2/isdb-scanner -O /usr/local/bin/isdb-scanner
sudo chmod +x /usr/local/bin/isdb-scanner

isdb-scanner --exclude-pay-tv ./scanned/
```

#### Mirakurun

```bash
cp ./scanned/Mirakurun/tuners.yml ./mirakurun/conf
cp ./scanned/Mirakurun/channels.yml ./mirakurun/conf
```

#### EDCB

```bash
cp ./EDCB/edcb/Common.ini.example ./EDCB/edcb/Common.ini
cp ./EDCB/edcb/EpgDataCap_Bon.ini.example ./EDCB/edcb/EpgDataCap_Bon.ini
cp ./EDCB/edcb/EpgTimerSrv.ini.example ./EDCB/edcb/EpgTimerSrv.ini
cp ./EDCB/edcb/RecName_Macro.so.ini.example ./EDCB/edcb/RecName_Macro.so.ini
cp ./scanned/EDCB-Wine/BonDriver_mirakc\(BonDriver_mirakc\).ChSet4.txt ./EDCB/edcb/Setting/BonDriver_LinuxMirakc\(LinuxMirakc\).ChSet4.txt
cp ./scanned/EDCB-Wine/BonDriver_mirakc_S\(BonDriver_mirakc\).ChSet4.txt ./EDCB/edcb/Setting/BonDriver_LinuxMirakc_S\(LinuxMirakc\).ChSet4.txt
cp ./scanned/EDCB-Wine/BonDriver_mirakc_T\(BonDriver_mirakc\).ChSet4.txt ./EDCB/edcb/Setting/BonDriver_LinuxMirakc_T\(LinuxMirakc\).ChSet4.txt
cp ./scanned/EDCB-Wine/ChSet5.txt ./EDCB/edcb/Setting/ChSet5.txt
```

EpgTimerSrv.iniの以下の項目はお使いのチューナーに合わせて変更してください。

```ini
[BonDriver_LinuxMirakc.so]
Count=0    ; チューナー数
GetEpg=0
EPGCount=0 ; EPG取得に使用するチューナー数
Priority=0

[BonDriver_LinuxMirakc_T.so] ; 地デジ
Count=4
GetEpg=1
EPGCount=2
Priority=1
[BonDriver_LinuxMirakc_S.so] ; BS/CS
Count=4
GetEpg=1
EPGCount=2
Priority=2
```

このブランチの compose.yaml では録画ファイルを `/mnt/sdb1/raw_videos/raw_videos`、録画情報を `/mnt/sdb1/raw_videos/raw_videos_info` に保存します。必要に応じて edcb サービスのボリューム設定を変更してください。

```yaml
      - type: bind
        source: "/mnt/sdb1/raw_videos/raw_videos" # ここを変更
        target: "/record"
      - type: bind
        source: "/mnt/sdb1/raw_videos/raw_videos_info" # ここを変更
        target: "/record_info"
```

#### KonomiTV

KonomiTV用に`KonomiTV`ディレクトリ以下にconfig.yamlを作成してください。

```bash
cp ./KonomiTV/config.example.yaml ./KonomiTV/config.yaml
```


#### 起動

設定が完了したら、以下のコマンドでDockerイメージをビルドし、コンテナを起動します：

```bash
docker compose up -d
```

### 録画先ストレージのメンテナンス

録画先 HDD の移行や容量整理を行う場合は、EDCB の予約情報と KonomiTV の録画済み DB を保護するため、先に KonomiTV と EDCB を停止して状態をバックアップします。

```bash
scripts/record-storage-maintenance.sh prepare
```

新しい録画先へコピーする場合は、削除を伴わない `copy` を使います。コピー後に `compose.yaml` と `KonomiTV/config.yaml` の録画先パスを更新してください。

```bash
scripts/record-storage-maintenance.sh copy /new/path/raw_videos /new/path/raw_videos_info
scripts/record-storage-maintenance.sh check /new/path/raw_videos /new/path/raw_videos_info
scripts/record-storage-maintenance.sh start /new/path/raw_videos /new/path/raw_videos_info
```

`check` は `Reserve.txt` / `EpgAutoAdd.txt` などの EDCB 状態ファイルと録画先ディレクトリを確認し、未マウントで空のディレクトリに見える場合は起動を止めます。

## 紹介記事

fork元の紹介記事はこちら

[Dockerで構築！ミニPC + PX-W3U4でお手軽自宅録画サーバー](https://zenn.dev/nunawa/articles/ecb9ef2e237532)

## ライセンス

docker-dtv-serverは、MITライセンスのもとで公開されています。
