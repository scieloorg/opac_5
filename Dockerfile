FROM python:3.11.18-alpine3.24
ENV PYTHONUNBUFFERED 1

# Build-time metadata as defined at http://label-schema.org
ARG OPAC_BUILD_DATE
ARG OPAC_VCS_REF
ARG OPAC_WEBAPP_VERSION

ENV OPAC_BUILD_DATE ${OPAC_BUILD_DATE}
ENV OPAC_VCS_REF ${OPAC_VCS_REF}
ENV OPAC_WEBAPP_VERSION ${OPAC_WEBAPP_VERSION}

LABEL org.label-schema.build-date=$OPAC_BUILD_DATE \
      org.label-schema.name="OPAC WebApp" \
      org.label-schema.description="OPAC WebApp main app" \
      org.label-schema.url="https://github.com/scieloorg/opac/" \
      org.label-schema.vcs-ref=$OPAC_VCS_REF \
      org.label-schema.vcs-url="https://github.com/scieloorg/opac/" \
      org.label-schema.vendor="SciELO" \
      org.label-schema.version=$OPAC_WEBAPP_VERSION \
      org.label-schema.schema-version="1.0"

RUN apk upgrade --no-cache && apk add --no-cache \
    git gcc build-base zlib-dev jpeg-dev \
    freetype-dev lcms2-dev libwebp-dev libavif-dev libxcb-dev openjpeg-dev tiff-dev \
    curl libxml2-dev libxslt-dev libffi-dev

COPY . /app
WORKDIR /app

# Install and verify dependencies before removing the installer from production.
RUN python -m pip install --no-cache-dir --upgrade pip && \
    python -m pip install --no-cache-dir -r /app/requirements.txt && \
    python -m pip check && \
    python -m pip uninstall -y pip && \
    rm -rf /usr/local/lib/python3.11/ensurepip

RUN sed -i 's/\r//' start_worker.sh \
    && sed -i 's/\r//' start_scheduler.sh \
    && chmod +x start_worker.sh \
    && chmod +x start_scheduler.sh \
    && chown nobody start_worker.sh \
    && chown nobody start_scheduler.sh

RUN make compile_messages
RUN chown -R nobody:nogroup /app
VOLUME /app/data
USER nobody
EXPOSE 8000

HEALTHCHECK --interval=5m --timeout=3s \
  CMD curl -f http://localhost:8000/ || exit 1

CMD gunicorn --worker-class=gevent --worker-connections=1000 --workers 3 --bind 0.0.0.0:8000 app:app --chdir=/app/opac --timeout 150 --log-level INFO
