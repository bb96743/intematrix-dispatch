@echo off
REM 用法：在 cmd 中执行 scripts\dev-env.bat
set JAVA_HOME=F:\dev\jdk-17.0.21.1+2
set ANDROID_HOME=F:\dev\android-sdk
set ANDROID_SDK_ROOT=F:\dev\android-sdk
set FLUTTER_HOME=F:\dev\flutter
set MAVEN_HOME=F:\dev\apache-maven-3.9.9
set FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn
set PUB_HOSTED_URL=https://pub.flutter-io.cn
set PATH=%JAVA_HOME%\bin;%MAVEN_HOME%\bin;%FLUTTER_HOME%\bin;%ANDROID_HOME%\platform-tools;%PATH%
echo JAVA_HOME=%JAVA_HOME%
java -version
