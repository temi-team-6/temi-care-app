#!/usr/bin/env bash
# 웹 버전(iPad 사파리 등)을 빌드해 서버 저장소의 server/app/static/app 에 넣는다.
# 서버가 /app/ 에서 내보내고, 앱은 열린 서버의 /api 를 쓴다(같은 주소라 따로 설정할 것 없음).
#   tools/build_web.sh [서버 저장소 경로, 기본 ../temi-app-server]
# canvaskit 폴더는 넣지 않는다: 브라우저가 구글 CDN(gstatic)에서 받는다(인터넷 필요).
set -euo pipefail
cd "$(dirname "$0")/.."
SERVER="${1:-../temi-app-server}"
DEST="$SERVER/server/app/static/app"
flutter build web --release --base-href /app/
rm -rf "$DEST" && mkdir -p "$DEST"
(cd build/web && tar cf - --exclude=./canvaskit .) | tar xf - -C "$DEST"
echo "copied to $DEST ($(du -sh "$DEST" | cut -f1))"
