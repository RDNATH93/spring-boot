# ==========================================
# Stage 1: Build and Extract Layers
# ==========================================
FROM eclipse-temurin:25-jdk-alpine AS builder
WORKDIR /build

# 1. Copy Maven wrapper and pom.xml to cache dependencies
COPY .mvn/ .mvn
COPY mvnw pom.xml ./
RUN chmod +x mvnw

# 2. Download dependencies (cached unless pom.xml changes)
RUN ./mvnw dependency:go-offline

# 3. Build the executable JAR
COPY src ./src
RUN ./mvnw clean package -DskipTests

# 4. Extract layers using Spring Boot 4's modern jarmode=tools
# Excludes *-plain.jar so wildcard expansion never fails
RUN JAR_FILE=$(ls target/*.jar | grep -v '\-plain\.jar$' | head -n 1) && \
    java -Djarmode=tools -jar "$JAR_FILE" extract --layers --launcher --destination extracted

# ==========================================
# Stage 2: Final Lightweight Runtime Image
# ==========================================
FROM eclipse-temurin:25-jre-alpine
WORKDIR /app

# Create a non-root system user for GKE security compliance
RUN addgroup -S spring && adduser -S spring -G spring

# 5. Copy extracted layers in order from least to most frequently changed
COPY --from=builder /build/extracted/dependencies/ ./
COPY --from=builder /build/extracted/spring-boot-loader/ ./
COPY --from=builder /build/extracted/snapshot-dependencies/ ./
COPY --from=builder /build/extracted/application/ ./

# Switch to non-root user
USER spring:spring

EXPOSE 8080

# 6. Run with container-aware memory limits for GKE
ENTRYPOINT ["java", "-XX:+UseContainerSupport", "-XX:MaxRAMPercentage=75.0", "org.springframework.boot.loader.launch.JarLauncher"]
