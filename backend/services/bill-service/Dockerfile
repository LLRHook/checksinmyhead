# Keep the image toolchain aligned with backend/go.mod and current security fixes.
FROM golang:1.27.5@sha256:69a66737734b5ce5a8fd0d5f4a6f2cfa052d4c5771d9617947b0603680551deb AS build
ENV GOTOOLCHAIN=local

WORKDIR /app
COPY . .
RUN CGO_ENABLED=0 go build -o bill-service ./cmd/bill-service


FROM gcr.io/distroless/static-debian13:nonroot@sha256:25ac8f0c3b2334a9eb05452266bd4697864a8c8ef0ef71e5e6480d7f92868329
COPY --from=build /app/bill-service /app/bill-service
WORKDIR /app
USER 65532:65532
HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 CMD ["./bill-service", "--healthcheck"]
CMD ["./bill-service"]
