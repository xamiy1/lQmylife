#!/usr/bin/env bash
set -e

echo "تحديث الحزم..."
pkg update -y && pkg upgrade -y

echo "تثبيت Node.js و OpenJDK 17 و Gradle..."
pkg install -y nodejs openjdk-17 gradle

echo "تم التثبيت بنجاح."
echo "لتشغيل خادم بناء APK المحلي:"
echo "  node local-server/server.js"
echo "ثم افتح المتصفح على:"
echo "  http://127.0.0.1:3000"
