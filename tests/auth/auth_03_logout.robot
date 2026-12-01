*** Settings ***
Documentation    ``POST /auth/logout`` · Auth: – · Covers: AUTH-08

Resource         runlist.resource

Name             T-AUTH-03 Log out


*** Test Cases ***
T-AUTH-03-H1 End a session
    Given a fresh user
    When anon sends POST /auth/logout    json={"refresh_token": "${FRESH.refresh}"}
    Then the API answers 204
    When anon sends POST /auth/refresh    json={"refresh_token": "${FRESH.refresh}"}
    Then the API answers 401 invalid_grant

T-AUTH-03-H2 An unknown token is ignored
    When anon sends POST /auth/logout    json={"refresh_token": "abc"}
    Then the API answers 204

T-AUTH-03-H3 The access token still works until it expires
    [Documentation]    Access tokens are stateless and can't be revoked.
    [Tags]    p3
    Given a fresh user
    And anon sends POST /auth/logout    json={"refresh_token": "${FRESH.refresh}"}
    When the fresh user sends GET /me
    Then the API answers 200

T-AUTH-03-I1 Malformed JSON
    When anon sends POST /auth/logout    data={"refresh_token":
    Then the API answers 400 bad_request

T-AUTH-03-E1 Empty object
    When anon sends POST /auth/logout    json={}
    Then the API answers 422 validation_failed
    And the error names the field refresh_token

T-AUTH-03-E2 No body
    When anon sends POST /auth/logout
    Then the API answers 400 bad_request
