# syntax=docker/dockerfile:1
# --- Stage 1: build ---
# Build sobre glibc (Ubuntu 22.04): los plugins nativos de protoc/grpc-java no corren en musl (Alpine).
FROM eclipse-temurin:21-jdk-jammy AS build
WORKDIR /workspace

COPY mvnw ./
COPY .mvn ./.mvn
COPY pom.xml lombok.config ./
COPY domain ./domain
COPY infrastructure ./infrastructure
COPY application ./application
# XSD de ISO 20022 (y contratos BIAN): el modulo iso20022 los copia al classpath desde contracts/.
COPY contracts ./contracts
COPY coverage-report ./coverage-report

# Empaqueta el jar ejecutable sin correr tests en la imagen (los tests corren en CI).
RUN chmod +x mvnw && ./mvnw -q -pl application/app-service -am clean package -DskipTests

# --- Stage 2: runtime (non-root) ---
FROM eclipse-temurin:21-jre-alpine AS runtime
WORKDIR /app

# Aplica los parches de seguridad de Alpine publicados despues de la imagen base (Trivy HIGH/CRITICAL).
RUN apk upgrade --no-cache

RUN addgroup -S app && adduser -S app -G app
COPY --from=build /workspace/application/app-service/target/*.jar app.jar
USER app

EXPOSE 8080
ENV JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=75.0"
ENTRYPOINT ["java", "-jar", "app.jar"]
