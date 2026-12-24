# The friend-room server as a container, for any host that runs Docker images (see render.yaml).
# Build from the repository root:  docker build -t nardy-rooms godot
# Run:                             docker run -p 8090:8090 nardy-rooms
# Settings, as environment variables:
#   PORT       port to listen on (default 8090; most hosts set it themselves)
#   MAX_ROOMS  most friend rooms open at once (default 8)
FROM barichello/godot-ci:4.4.1 AS build
WORKDIR /game
COPY . .
# The first import exits non-zero on warnings; the export after it is what must succeed.
RUN (godot --headless --import || true) && godot --headless --export-pack Web /game.pck && test -s /game.pck

FROM debian:bookworm-slim
COPY --from=build /usr/local/bin/godot /usr/local/bin/godot
COPY --from=build /game.pck /game.pck
RUN useradd --create-home racer
USER racer
CMD ["godot", "--headless", "--main-pack", "/game.pck", "--", "--server"]
