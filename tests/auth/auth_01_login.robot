*** Settings ***
Documentation    ``POST /auth/login`` · Auth: – · Covers: AUTH-06, AUTH-09, AUTH-10, AUTH-11, AUTH-17

Resource         runlist.resource

Name             T-AUTH-01 Log in


*** Test Cases ***
T-AUTH-01-H1 Log in with the username
    Given a fresh user
    When anon sends POST /auth/login    json={"username": "${FRESH}", "password": "${PW}"}
    Then the API answers 200
    And the body matches the token-pair schema
    And the value of access_token is a JWT
    And the value of token_type is Bearer
    And the value of expires_in is 900
    And the body has refresh_token
    And the header Cache-Control contains no-store
    And the header Pragma is no-cache

T-AUTH-01-H1b The refresh token's lifetime is refresh_expires_in, 14 days
    [Documentation]    Split from H1 so that F-01 (the field's name) fails one case, not every login.
    [Tags]    known-issue    F-01
    Given a fresh user
    When anon sends POST /auth/login    json={"username": "${FRESH}", "password": "${PW}"}
    Then the API answers 200
    And the value of refresh_expires_in is 1209600

T-AUTH-01-H2 Log in with the email
    Given a fresh user
    When anon sends POST /auth/login    json={"username": "${FRESH.email}", "password": "${PW}"}
    Then the API answers 200
    And the body matches the token-pair schema

T-AUTH-01-H3 The access token works
    Given a fresh user
    When anon sends POST /auth/login    json={"username": "${FRESH}", "password": "${PW}"}
    ${token}    Response Value    access_token
    And ${token} sends GET /me
    Then the API answers 200
    And the value of username is ${FRESH}

T-AUTH-01-H4 The JWT carries the documented claims
    [Tags]    p3
    Given a fresh user
    When anon sends POST /auth/login    json={"username": "${FRESH}", "password": "${PW}"}
    Then the API answers 200
    And the access token is a JWT for ${FRESH}

T-AUTH-01-I1 Wrong password
    Given a fresh user
    When anon sends POST /auth/login    json={"username": "${FRESH}", "password": "wrong-${RUN}"}
    Then the API answers 401 invalid_credentials

T-AUTH-01-I2 An unknown user gets the same answer as a wrong password
    Given a fresh user
    And anon sends POST /auth/login    json={"username": "${FRESH}", "password": "wrong-${RUN}"}
    ${wrong_password}    Response Value    error
    When anon sends POST /auth/login    json={"username": "${MISSING}", "password": "${PW}"}
    Then the API answers 401 invalid_credentials
    And the value of error is ${wrong_password}

T-AUTH-01-I3 Malformed JSON
    When anon sends POST /auth/login    data={"username":
    Then the API answers 400 bad_request

T-AUTH-01-E1 Empty object
    When anon sends POST /auth/login    json={}
    Then the API answers 422 validation_failed
    And the error names the fields username, password

T-AUTH-01-E2 Blank strings
    When anon sends POST /auth/login    json={"username": "", "password": "${SPACE}${SPACE}"}
    Then the API answers 422 validation_failed

T-AUTH-01-E3 No body
    When anon sends POST /auth/login
    Then the API answers 400 bad_request
