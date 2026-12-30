#!/bin/bash
# foto.sh NAME : Bild der USB-Webcam (nie die eingebaute Kamera)
V=$(for d in /sys/class/video4linux/*; do grep -q "GENERAL WEBCAM" $d/name && [ $(cat $d/index) = 0 ] && basename $d; done | head -1); [ -n "$V" ] || { echo keine Webcam; exit 1; }
timeout 15 ffmpeg -loglevel error -y -f v4l2 -video_size 640x480 -i /dev/$V -vf "select=gte(n\,25)" -frames:v 1 "${FOTOS:-/tmp}/$1.jpg"
