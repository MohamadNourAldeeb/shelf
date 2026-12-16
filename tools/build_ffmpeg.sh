#!/usr/bin/env bash
# A small ffmpeg for "Convert and trim" (George, 0.4.6), built only with what
# Shelf runs: MP3/M4A/GIF out, H.264/HEVC/VP8/VP9 + AAC/Opus/Vorbis/MP3 in,
# stream copy for trims. About 9 MB (3–4 MB zipped) instead of ~200 MB.
# Android does not need this: youtubedl-android already ships ffmpeg.
#
#   tools/build_ffmpeg.sh win64 out/   -> out/ffmpeg.exe (cross, mingw-w64)
#   tools/build_ffmpeg.sh linux out/   -> out/ffmpeg     (for tests)
#
# Needs: gcc (or x86_64-w64-mingw32-gcc), make, nasm, curl.
set -euo pipefail
TARGET=${1:-win64}
OUT=$(mkdir -p "${2:-out}" && cd "${2:-out}" && pwd)
FFMPEG_VER=7.1.1
LAME_VER=3.100
WORK=$(mktemp -d)
PREFIX=$WORK/prefix
cd "$WORK"

# FFMPEG_TARBALL / LAME_TARBALL: use local source archives instead.
if [ -n "${FFMPEG_TARBALL:-}" ]; then
  mkdir ff && tar xf "$FFMPEG_TARBALL" -C ff --strip-components=1
else
  mkdir ff && curl -fsSL "https://codeload.github.com/FFmpeg/FFmpeg/tar.gz/refs/tags/n$FFMPEG_VER" | tar xz -C ff --strip-components=1
fi
if [ -n "${LAME_TARBALL:-}" ]; then cp "$LAME_TARBALL" lame.tgz; else
  curl -fsSL "https://sourceforge.net/projects/lame/files/lame/$LAME_VER/lame-$LAME_VER.tar.gz/download" -o lame.tgz
fi
mkdir lame && tar xzf lame.tgz -C lame --strip-components=1

LAME_HOST=()
FF_CROSS=()
EXE=ffmpeg
if [ "$TARGET" = win64 ]; then
  LAME_HOST=(--host=x86_64-w64-mingw32)
  FF_CROSS=(--enable-cross-compile --arch=x86_64 --target-os=mingw32
            --cross-prefix=x86_64-w64-mingw32- --extra-ldflags=-static)
  EXE=ffmpeg.exe
fi

(cd lame &&
  ./configure "${LAME_HOST[@]}" --prefix="$PREFIX" --disable-shared --enable-static \
    --disable-frontend --disable-decoder --disable-gtktest >/dev/null &&
  make -j"$(nproc)" >/dev/null && make install >/dev/null)

cd ff
./configure "${FF_CROSS[@]}" \
  --prefix="$PREFIX" --pkg-config-flags=--static \
  --extra-cflags="-I$PREFIX/include" --extra-ldflags="-L$PREFIX/lib" \
  --disable-everything --disable-autodetect --disable-network --disable-doc \
  --disable-ffplay --disable-ffprobe --disable-debug --disable-shared --enable-static \
  --enable-ffmpeg --enable-avfilter --enable-swscale --enable-swresample \
  --enable-libmp3lame \
  --enable-protocol=file,pipe \
  --enable-demuxer=mov,matroska,mp3,aac,ogg,flac,wav,flv,mpegts,image2,mjpeg,image_jpeg_pipe,image_png_pipe \
  --enable-muxer=mp4,ipod,mov,mp3,ogg,opus,webm,matroska,gif,image2,image2pipe,adts,wav,null \
  --enable-decoder=h264,hevc,vp8,vp9,mpeg4,aac,aac_latm,mp3,mp3float,opus,vorbis,flac,ac3,eac3,pcm_s16le,mjpeg,png \
  --enable-encoder=libmp3lame,aac,gif,mjpeg,pcm_s16le \
  --enable-parser=h264,hevc,aac,aac_latm,mpegaudio,opus,vorbis,vp8,vp9,mjpeg,png,flac,ac3 \
  --enable-bsf=aac_adtstoasc,h264_mp4toannexb,hevc_mp4toannexb,vp9_superframe,extract_extradata,null \
  --enable-filter=aresample,aformat,anull,atrim,asetpts,scale,fps,palettegen,paletteuse,split,format,null,trim,setpts,copy,crop,pad \
  >/dev/null
make -j"$(nproc)" >/dev/null
cp "$EXE" "$OUT/"
"${STRIP:-$( [ "$TARGET" = win64 ] && echo x86_64-w64-mingw32-strip || echo strip)}" "$OUT/$EXE"
ls -l "$OUT/$EXE"
rm -rf "$WORK"
