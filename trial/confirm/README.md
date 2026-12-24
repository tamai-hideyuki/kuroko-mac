# お試し：確認の出方

[実機で確かめたこと](../../docs/verified-on-mac.md)の1を確かめるためのサーバー。Macには何もしない。終わったら `trial/` ごと消す。

```sh
npm install
npm test
npm run --silent config
```

最後のコマンドが、Claudeデスクトップアプリの設定に足す内容を表示する（設定ファイルは書き換えない）。
