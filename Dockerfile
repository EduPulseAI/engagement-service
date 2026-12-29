# syntax=docker/dockerfile:1
# edupulse-common is built from source, passed in as a named build context:
#   docker build --build-context common=../common .
FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /common
COPY --from=common pom.xml .
COPY --from=common src/main/avro src/main/avro
WORKDIR /build
COPY pom.xml .
COPY src src
# The Maven cache is shared by all EduPulse services, so only one build uses it at a time
RUN --mount=type=cache,id=edupulse-m2,target=/root/.m2,sharing=locked \
    (cd /common && mvn -B -ntp -q -DskipTests install) \
    && mvn -B -ntp -q -DskipTests package \
    && mv target/*.jar app.jar \
    && java -Djarmode=tools -jar app.jar extract --layers --destination extracted

FROM eclipse-temurin:21-jre-jammy
WORKDIR /app
RUN useradd --system --uid 10001 app
COPY --from=build /build/extracted/dependencies/ ./
COPY --from=build /build/extracted/spring-boot-loader/ ./
COPY --from=build /build/extracted/snapshot-dependencies/ ./
COPY --from=build /build/extracted/application/ ./
USER app
ENV JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=75"
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]
