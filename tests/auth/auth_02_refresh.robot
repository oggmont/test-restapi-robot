*** Settings ***
Documentation    ``POST /auth/refresh`` · Auth: – · Covers: AUTH-07, AUTH-15, AUTH-16

Resource         runlist.resource

Name             T-AUTH-02 Refresh the session


*** Test Cases ***
T-AUTH-02-H1 Exchange a refresh token
    Given a fresh user
    When anon sends POST /auth/refresh    json={"refresh_token": "${FRESH.refresh}"}
    Then the API answers 200
    And the body matches the token-pair schema
    And the value of refresh_token is not ${FRESH.refresh}
    And the header Cache-Control contains no-store

T-AUTH-02-H2 The new access token works
    Given a fresh user
    And anon sends POST /auth/refresh    json={"refresh_token": "${FRESH.refresh}"}
    ${token}    Response Value    access_token
    When ${token} sends GET /me
    Then the API answers 200
    And the value of username is ${FRESH}

T-AUTH-02-I1 Reusing a used refresh token revokes the whole family
    Given a fresh user
    And anon sends POST /auth/refresh    json={"refresh_token": "${FRESH.refresh}"}
    ${new}    Response Value    refresh_token
    When anon sends POST /auth/refresh    json={"refresh_token": "${FRESH.refresh}"}
    Then the API answers 401 invalid_grant
    When anon sends POST /auth/refresh    json={"refresh_token": "${new}"}
    Then the API answers 401 invalid_grant

T-AUTH-02-I2 Unknown token
    When anon sends POST /auth/refresh    json={"refresh_token": "abc"}
    Then the API answers 401 invalid_grant

T-AUTH-02-I3 An access token instead of a refresh token
    [Tags]    known-issue    F-02
    Given a fresh user
    When anon sends POST /auth/refresh    json={"refresh_token": "${FRESH.token}"}
    Then the API answers 401 invalid_grant

T-AUTH-02-I4 A token after logout
    Given a fresh user
    And anon sends POST /auth/logout    json={"refresh_token": "${FRESH.refresh}"}
    When anon sends POST /auth/refresh    json={"refresh_token": "${FRESH.refresh}"}
    Then the API answers 401 invalid_grant

T-AUTH-02-I5 Malformed JSON
    When anon sends POST /auth/refresh    data={"refresh_token":
    Then the API answers 400 bad_request

T-AUTH-02-E1 Empty object
    When anon sends POST /auth/refresh    json={}
    Then the API answers 422 validation_failed
    And the error names the field refresh_token

T-AUTH-02-E2 Blank token
    When anon sends POST /auth/refresh    json={"refresh_token": ""}
    Then the API answers 422 validation_failed

T-AUTH-02-E3 No body
    When anon sends POST /auth/refresh
    Then the API answers 400 bad_request
