FROM python:3.12-alpine AS build
WORKDIR /build
COPY server.py .
RUN python -m py_compile server.py

FROM python:3.12-alpine
ARG APP_VERSION=dev
ENV APP_VERSION=${APP_VERSION} PYTHONUNBUFFERED=1
LABEL org.bstu.course="RSIOT" org.bstu.variant="14" org.bstu.slug="230250-v14"
WORKDIR /app
COPY --from=build /build/server.py ./server.py
USER 65532:65532
EXPOSE 8094
CMD ["python", "server.py"]
