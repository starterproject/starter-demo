# STARTER public demo image: core + STCS + beep + STDEMO plant.
# Build from docker-build/:
#   docker build -f demo/Dockerfile -t starter-demo:local .
#
# Runtime: compose (MySQL + Grafana) or:
#   docker run --network host -e STARTER_DB_HOST=127.0.0.1 ...

ARG UBUNTU_VERSION=22.04

FROM ubuntu:${UBUNTU_VERSION} AS builder

ENV DEBIAN_FRONTEND=noninteractive \
    PKG_CONFIG_PATH=/usr/local/lib/pkgconfig \
    LD_LIBRARY_PATH=/usr/local/lib \
    PREFIX=/usr/local

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential \
        autoconf \
        automake \
        libtool \
        pkg-config \
        bison \
        flex \
        texinfo \
        libglib2.0-dev \
        libavahi-client-dev \
        libavahi-glib-dev \
        default-libmysqlclient-dev \
        libreadline-dev \
        libxml2-dev \
        libjson-glib-dev \
        libsoup-3.0-dev \
        ca-certificates \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /src

ARG STARTER_CORE_TARBALL=starter-core-0.1.0.tar.gz
ARG STARTER_CONFIGURABLE_SERVICE_TARBALL=starter-configurable-service-0.1.1.tar.gz

COPY dist/${STARTER_CORE_TARBALL} /src/tarballs/
RUN mkdir -p /src/starter-core \
    && tar -xzf "/src/tarballs/${STARTER_CORE_TARBALL}" -C /src/starter-core --strip-components=1 \
    && cd /src/starter-core \
    && ./configure --prefix="${PREFIX}" --enable-debug-server \
    && make -j"$(nproc)" \
    && make install \
    && install -d "${PREFIX}/share/glib-2.0/schemas" \
    && install -m 644 src/schemas/org.starter.gschema.xml \
        "${PREFIX}/share/glib-2.0/schemas/" \
    && glib-compile-schemas "${PREFIX}/share/glib-2.0/schemas" \
    && ldconfig

# Patched beep (peer name + --history) — copy from demo/ (synced from core/examples).
COPY demo/beep.c /src/beep.c
RUN gcc -O2 -o "${PREFIX}/bin/beep-example" /src/beep.c \
        $(pkg-config --cflags --libs starter-core gobject-2.0) \
    && ldconfig

COPY dist/${STARTER_CONFIGURABLE_SERVICE_TARBALL} /src/tarballs/
RUN mkdir -p /src/starter-configurable-service \
    && tar -xzf "/src/tarballs/${STARTER_CONFIGURABLE_SERVICE_TARBALL}" \
        -C /src/starter-configurable-service --strip-components=1 \
    && cd /src/starter-configurable-service \
    && ./configure --prefix="${PREFIX}" \
    && make -j"$(nproc)" \
    && make install \
    && ldconfig

# ---------------------------------------------------------------------------
FROM ubuntu:${UBUNTU_VERSION}

ENV DEBIAN_FRONTEND=noninteractive \
    LD_LIBRARY_PATH=/usr/local/lib \
    TZ=Europe/Rome

RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates \
        dbus \
        avahi-daemon \
        avahi-utils \
        libavahi-client3 \
        libavahi-common3 \
        libavahi-glib1 \
        libglib2.0-0 \
        libglib2.0-bin \
        libmysqlclient21 \
        libreadline8 \
        libxml2 \
        libjson-glib-1.0-0 \
        libsoup-3.0-0 \
        m4 \
        mysql-client \
        supervisor \
        tzdata \
    && ln -snf /usr/share/zoneinfo/Europe/Rome /etc/localtime \
    && echo Europe/Rome > /etc/timezone \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --system --gid 999 starter \
    && useradd --system --uid 999 --gid starter \
        --home-dir /home/starter --create-home \
        --shell /usr/sbin/nologin starter \
    && install -d -o starter -g starter -m 755 /home/starter \
    && install -d -m 755 /var/run/dbus /var/log/supervisor

COPY --from=builder /usr/local /usr/local

COPY demo/plant/iss-beep.conf /usr/local/etc/starter/rules.conf
COPY demo/plant/space-track.stcs.xml \
     /usr/local/etc/starter/configurable-service/space-track.stcs.xml
COPY demo/supervisord.conf /etc/supervisor/conf.d/stdemo.conf
COPY demo/entrypoint-demo.sh /usr/local/libexec/starter/entrypoint-demo.sh
COPY sql/skeleton.sql /usr/local/share/starter/sql/skeleton.sql

RUN echo /usr/local/lib > /etc/ld.so.conf.d/usr-local.conf \
    && ldconfig \
    && chmod 755 /usr/local/libexec/starter/entrypoint-demo.sh \
    && install -d -m 755 /usr/local/etc/starter/configurable-service \
    && chown -R starter:starter /usr/local/etc/starter /home/starter \
    && install -d /usr/share/glib-2.0/schemas \
    && if [ -f /usr/local/share/glib-2.0/schemas/org.starter.gschema.xml ]; then \
         install -m 644 /usr/local/share/glib-2.0/schemas/org.starter.gschema.xml \
             /usr/share/glib-2.0/schemas/; \
       fi \
    && glib-compile-schemas /usr/local/share/glib-2.0/schemas \
    && glib-compile-schemas /usr/share/glib-2.0/schemas

# Defaults for compose (override at run)
# DB passwords come from compose/.env (prepare-env.sh), not from the image.
ENV STARTER_DB_HOST=127.0.0.1 \
    STARTER_DB_PORT=3307 \
    STARTER_DB_NAME=STARTER \
    STARTER_DB_USER=STWriter \
    STARTER_SERVICE_MATCH=^STDEMO:.*

ENTRYPOINT ["/usr/local/libexec/starter/entrypoint-demo.sh"]
CMD ["/usr/bin/supervisord", "-n", "-c", "/etc/supervisor/supervisord.conf"]
