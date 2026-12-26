FROM eclipse-temurin:21-jre-jammy@sha256:c49679030e6d840bd2ec87f6f0fe4bef44f788db4b80128c2b09f71563aa1a7f

WORKDIR /opt/access
RUN mkdir -p data logs && chown 10001:10001 data logs
COPY target/app-all.jar target/app-all.jar
COPY scripts/init-db.sh scripts/init.sql scripts/

USER 10001:10001
RUN bash ./scripts/init-db.sh

ENTRYPOINT ["java", "-jar", "target/app-all.jar"]
