# Builds the three Tactician compilers and serves the web UI.
#   docker build -t tactician .
#   docker run --rm -p 8000:8000 tactician
# Render and similar hosts set PORT; the server reads it.
FROM python:3.12-slim

RUN apt-get update \
    && apt-get install -y --no-install-recommends gcc libc6-dev make flex bison \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY Makefile ./
COPY src ./src
# Tests are run locally with `make test`. Debian ships Bison 3, which words the
# end-of-input message as "end of file" instead of Bison 2's "$end", so two
# expected-output files would differ inside this image.
RUN make

COPY server ./server
COPY frontend ./frontend
COPY examples ./examples

RUN useradd --create-home tactician
USER tactician

ENV HOST=0.0.0.0 PORT=8000
EXPOSE 8000
CMD ["python", "server/server.py"]
