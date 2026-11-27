# ---- 后端镜像：多阶段构建（Maven 编译 -> JRE 运行） ----
FROM maven:3.9-eclipse-temurin-17 AS build
WORKDIR /build
# 先只拷 pom，利用镜像层缓存依赖
COPY backend/pom.xml .
RUN mvn -B -q dependency:go-offline
COPY backend/src ./src
RUN mvn -B -q -DskipTests package

FROM eclipse-temurin:17-jre
WORKDIR /app
ENV TZ=Asia/Shanghai
COPY --from=build /build/target/dispatch-backend.jar app.jar
RUN mkdir -p /app/data/uploads
EXPOSE 8080
ENTRYPOINT ["java", "-XX:MaxRAMPercentage=75", "-jar", "app.jar"]
