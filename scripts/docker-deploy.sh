#!/usr/bin/env sh
# Triển khai một môi trường bằng Docker trên máy chủ của nhóm (QD-11, QD-13).
# Chạy trong thư mục checkout của môi trường đó: sh scripts/docker-deploy.sh
# Dừng lại nếu nhánh không khớp môi trường (production, demo: main; staging: staging),
# nếu thư mục có thay đổi chưa commit, hoặc nếu production chưa có Supabase.
set -eu

cd "$(dirname "$0")/.."

fail() { echo "docker-deploy: $1" >&2; exit 1; }

[ -f .env ] || fail "không có file .env trong $(pwd). Mẫu ở README mục \"Triển khai bằng Docker\"."

# Đọc một biến từ .env (dòng cuối cùng thắng, bỏ dấu nháy bao ngoài).
env_get() { sed -n "s/^$1=//p" .env | tail -n 1 | sed -e 's/^"\(.*\)"$/\1/' -e "s/^'\(.*\)'$/\1/"; }

APP_ENV=$(env_get APP_ENV)
case "$APP_ENV" in
  production|demo) want=main ;;
  staging) want=staging ;;
  *) fail "APP_ENV trong .env phải là production, staging hoặc demo (đang là \"$APP_ENV\")." ;;
esac

branch=$(git rev-parse --abbrev-ref HEAD)
[ "$branch" = "$want" ] || fail "môi trường $APP_ENV phải build từ nhánh $want, thư mục này đang ở nhánh $branch. Dùng thư mục checkout riêng cho từng nhánh."

[ -z "$(git status --porcelain --untracked-files=no)" ] || fail "thư mục có thay đổi chưa commit; bản triển khai phải đúng code trên git."

if [ "$APP_ENV" = production ] && { [ -z "$(env_get SUPABASE_URL)" ] || [ -z "$(env_get SUPABASE_ANON_KEY)" ]; }; then
  [ "$(env_get ALLOW_LOCAL_ACCOUNTS)" = 1 ] || fail "production chưa có SUPABASE_URL, SUPABASE_ANON_KEY: người học sẽ không đồng bộ được tiến độ. Nếu cố ý chạy chế độ trên máy (AU-06), thêm ALLOW_LOCAL_ACCOUNTS=1 vào .env."
fi

git pull --ff-only
echo "docker-deploy: build $APP_ENV từ $branch @ $(git rev-parse --short HEAD)"
docker compose up -d --build
docker compose ps
