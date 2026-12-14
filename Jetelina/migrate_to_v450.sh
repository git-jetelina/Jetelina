#!/usr/bin/env bash
set -euo pipefail

# 1. 実行場所の安全チェック（app/resources と routes.jl があるか）
if [ ! -d "app/resources" ] || [ ! -f "routes.jl" ]; then
    echo "エラー: Jetelinaのルートディレクトリ（routes.jl と app/ がある場所）で実行してください。"
    exit 1
fi

echo "=== Jetelina v4.5.0 新ディレクトリツリーへの移行を開始します ==="
echo "※ 事前に VS Code で新しいブランチ（例: release/v4.5.0）に切り替えていることを確認してください。"
read -p "続行しますか？ (y/N): " confirm
if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
    echo "中止しました。"
    exit 0
fi

# ---------------------------------------------------------
# 2. 新しいディレクトリ構成の作成 (mkdir)
# ---------------------------------------------------------
echo "[1/3] 新しいディレクトリツリーを作成中..."
mkdir -p config \
         core \
         src/server/controllers \
         src/engine/db_adapters \
         src/ai_factory/generators \
         data/models \
         data/dictionaries \
         data/repo \
         data/logs \
         workspace/generated/apis \
         workspace/generated/adapters \
         workspace/generated/ui \
         test/legacy

# Git管理用の空ディレクトリ保持ファイル
touch data/logs/.gitkeep \
      workspace/generated/apis/.gitkeep \
      workspace/generated/adapters/.gitkeep \
      workspace/generated/ui/.gitkeep

# ---------------------------------------------------------
# 3. 現状プログラム・資産の新ツリーへの移動 (mv)
# ---------------------------------------------------------
echo "[2/3] 既存ファイルを新ツリーへ移動中..."

# コアエンジン層
mv app/resources/ApiAccessCounter.jl \
   app/resources/ApiSqlListManager.jl \
   app/resources/ConfigManager.jl \
   app/resources/DBDataController.jl \
   app/resources/InitApiSqlListManager.jl \
   app/resources/InitConfigManager.jl \
   app/resources/JAiE5ChatController.jl \
   app/resources/JFiles.jl \
   app/resources/JLog.jl \
   app/resources/JMessage.jl \
   app/resources/JTimer.jl \
   app/resources/LogFileRotator.jl \
   app/resources/SQLAnalyzer.jl \
   app/resources/TimerExecuter.jl \
   src/engine/

# DBアダプタ層（旧 libs/）
if [ -d "app/resources/libs" ] && [ "$(ls -A app/resources/libs)" ]; then
    mv app/resources/libs/* src/engine/db_adapters/
fi

# Web・サーバー層
mv app/resources/JSession.jl src/server/session.jl
mv app/resources/FileUploadController.jl \
   app/resources/GetDataController.jl \
   app/resources/PostDataController.jl \
   src/server/controllers/
mv routes.jl src/server/router.jl

# 設定・モデル・辞書・データ・ログの分離
mv app/resources/config/JetelinaConfig.cnf config/

mv app/resources/config/model_quantized.onnx \
   app/resources/config/special_tokens_map.json \
   app/resources/config/tokenizer.json \
   app/resources/config/tokenizer_config.json \
   app/resources/config/base.jdic* \
   data/models/

if [ "$(ls -A app/resources/config)" ]; then
    mv app/resources/config/* data/dictionaries/
fi

if [ -d "app/resources/repo" ] && [ "$(ls -A app/resources/repo)" ]; then
    mv app/resources/repo/* data/repo/
fi

if [ -d "app/resources/log" ] && [ "$(ls -A app/resources/log)" ]; then
    mv app/resources/log/* data/logs/
fi

# テストファイルの統合
if [ -d "app/resources/tests" ] && [ "$(ls -A app/resources/tests)" ]; then
    mv app/resources/tests/* test/
fi
if [ -d "test/testprg" ]; then
    mv test/testprg test/legacy/
fi

# ---------------------------------------------------------
# 4. 旧ツリー・Genie遺物の削除 (rm -rf)
# ---------------------------------------------------------
echo "[3/3] 旧ツリーおよびGenie関連ファイルを削除中..."

rm -rf app db config/env config/initializers bootstrap.jl
rm -f bin/repl* bin/runtask* bin/server* bin/nohup.out
rm -rf public/css/genie public/js/genie public/img/genie public/favicon.genie_ico public/welcome.html
rm -f jetelina_tree.txt test.csv

echo "=== 移行完了！ ==="
echo "VS Code のソース管理パネルから、ツリー再編の初回コミットを行ってください。"
