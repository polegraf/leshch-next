#!/bin/bash
# Постеры для видео + пережатие тяжёлых видео и картинок в R2 (portfolio-media).
# Ключи файлов не меняются, база Supabase не трогается.
#
#   bash scripts/optimize-media.sh          — всё делает локально, ничего не заливает
#   bash scripts/optimize-media.sh upload   — то же + заливка изменённого в R2
#
# Нужно один раз: brew install ffmpeg pngquant  и  npx wrangler login
# Оригиналы остаются в ~/leshch-media/orig — это бэкап.

set -u
BASE="https://pub-1d609b9fa58348d39ec4c351d671a989.r2.dev"
BUCKET="portfolio-media"
WORK="$HOME/leshch-media"
MODE="${1:-dry}"
MAX_SIDE=2400

for bin in ffmpeg ffprobe pngquant sips curl; do
  command -v "$bin" >/dev/null 2>&1 || { echo "Нет $bin. Поставь: brew install ffmpeg pngquant"; exit 1; }
done

mkdir -p "$WORK/orig" "$WORK/out"
cd "$WORK" || exit 1
touch changed.txt report.txt done.txt

echo "Собираю список медиа с сайта..."
for p in "" brands-for-sale shop photography ux-ui; do
  curl -s "https://www.leshch.com/$p"
done | grep -oE 'pub-1d609b9fa58348d39ec4c351d671a989\.r2\.dev/[A-Za-z0-9._-]+' \
  | sed 's#.*r2\.dev/##' | grep -v '\.poster\.jpg$' | sort -u > keys.txt
echo "Файлов: $(wc -l < keys.txt | tr -d ' ')"

size() { stat -f%z "$1" 2>/dev/null || echo 0; }

keep_if_smaller() {
  local k="$1" o n
  o=$(size "orig/$k"); n=$(size "out/$k")
  if [ "$n" -gt 0 ] && [ "$n" -lt $(( o * 85 / 100 )) ]; then
    echo "$k" >> changed.txt
    printf "%-40s %8s KB -> %8s KB\n" "$k" $((o/1024)) $((n/1024)) | tee -a report.txt
  else
    rm -f "out/$k"
  fi
}

shrink_if_big() {
  local f="$1" w h
  w=$(sips -g pixelWidth "$f" | awk '/pixelWidth/{print $2}')
  h=$(sips -g pixelHeight "$f" | awk '/pixelHeight/{print $2}')
  if [ "${w:-0}" -gt $MAX_SIDE ] || [ "${h:-0}" -gt $MAX_SIDE ]; then
    sips -Z $MAX_SIDE "$f" >/dev/null
  fi
}

while read -r k; do
  [ -z "$k" ] && continue
  grep -qxF "$k" done.txt && continue
  if [ ! -s "orig/$k" ]; then
    sleep 1
    curl -sf --retry 6 --retry-delay 5 --retry-all-errors -o "orig/$k" "$BASE/$k" || { rm -f "orig/$k"; echo "Не скачался: $k"; continue; }
  fi
  ext=$(echo "${k##*.}" | tr 'A-Z' 'a-z')
  case "$ext" in
    mp4|mov|m4v)
      poster="${k%.*}.poster.jpg"
      if [ ! -s "out/$poster" ]; then
        ffmpeg -v error -y -i "orig/$k" -frames:v 1 -vf "scale='min(1080,iw)':-2" -q:v 3 "out/$poster" \
          && echo "$poster" >> changed.txt && echo "poster  $poster" | tee -a report.txt
      fi
      ffmpeg -v error -y -i "orig/$k" -map 0:v:0 -map '0:a:0?' \
        -vf "scale='min(1080,iw)':-2:flags=lanczos" \
        -c:v libx264 -preset slow -crf 26 -profile:v high -pix_fmt yuv420p \
        -c:a aac -b:a 128k -movflags +faststart -f mp4 "out/$k" \
        && keep_if_smaller "$k"
      ;;
    png)
      cp "orig/$k" "out/$k.tmp.png"
      shrink_if_big "out/$k.tmp.png"
      pngquant --quality=75-95 --strip --force --output "out/$k" "out/$k.tmp.png" 2>/dev/null \
        || mv "out/$k.tmp.png" "out/$k"
      rm -f "out/$k.tmp.png"
      keep_if_smaller "$k"
      ;;
    jpg|jpeg)
      [ "$(size "orig/$k")" -lt 409600 ] && continue
      cp "orig/$k" "out/$k"
      shrink_if_big "out/$k"
      sips -s format jpeg -s formatOptions 82 "out/$k" >/dev/null
      keep_if_smaller "$k"
      ;;
  esac
  echo "$k" >> done.txt
done < keys.txt

echo
echo "Не скачалось: $(comm -23 <(sort -u keys.txt) <(sort -u done.txt) | wc -l | tr -d ' '). Изменено файлов: $(sort -u changed.txt | wc -l | tr -d ' '). Отчёт: $WORK/report.txt, результат: $WORK/out"

if [ "$MODE" != "upload" ]; then
  echo "Проверь out/ глазами, потом запусти с аргументом upload."
  exit 0
fi

while read -r k; do
  [ -z "$k" ] && continue
  case "$(echo "${k##*.}" | tr 'A-Z' 'a-z')" in
    mp4|mov|m4v) ct="video/mp4" ;;
    png) ct="image/png" ;;
    jpg|jpeg) ct="image/jpeg" ;;
    *) continue ;;
  esac
  echo "R2 <- $k"
  npx wrangler r2 object put "$BUCKET/$k" --file "out/$k" --content-type "$ct" \
    --cache-control "public, max-age=31536000" --remote >/dev/null || echo "Ошибка заливки: $k"
done < <(sort -u changed.txt)
echo "Готово."
