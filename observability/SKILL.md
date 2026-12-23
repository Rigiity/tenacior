---
name: observability
description: "Make production behavior visible: structured logs, metrics, traces, health checks, and actionable alerts."
---

Production code you cannot see is production code you cannot run. Observability is designed with the feature, not added after the first incident. Use this skill when adding logging, metrics, tracing, health checks, or preparing a service for production. Post-deploy verification follows Rigiity's Deployment Safety protocol: https://docs.rigiity.com/handbook/tech-protocols/deployment-safety.md. Incident evidence handling is in `incident-response`; observability design is independent.

## Signals

- Logs: structured events with a stable schema, levels that mean something, and request or job context (correlation or trace ID). Log outcomes and decisions, not every line.
- Metrics: counters, gauges, and histograms for traffic, errors, and latency; include saturation and queue depth. Keep label cardinality bounded; never put user IDs or unbounded values in labels.
- Traces: propagate context across service and async boundaries, instrument external calls and queue work, and sample deliberately so cost stays bounded.
- Audit events: record security- and compliance-relevant actions separately from debug logs.

## What to instrument

- Request and job boundaries: start, finish, duration, result, retries, and timeouts.
- External dependencies: calls to databases, queues, HTTP APIs, and filesystems, with latency and failure counts.
- Startup, shutdown, and configuration: what loaded, what version, what mode, and what failed fast.
- Health and readiness: liveness and readiness checks that reflect the service's actual ability to serve.
- Failure paths: errors, retries, circuit breaker trips, dropped work, and backpressure.

## Privacy and security

- Apply `security`'s privacy rules to every signal: logs, metrics, traces, and labels are all data with retention and access controls. Debug logs are not a data store.
- User-facing errors follow `error-ux`; internal details stay out of them.

## Alerts and readiness

- Alert on symptoms that hurt users: error rate, latency, saturation, queue backlog, SLO burn. Do not alert on every log line or transient retry.
- Every alert is actionable: it says what is wrong, links a runbook or dashboard, and names the first check. Delete or tune noisy alerts.
- Design for graceful degradation: timeouts, bounded retries with backoff, load shedding, and clear failure modes.
- Validate configuration at startup and fail fast on bad values; drain in-flight work on shutdown.

## Verification

- Test that the important log, metric, and health behavior works where practical; at minimum, smoke-test the health endpoint and a failing path.
- After deploy, run smoke checks and watch the failure modes the change could cause, per Deployment Safety.
- During an incident, capture logs, metrics, and timestamps before they roll over, per `incident-response`.

## Next in the chain

- Instrumentation added? Post-edit checks (`review`, `correctness`, `behavior`) apply; add tests with `writing-tests` where the telemetry is behavior.
- Error messages or logs leaking internals? `error-ux` and `security`.
- Production issue observed? `incident-response`; debugging instrumentation `debugging`.
- Log volume or cardinality high? `efficiency` covers bounded resources.
