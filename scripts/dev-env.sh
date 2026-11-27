#!/usr/bin/env bash
# 用法：source scripts/dev-env.sh
# 为当前终端注入本项目所需的工具链路径（Windows + Git Bash 环境）

export JAVA_HOME="/f/dev/jdk-17.0.21.1+2"
export ANDROID_HOME="/f/dev/android-sdk"
export ANDROID_SDK_ROOT="/f/dev/android-sdk"
export FLUTTER_HOME="/f/dev/flutter"
export MAVEN_HOME="/f/dev/apache-maven-3.9.9"

# Flutter 国内镜像（pub 依赖与 SDK 产物）
export FLUTTER_STORAGE_BASE_URL="https://storage.flutter-io.cn"
export PUB_HOSTED_URL="https://pub.flutter-io.cn"

export PATH="$JAVA_HOME/bin:$MAVEN_HOME/bin:$FLUTTER_HOME/bin:$ANDROID_HOME/platform-tools:$PATH"

echo "JAVA:    $(java -version 2>&1 | head -1)"
echo "MAVEN:   $($MAVEN_HOME/bin/mvn -v 2>/dev/null | head -1)"
echo "FLUTTER: $($FLUTTER_HOME/bin/flutter --version 2>/dev/null | head -1)"
echo "ANDROID: $ANDROID_HOME"
