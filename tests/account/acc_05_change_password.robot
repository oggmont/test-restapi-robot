*** Settings ***
Documentation    ``PUT /me/password`` · Auth: ✓ · Covers: AUTH-20, AUTH-21

Resource         runlist.resource

Name             T-ACC-05 Change own password


*** Test Cases ***
T-ACC-05-H1 Change the password
    Given a fresh user
    When the fresh user sends PUT /me/password    json={"current_password": "${PW}", "new_password": "New-pass-${RUN}"}
    Then the API answers 204
    When anon sends POST /auth/login    json={"username": "${FRESH}", "password": "New-pass-${RUN}"}
    Then the API answers 200
    When anon sends POST /auth/login    json={"username": "${FRESH}", "password": "${PW}"}
    Then the API answers 401 invalid_credentials

T-ACC-05-H2 Other sessions are signed out
    Given a fresh user
    ${other}    And the fresh user logs in again
    When the fresh user sends PUT /me/password    json={"current_password": "${PW}", "new_password": "New-pass-${RUN}"}
    Then the API answers 204
    When anon sends POST /auth/refresh    json={"refresh_token": "${other}[refresh_token]"}
    Then the API answers 401 invalid_grant

T-ACC-05-I1 Wrong current password
    Given a fresh user
    When the fresh user sends PUT /me/password
    ...    json={"current_password": "wrong-${RUN}", "new_password": "New-pass-${RUN}"}
    Then the API answers 422 wrong_password

T-ACC-05-I2 The new password is too short
    Given a fresh user
    When the fresh user sends PUT /me/password    json={"current_password": "${PW}", "new_password": "Short-7"}
    Then the API answers 422
    And the error names the field new_password

T-ACC-05-I3 Malformed JSON
    Given a fresh user
    When the fresh user sends PUT /me/password    data={"current_password":
    Then the API answers 400 bad_request

T-ACC-05-E1 Empty object
    Given a fresh user
    When the fresh user sends PUT /me/password    json={}
    Then the API answers 422 validation_failed
    And the error names the fields current_password, new_password

T-ACC-05-E2 No body
    Given a fresh user
    When the fresh user sends PUT /me/password
    Then the API answers 400 bad_request

T-ACC-05-U1 No token
    When anon sends PUT /me/password    json={"current_password": "${PW}", "new_password": "New-pass-${RUN}"}
    Then the API answers 401 unauthorized
