# Minimal Dockerfile for pipeline container scanning
# This placeholder image allows Trivy to execute in CI when no application image is present.
FROM alpine:3.18

RUN apk add --no-cache bash curl

CMD ["/bin/sh"]
