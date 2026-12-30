FROM ubuntu:noble

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        bash ca-certificates coreutils curl grep jq util-linux \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY bin/collect.sh bin/normalise.sh bin/analyse.sh ./bin/
COPY raw/ ./raw/
RUN chmod +x /app/bin/*.sh

# Exit 2 means the collector saved a partial snapshot. Exit 1 is fatal.
CMD (bin/collect.sh || [ "$?" -eq 2 ]) \
    && bin/normalise.sh \
    && bin/analyse.sh \
    && cat data/findings.json
