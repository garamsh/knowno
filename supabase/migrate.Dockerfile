# syntax=docker/dockerfile:1.27.1@sha256:4edf897a3ffa55b89f906fc8cc78afdb3f1834cc9c7083565e611a8a7d5fe99e

# The migrations' image, run once per deploy. Its context is the repository root,
# `docker build -f supabase/migrate.Dockerfile .`. The run applies the migrations the database's
# supabase_migrations.schema_migrations lacks, in order, and records them there. DATABASE_URL is the
# postgres role's connection string, percent-encoded.

FROM debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0 AS cli-amd64
# The checksum is the release's checksums.txt line; 2.120.0 is the CLI CI runs.
ADD --checksum=sha256:7074584113aa00495beeac661c41fb09f1ddd0a483cd7333894b0d080086dc6e \
    https://github.com/supabase/cli/releases/download/v2.120.0/supabase_linux_amd64.tar.gz /cli.tar.gz
RUN mkdir /cli && tar -xzf /cli.tar.gz -C /cli

FROM debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates && rm -rf /var/lib/apt/lists/*
COPY --from=cli-amd64 /cli/ /usr/local/bin/
WORKDIR /repo
COPY supabase/migrations supabase/migrations
RUN useradd --create-home migrate
USER migrate
ENV SUPABASE_TELEMETRY_DISABLED=1
CMD ["sh", "-c", "exec supabase db push --yes --db-url \"${DATABASE_URL:?DATABASE_URL is not set}\""]
