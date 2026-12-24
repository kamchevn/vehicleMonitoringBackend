---
name: spring-boot-ci-testing
description: Run, diagnose, and strengthen unit and integration tests for the Spring Boot backend. Use this skill when validating backend changes or implementing the CI stage of the CI/CD pipeline. This skill is CI-only: it must never deploy, publish, or modify production infrastructure.
---

# Spring Boot Backend CI Testing

## Purpose

Validate the Spring Boot backend before any deployment is allowed. Run the project's existing unit and integration tests, check the build, report failures clearly, and make sure the CI pipeline fails when a required check fails.

This skill covers **Continuous Integration (CI) only**. It does not perform Continuous Delivery or Continuous Deployment.

## Project context

Use these known project details as context, but verify the repository before relying on them:

- Backend: Spring Boot application.
- Java: 17.
- CI platform: GitHub Actions.
- Runtime/deployment environment is separate from CI and must not be touched by this skill.
- The project has been deployed to Ubuntu-based Oracle Cloud VMs and uses PostgreSQL. CI must not connect to or modify the production database.

The repository is the source of truth for the actual build tool, Spring Boot version, package structure, profiles, test dependencies, and database configuration. Inspect it before choosing commands or changing files.

## Non-negotiable boundaries

1. **Do not deploy anything.** Do not SSH into servers, connect to deployment hosts, copy JARs to servers, restart services, run deployment scripts, or change load balancers, DNS, firewalls, certificates, or systemd services.
2. Do not use production credentials, production environment files, or production database URLs.
3. Never run tests against the production database. Never truncate, migrate, seed, or otherwise modify production data.
4. Do not expose secrets in logs, test reports, workflow output, or committed files.
5. Do not weaken, delete, skip, or disable tests just to obtain a green build.
6. Do not hide failures with `|| true`, `continue-on-error: true`, broad exception handling, or equivalent workarounds.
7. Do not change application behavior merely to make a test pass. Fix the underlying defect or correct an invalid test, and explain the reason.
8. Do not add a deployment job or deployment step to the workflow. The output of CI is a validated build artifact and a pass/fail result only.

## 1. Inspect the repository first

Before running or editing anything:

1. Read the project instructions (`AGENTS.md`, `CLAUDE.md`, README, and any existing skill or contributor documentation).
2. Identify the repository root and backend module(s).
3. Inspect the build configuration:
    - `pom.xml` and Maven wrapper (`mvnw`), or
    - `build.gradle` / `build.gradle.kts` and Gradle wrapper (`gradlew`).
4. Record the Java toolchain/version and Spring Boot version from the build files.
5. Inspect existing tests under `src/test`, test naming conventions, test profiles, and test resources.
6. Inspect dependencies and configuration for JUnit, Mockito, Spring Boot Test, MockMvc, Testcontainers, Flyway/Liquibase, and database drivers.
7. Inspect existing GitHub Actions workflows under `.github/workflows/`.
8. Check whether the project already has a dedicated test profile, such as `application-test.yml` or `application-test.properties`.

Do not assume Maven, Gradle, a particular Spring Boot version, or a specific test framework. Follow the repository's existing configuration. Prefer the checked-in wrapper (`./mvnw` or `./gradlew`) over a globally installed build tool.

Do not print the contents of `.env`, secret files, private keys, or credential-bearing configuration. It is acceptable to inspect configuration key names and redact values.

## 2. Establish a safe test environment

All tests must run with isolated, non-production configuration.

- Use a dedicated test profile where appropriate (`test` is the preferred conventional name unless the repository already uses another one).
- Use an ephemeral test database for database integration tests. Prefer the project's existing Testcontainers setup if present.
- If Testcontainers is not already used, first inspect the current test architecture and CI runner capabilities before introducing it.
- If the project uses an in-memory database for fast tests, verify that its SQL behavior and schema are sufficiently compatible for the tests being run. Do not treat an H2-only test as proof that PostgreSQL-specific behavior works.
- Use CI-provided environment variables or dedicated test-only configuration for test credentials.
- Never fall back to production configuration when the test profile or test database is unavailable. Fail safely with a clear error.
- Do not require a developer's local `.env` file for CI tests.

If the test suite requires PostgreSQL, configure CI to start an isolated PostgreSQL service/container with a test-only database and credentials, or use Testcontainers. The database must be disposable and scoped to the CI job.

## 3. Test strategy

Run all existing tests first. Then assess coverage and add tests only where they provide meaningful protection for existing application behavior.

### Unit tests

Unit tests should validate individual classes or small units without starting the full Spring application context unless necessary.

Prioritize:

- Service-layer business rules and calculations.
- Validation and edge cases.
- Mapping and transformation logic.
- Utility classes.
- Exception handling and error conditions.
- Authorization decisions that can be tested without a full application context.

Use JUnit and Mockito according to the project's existing dependencies and conventions. Keep unit tests deterministic, independent, and fast. Avoid real network calls and external services.

### Integration tests

Integration tests should verify that important application components work together.

Where applicable, cover:

- Spring application context startup.
- REST endpoint behavior, request validation, response status codes, and response payloads.
- Controller-to-service integration.
- Repository queries and persistence behavior against the intended database engine.
- Database schema initialization and migrations, if the project uses Flyway or Liquibase.
- Authentication and authorization flows, including role restrictions.
- Transaction behavior and error handling.
- Serialization/deserialization and API contracts.

