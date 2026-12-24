---
name: update-swagger-docs
description: Update the Swagger/OpenAPI documentation of REST endpoints by tracing the services each endpoint calls, so that summaries, access rules, success responses and error codes match the real behavior. Use after adding or changing an endpoint or service, or when asked to document the API or fix Swagger. Changes documentation only, not application behavior.
---

# Update Swagger Documentation From Services

The controller shows the route. The service shows what really happens. Write
the documentation from the service code, not from method names.

## Scope

Document what the user asked for: one endpoint, one controller or all of them.
If they gave no scope, document the endpoints affected by the current changes
(`git diff` and `git diff master...HEAD`), including controllers whose services
changed. If nothing changed, ask.

## 1. Trace each endpoint

Start at the controller method and follow every call:

- the service methods, and the services they call;
- `DataScopeService` checks (who can call, and 403 or 404 outside scope);
- every `ApiException` and `ResourceNotFoundException` (status and
  `ErrorCodes` value), including those from helpers and validators;
- side effects: writes, audit entries, transactions, partial commits;
- security rules in `security/` and filters in `config/` that run first;
- request and response DTOs and their validation annotations;
- `GlobalExceptionHandler`, for errors thrown by the framework.

Check the tests to confirm the behavior. Document only statuses that you can
trace to code.

## 2. Check the global customizer first

`config/OpenApiConfig.java` has an `OperationCustomizer` that adds 400, 401,
403 and 404 to every operation. It runs after the annotations and uses
`addApiResponse`, so it **replaces** any description written on an endpoint for
those four codes. It also adds them to endpoints that cannot return them.

If the customizer still does this, tell the user, and change it so that it does
not overwrite a response that an annotation already declared. Ask before
removing its default responses altogether.

## 3. Write the annotations

- `@Tag` on the controller. Reuse existing tag names.
- `@Operation` with a short `summary`, and a `description` covering allowed
  roles, data scope and important side effects.
- `@ApiResponse` for the success status and each traced error. Name the
  `errorCode` values in the description. If several errors share one status,
  list them in one `@ApiResponse`.
- Give error responses
  `content = @Content(schema = @Schema(implementation = ErrorResponse.class))`,
  using `com.mytracking.common.exception.ErrorResponse`. Without it, Swagger can
  show the success body for an error.
- Public endpoints get an empty `@SecurityRequirements`. The API key endpoint
  uses `OpenApiConfig.API_KEY`. Other endpoints inherit bearer authentication.
- `@Parameter` or `@Schema` only where the name and type do not explain the
  value.

The Swagger annotation `ApiResponse` and the model class `ApiResponse` in
`OpenApiConfig` have the same simple name. Import the one you need.

Example, after tracing the service:

```java
@Operation(
        summary = "Create an order with an affiliate API key",
        description = "Authenticated by X-Api-Key. The affiliate comes from the key, not the body.",
        security = @SecurityRequirement(name = OpenApiConfig.API_KEY))
@ApiResponse(responseCode = "201", description = "Order created.")
@ApiResponse(responseCode = "401", description = "UNAUTHORIZED: the API key is missing or invalid.",
        content = @Content(schema = @Schema(implementation = ErrorResponse.class)))
```

The codes and wording above show the style only. Take the real ones from the
service.

## Rules

- Change annotations and `OpenApiConfig` only. Do not change routes, service
  logic, DTO fields or security configuration.
- Never put real tokens, keys, passwords or customer data in examples.
- Do not describe internal details such as table names, hashing or SQL. The
  documentation can be public.
- If the service contradicts `docs/ARCHITECTURE.md` or looks like a bug, report
  it. Do not document the bug as intended behavior.

## 4. Verify

Compiling is not enough. Check the generated document:

1. Temporarily add a test that extends `IntegrationTestBase`, requests
   `/v3/api-docs` and writes the body to `target/openapi.json`.
2. Run it with `./mvnw test -Dtest=<ThatTest>`.
3. For each changed endpoint, check in the JSON that the summary, success
   status, success body, error codes and security are as intended.
4. Delete the temporary test.
5. Run `./mvnw test`.

## Report

- Endpoints updated, with the services traced for each.
- Changes to `OpenApiConfig`.
- Mismatches or possible bugs found.
- Test results, and anything not verified.

Do not commit or push unless the user asks.
