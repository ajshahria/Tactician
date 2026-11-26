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
COPY tests ./tests
# Build the three compilers and run the whole test suite: a deploy only goes
# live if every test passes. Test output is removed afterwards.
RUN make && make test && rm -rf build/test-output build/obj build/c build/cpp build/java

COPY server ./server
COPY frontend ./frontend
COPY examples ./examples

RUN useradd --create-home tactician
USER tactician

ENV HOST=0.0.0.0 PORT=8000
EXPOSE 8000
CMD ["python", "server/server.py"]
