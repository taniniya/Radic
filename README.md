# Radic (iOS)

TaniRadio の iOS 版プレーヤー。Android 版 Radic と同じ機能：

- ストリーミング再生（バックグラウンド再生対応）
- ロック画面・コントロールセンターに再生中表示（曲名・アーティスト・ジャケット、音量ボタン操作）
- 再生/消音ボタン、曲のダウンロード（共有シートから保存）、全体停止/全体再開
- 横画面レイアウト対応
- 接続先は自動判定（radio.taniniya.f5.si → Tailscale → LAN）。「RADIC」タップで手動指定も可

## ビルド

GitHub Actions（Build unsigned IPA）が未署名 IPA を Release v1.0 に公開する。
インストールは SideStore / AltStore / TrollStore 経由。
