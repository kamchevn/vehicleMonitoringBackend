# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

Spring Boot 3.5 / Java 17 / Maven REST backend for a vehicle maintenance monitoring app. Users register vehicles, the app attaches maintenance components (oil, filters, plugs…) from per-vehicle-type templates, and users periodically insert kilometers / burnt fuel so the app can track when components need service. PostgreSQL in production, H2 in tests. Deployed as a JAR to an Oracle Cloud VM (systemd service `monitoring`).

## Commands

Use the Maven wrapper (`./mvnw`). CI uses `mvn` with the same goals.

```bash
./mvnw spotless:apply                     # auto-format (google-java-format); CI runs spotless:check
./mvnw checkstyle:check                   # google_checks.xml
./mvnw spotbugs:check                     # excludes in spotbugs-exclude.xml
./mvnw clean verify -Ddependency-check.skip=true   # full build + tests, as CI does
./mvnw test                               # all tests
./mvnw test -Dtest=VehicleServiceImplTest           # one class
./mvnw test -Dtest=VehicleServiceImplTest#methodName # one method
```

- Always pass `-Ddependency-check.skip=true` to `verify`/`package` locally: the OWASP plugin otherwise downloads the NVD database (slow, wants `NVD_API_KEY`).
- Spotless `check` is bound to the build, so unformatted code fails `verify`. Run `spotless:apply` after editing Java files.
- Running the app (`./mvnw spring-boot:run`) needs env vars: `DB_URL`, `DB_USERNAME`, `DB_PASSWORD`, `JWT_SECRET`, `CORS_ALLOWED_ORIGINS`, `CONFIRMATION_BASE_URL`, `MAIL_FROM`, `MAIL_HOST`, `MAIL_USERNAME`, `MAIL_PASSWORD` (others have defaults; see `src/main/resources/application.properties`). Swagger UI is at `/swagger-ui.html`.

## Tests

- Spring context tests use `@SpringBootTest` + `@ActiveProfiles("dev")`. The `dev` profile lives in **`src/test/resources/application-dev.properties`** (H2 in-memory, fixture JWT secret, local mail). It is test-only; there is no dev profile for running the app.
- H2 needs `NON_KEYWORDS=YEAR` (for `Vehicle.year`) and an overridden H2 dialect; keep these if touching the test datasource. Hibernate only logs DDL failures, so a missing table shows up as confusing test errors, not a startup failure.
- Unit tests (`*ServiceImplTest`, `JwtHelperTest`, `JwtFilterTest`, `ResourceAccessGuardTest`) use Mockito with no Spring context. `WebSecurityAccessTest` is the MockMvc regression net for authentication and ownership rules — extend it when adding endpoints.
- A Claude Code **Stop hook** (`.claude/hooks/run-unit-tests.sh`) runs the unit tests (test classes without `@SpringBootTest`/`@DataJpaTest`) whenever `src/` or `pom.xml` changed, and blocks stopping if they fail.

## Architecture

Package root: `com.example.monitoringbackend`. Request flow:

```
web/*Controller  →  service/application (DTO mapping)  →  service/domain (business logic)  →  repository (Spring Data JPA)
```

- **Application services** (`service/application`) are thin: they call domain services and convert entities to `model/dto/Display*Dto` via static `from(...)` methods. Controllers should return DTOs, never entities. In controllers the application service field is often named `vehicleService`, and the domain service `domainService`.
- **Domain services** (`service/domain/impl`) hold the rules. `InsertWindowStatusService` computes the weekly/monthly windows in which a user is allowed to insert kilometers/fuel (`IntervalInsertPeriod`), taking a `Clock` for testability. Note that `VehicleService.findById` recomputes insert-window state and may **write** to the vehicle.
- **Paging/filtering**: repositories extend `repository/jpa/JpaSpecificationRepository`, and filters are built with `service/specifications/FieldFilterSpecification`.
- **Seeders** (`seeds/*ComponentTemplateSeeder`) run at startup via `@PostConstruct` and insert missing `ComponentTemplate` rows per `VehicleType` (idempotent by name + type). Schema is managed by `ddl-auto=update` — there are no migrations.
- **Errors**: custom exceptions in `exceptions/` are mapped to HTTP status in `web/handlers/GlobalExceptionHandler`; some controllers also catch `*NotFoundException` locally and return 404.

### Security (read before changing endpoints)

- Stateless JWT auth: `web/filters/JwtFilter` (uses `helpers/JwtHelper`, secret from `app.jwt.secret`) runs inside the security chain configured in `config/security/JwtWebSecurityConfig`. Its automatic servlet-filter registration is deliberately disabled.
- `config/security/PublicEndpoints` is the single allowlist of unauthenticated paths (register, confirm, login, `/actuator/health`, Swagger). It is used by both the security config and `JwtFilter`. Everything else requires authentication; `GET /api/component` requires `ROLE_ADMIN`.
- **Object-level authorization**: `security/ResourceAccessGuard` is the single place that checks ownership. Every endpoint that takes a vehicle/component/service id must call `requireVehicleAccess` / `requireComponentAccess` / `requireServiceAccess` first (missing → 404, other owner → 403, admins pass). The guard reads repositories directly, not domain services, so the check never writes.
- Registration sends an email confirmation token (`EmailConfirmationToken`, `EmailService`); login fails with `AccountNotEnabledException` until confirmed.

## CI/CD

- `ci.yml` (PRs to `backend`): spotless:check → checkstyle → spotbugs → `clean verify` → OWASP dependency-check. `codeql.yml` also runs on PRs.
- `cd.yml` (push to `backend`): builds the JAR, copies it to the OCI VM, writes secrets as `Environment=` lines into the systemd unit, restarts, then polls `/actuator/health`. **`backend` is the deploy branch — merging to it deploys to production.**
- The health check depends on `management.health.mail.enabled=false`; keep it, or a mail outage fails deployment.

## Project skills and agents

`.claude/skills/` has `unit-tests` (CI-only testing, never deploys), `update-swagger-docs` (OpenAPI annotations on controllers must reflect real service behavior and error codes), and `git-commit-push`. `.claude/agents/` defines `backend-engineer`, `code-explainer` and `code-quality-fixer`.
