# ---- 后端镜像：多阶段构建（Maven 编译 -> JRE 运行） ----
FROM maven:3.9-eclipse-temurin-17 AS build
WORKDIR /build
# 容器内走阿里云镜像，避免跨境拉包超时
COPY deploy/maven-settings.xml /root/.m2/settings.xml
# 先只拷 pom，利用镜像层缓存依赖
COPY backend/pom.xml .
RUN mvn -B -q --no-transfer-progress dependency:go-offline
COPY backend/src ./src
RUN mvn -B -q --no-transfer-progress -DskipTests package

FROM eclipse-temurin:17-jre
WORKDIR /app
ENV TZ=Asia/Shanghai \
    JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=75"
RUN mkdir -p /app/data/uploads
COPY --from=build /build/target/dispatch-backend.jar app.jar
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]
