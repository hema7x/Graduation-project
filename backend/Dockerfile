FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /app
COPY pom.xml .
COPY src src
# The cache keeps the downloaded libraries, so a build after a lost connection continues where it stopped.
# The tests need MySQL, so they run outside Docker.
RUN --mount=type=cache,target=/root/.m2 \
    mvn -B -q package -DskipTests -Daether.connector.http.retryHandler.count=10 && mv target/*.jar app.jar

FROM eclipse-temurin:21-jre
RUN useradd --create-home app && mkdir /data && chown app /data
USER app
WORKDIR /app
COPY --from=build /app/app.jar .
ENV UPLOAD_DIR=/data/uploads
EXPOSE 8088
# The copies of online photos are kept in the temporary folder, which the AI service must see too.
CMD ["java", "-Djava.io.tmpdir=/data", "-jar", "app.jar"]