Use `@SpringBootTest`, MockMvc, `@WebMvcTest`, `@DataJpaTest`, or the project's existing testing approach as appropriate. Do not replace integration tests with mocks when the purpose is to verify real component or database integration.

### Test quality

- Use descriptive test names that state the behavior being verified.
- Follow Arrange–Act–Assert or the existing repository convention.
- Include success, invalid-input, boundary, and failure cases for critical business logic.
- Keep tests independent of execution order and current wall-clock time where possible.
- Avoid arbitrary sleeps and flaky timing assumptions.
- Clean up test data or use isolated transactions/containers.
- Never depend on production records or developer-specific local data.

## 4. Run the CI checks locally

Use the repository wrapper and run commands from the correct backend module.

For Maven projects, inspect the available lifecycle and use the equivalent of:

```bash
./mvnw --batch-mode --no-transfer-progress clean verify
```

For Gradle projects, use the equivalent of:

```bash
./gradlew --no-daemon clean check
```

If the project has separate unit and integration-test tasks or Maven profiles, run them according to the repository's configuration and ensure the CI workflow executes both categories.

Also run any existing formatting, static-analysis, or quality checks that are already part of the repository's build. Do not introduce unrelated tooling without a clear reason.

Do not report success based only on compilation. The required test tasks and verification lifecycle must complete successfully.

## 5. GitHub Actions CI workflow

If a CI workflow already exists, inspect and improve it rather than creating a competing workflow.

If no suitable workflow exists, create a CI workflow under `.github/workflows/` that:

1. Runs on pull requests and pushes to the repository's relevant development and deployment branches. Inspect the repository's branch conventions; do not invent branch names.
2. Uses an Ubuntu GitHub-hosted runner unless the repository has a documented reason to use another runner.
3. Checks out the source code.
4. Sets up the Java version required by the project (currently expected to be Java 17, subject to repository verification).
5. Enables dependency caching using the detected build tool.
6. Starts an isolated PostgreSQL service or uses the established Testcontainers configuration if integration tests require PostgreSQL.
7. Supplies only test-specific environment variables and credentials.
8. Runs the complete verification command, including both unit and integration tests.
9. Uploads useful test reports when tests fail, using `if: always()` for report collection only. Report-upload failure must not conceal the original test failure.
10. Optionally packages the application JAR as a CI artifact after verification succeeds, if that is useful to the existing workflow.

Use minimal workflow permissions, preferably read-only `contents: read` unless a documented CI requirement needs more. Pin third-party actions to reviewed versions or full commit SHAs according to repository policy.

The workflow must have a clear, descriptive name such as `Backend CI`.

### Workflow must not

- Use SSH keys or deployment credentials.
- Connect to either Oracle Cloud VM.
- Upload or copy the JAR to a server.
- Restart or reload a service.
- Run deployment scripts.
- Configure or modify infrastructure.
- Deploy on a successful test run.

A successful CI run means only that the checked-out code passed the configured CI checks. Deployment remains a separate pipeline/stage owned by the CD process.

## 6. Failure investigation and fixes

When a check fails:

1. Identify the exact failing task, test class, test method, and assertion or exception.
2. Read the relevant application and test code before making changes.
3. Determine whether the cause is an application defect, an incorrect test, test configuration, missing CI dependency, or environment mismatch.
4. Reproduce the failure with the narrowest relevant test command.
5. Make the smallest correct change.
6. Re-run the failing test, then the full verification command.
7. Review the final diff for accidental changes, secrets, skipped tests, and unrelated refactoring.

Do not mark a failing or unexecuted test as passing. If a test cannot run because an external dependency or runner capability is unavailable, report it as **blocked/not verified**, explain why, and do not claim the CI suite is fully green.

## 7. Completion criteria

The task is complete only when:

- The repository's build tool and test setup have been identified.
- Unit tests have been executed.
- Integration tests have been executed, including database integration where applicable.
- The full verification/build command passes.
- The GitHub Actions workflow runs the same required checks.
- Test reports are available for diagnosing failures.
- No production database or deployment infrastructure was accessed or modified.
- No tests were skipped or weakened to force a successful result.

If any required check fails, the result is **FAIL**. If a required check could not be executed, the result is **BLOCKED**, not PASS.

## 8. Final report format

At the end of each run, provide a concise report:

```text
CI RESULT: PASS | FAIL | BLOCKED

Project:
Build tool:
Java version:
Spring Boot version:

Checks:
- Unit tests: PASS/FAIL/BLOCKED (summary)
- Integration tests: PASS/FAIL/BLOCKED (summary)
- Build/verification: PASS/FAIL/BLOCKED
- Static analysis/formatting (if configured): PASS/FAIL/BLOCKED

Tests:
- Total:
- Passed:
- Failed:
- Skipped:

Changes made:
- ...

Issues requiring attention:
- ...

CI workflow:
- File changed/created:
- Trigger events:
- Verification command:

Deployment:
- NOT PERFORMED (CI-only scope)
```

Use actual test counts and command results where available. Do not invent counts, claim checks ran when they did not, or label skipped tests as passed.
