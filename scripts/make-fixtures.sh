#!/bin/bash
# テスト用の動画を ffmpeg で作る。描いた時刻と座標が、テストに書かれた正解になる。
set -euo pipefail
cd "$(dirname "$0")/../Tests/FlickerCoreTests/Fixtures"

make() { ffmpeg -v error -y "${@:3}" -pix_fmt yuv420p -c:v libx264 "$1" ; echo "$1: $2"; }

# 静止した画面の代わり。細かい模様と文字程度の線を含む
screen="color=c=0xF0F0F0:s=640x400:r=30:d=5,noise=alls=12:all_seed=7:allf=0,drawgrid=w=40:h=20:c=gray"

make notification-and-menu.mp4 "1.0-2.0秒 右上に通知、3.0秒 左上にメニュー" -f lavfi -i "$screen,\
drawbox=x=440:y=20:w=180:h=60:c=navy:t=fill:enable='gte(t,1)*lt(t,2)',\
drawbox=x=20:y=30:w=120:h=160:c=white:t=fill:enable='gte(t,3)'" -crf 23

make still.mp4 "変化なし。圧縮をやや強くし、キーフレームを頻繁に入れる" -f lavfi -i "$screen" -crf 28 -g 10

make slow-fade.mp4 "1.0-3.0秒 中央がゆっくり明るくなる" -f lavfi -i "color=c=0x404040:s=640x400:r=30:d=5" \
  -f lavfi -i "color=c=0x808080:s=160x80:r=30:d=5,format=yuva420p,fade=in:st=1:d=2:alpha=1" \
  -filter_complex "overlay=240:160" -crf 23

make sparse-frames.mp4 "フレームは 0, 2.5, 4.0 秒の3枚だけ。2.5秒に右下が変わる" -f lavfi -i "$screen,\
drawbox=x=480:y=320:w=96:h=48:c=red:t=fill:enable='gte(t,2.5)',\
select='eq(n,0)+eq(n,75)+eq(n,120)'" -fps_mode vfr -crf 23

make pointer.mp4 "2秒 左にツールチップ、4秒 右上に通知、6秒 中央下が変化、8秒 全面が変化" -f lavfi -i "${screen/d=5/d=9},\
drawbox=x=100:y=200:w=120:h=24:c=yellow:t=fill:enable='gte(t,2)',\
drawbox=x=440:y=20:w=180:h=60:c=navy:t=fill:enable='gte(t,4)',\
drawbox=x=300:y=300:w=80:h=60:c=green:t=fill:enable='gte(t,6)',\
drawbox=x=0:y=0:w=640:h=400:c=gray:t=fill:enable='gte(t,8)'" -crf 23
