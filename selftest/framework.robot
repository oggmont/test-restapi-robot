*** Settings ***
Documentation    The framework's own tests: the dev-only guard, the contract rules, the schemas,
...              the tags derived from case IDs and the pure checks. No API needed (``make selftest``);
...              the pipeline runs them before it starts the dev stack.

Library          FrameworkChecks.py

Test Tags        framework

Name             Framework self-tests


*** Test Cases ***
The guard refuses every host but the local dev stack
    [Template]    The base URL ${url} is refused
    https://runlist-api-abc123-uc.a.run.app/api/v1
    https://api.runlist.example/api/v1
    http://10.0.0.5:8081/api/v1
    http://localhost.evil.example/api/v1
    ftp://localhost/api/v1

The guard accepts the local dev stack
    [Template]    The base URL ${url} is accepted
    http://localhost:8081/api/v1
    http://127.0.0.1:8081/api/v1
    http://[::1]:8081/api/v1
    http://host.docker.internal:8081/api/v1

The settings can't be loaded for prod
    Then settings with BASE_URL https://runlist.run.app/api/v1 can't be loaded

The admin password is never printed
    Then the admin password never shows in the settings' text

A valid JSON answer follows the contract
    When a 200 response with headers {"Content-Type": "application/json", "ETag": "\\"3\\""} and body {"created_at": "2026-12-01T10:00:00Z", "duration": "4:20"} is checked
    Then the contract finds no problem

A secret field breaks the contract
    When a 200 response with headers {"Content-Type": "application/json"} and body {"user": {"password_hash": "x"}} is checked
    Then the contract finds a problem with password_hash

An error without the envelope breaks the contract
    When a 404 response with headers {"Content-Type": "application/json"} and body {"message": "nope"} is checked
    Then the contract finds a problem with error envelope

A plain-text error breaks the contract
    When a 403 response with headers {} and body Invalid CORS request is checked
    Then the contract finds a problem with Content-Type

A weak ETag, a local timestamp and a bad duration break the contract
    When a 200 response with headers {"Content-Type": "application/json", "ETag": "W/\\"3\\""} and body {"saved_at": "2026-12-01 10:00", "duration": "260s"} is checked
    Then the contract finds a problem with ETag
    And the contract finds a problem with GEN-05
    And the contract finds a problem with GEN-07

A 204 with a body breaks the contract
    When a 204 response with headers {} and body {} is checked
    Then the contract finds a problem with 204

Every schema loads and resolves its references
    Then every schema is a valid draft 2020-12 schema

The error schema accepts the envelope and nothing else
    Then the body {"error": {"code": "not_found", "message": "No such playlist."}} matches the error schema
    And the body {"error": {"code": "Not Found", "message": "x"}} doesn't match the error schema
    And the body {"error": {"code": "x"}} doesn't match the error schema

Case IDs give category, priority and area tags
    When the case T-PL-01-H1 Create in the folder playlists is tagged
    Then its tags are playlists, T-PL-01, happy, p1
    When the case T-PLT-03-L2 Partly fits in the folder tracks is tagged
    Then its tags are tracks, T-PLT-03, limit, p3
    When the case T-PL-02-N2b Stranger in the folder playlists is tagged
    Then its tags are playlists, T-PL-02, notfound, p2
    When the case X-08 Paging in the folder cross is tagged
    Then its tags are cross, cross, p2

An explicit priority wins
    When the case T-AUTH-01-H4 Claims in the folder auth is tagged    existing=${{['p3']}}
    Then its tags are auth, T-AUTH-01, happy

Sorting is accent- and case-insensitive, nulls last
    Then alpha, Beta, Ébano sort as ascending
    And Ébano, alpha, Beta don't sort as ascending
    And 3, 2, 1 sort as descending

Positions must be 1..n without gaps
    Then positions 1, 2, 3 are contiguous: yes
    And positions 1, 3 are contiguous: no
    And positions 2, 3 are contiguous: no

JSON values compare as text
    Then true and true compare as the same value
    And 42 and 42 compare as the same value
    And null and ${NONE} compare as the same value
