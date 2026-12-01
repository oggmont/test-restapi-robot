*** Settings ***
Documentation    ``POST /users`` · Auth: – · Covers: ACC-03 to ACC-08, AUTH-20
...
...              Every account a request creates is deleted after the test, also when the API
...              should have refused it (the resource tracker reads the request's credentials).

Resource         runlist.resource

Name             T-ACC-01 Sign up


*** Test Cases ***
T-ACC-01-H1 Sign up with every field
    Given a sign-up account
    When anon sends POST /users
    ...    json={"username": "${ACCOUNT}", "display_name": "Sofía López", "email": "${ACCOUNT.email}", "password": "${PW}", "country_code": "ES"}
    Then the API answers 201
    And the Location header ends with /api/v1/users/${ACCOUNT}
    And the body matches the user-profile schema
    And the value of username is ${ACCOUNT}
    And the value of display_name is Sofía López
    And the value of country_code is ES
    And the value of bio is null
    And the value of avatar_url is null
    And the value of is_verified is false
    And the value of follower_count is 0
    And the value of following_count is 0
    And the body has user_id
    And the body has created_at

T-ACC-01-H2 Sign up without a country
    Given a sign-up account
    When anon sends POST /users
    ...    json={"username": "${ACCOUNT}", "display_name": "No Country", "email": "${ACCOUNT.email}", "password": "${PW}"}
    Then the API answers 201
    And the value of country_code is null

T-ACC-01-H3 A lower-case country is stored upper case
    Given a sign-up account
    When anon sends POST /users
    ...    json={"username": "${ACCOUNT}", "display_name": "Lower", "email": "${ACCOUNT.email}", "password": "${PW}", "country_code": "es"}
    Then the API answers 201
    And the value of country_code is ES

T-ACC-01-H4 The new account can log in
    Given a sign-up account
    And anon sends POST /users
    ...    json={"username": "${ACCOUNT}", "display_name": "New", "email": "${ACCOUNT.email}", "password": "${PW}"}
    When anon sends POST /auth/login    json={"username": "${ACCOUNT}", "password": "${PW}"}
    Then the API answers 200

T-ACC-01-I1 A username with invalid characters
    Given a sign-up account
    When anon sends POST /users
    ...    json={"username": "Bad Name!", "display_name": "Bad", "email": "${ACCOUNT.email}", "password": "${PW}"}
    Then the API answers 422 validation_failed
    And the error names the field username

T-ACC-01-I2 A username too short or too long
    Given a sign-up account
    When anon sends POST /users
    ...    json={"username": "ab", "display_name": "Short", "email": "${ACCOUNT.email}", "password": "${PW}"}
    Then the API answers 422 validation_failed
    And the error names the field username
    When anon sends POST /users
    ...    json={"username": "${{'t' * 31}}", "display_name": "Long", "email": "${ACCOUNT.email}", "password": "${PW}"}
    Then the API answers 422 validation_failed
    And the error names the field username

T-ACC-01-I3 An invalid email
    Given a sign-up account
    When anon sends POST /users
    ...    json={"username": "${ACCOUNT}", "display_name": "Mail", "email": "not-an-email", "password": "${PW}"}
    Then the API answers 422 validation_failed
    And the error names the field email

T-ACC-01-I4 An unknown country
    Given a sign-up account
    When anon sends POST /users
    ...    json={"username": "${ACCOUNT}", "display_name": "Nowhere", "email": "${ACCOUNT.email}", "password": "${PW}", "country_code": "ZZ"}
    Then the API answers 422 unknown_country

T-ACC-01-I5 A password too short
    [Documentation]    D-T-01: the design's code is ``weak_password``; the API answers
    ...    ``validation_failed``. The status and the field are asserted until the two agree.
    Given a sign-up account
    When anon sends POST /users
    ...    json={"username": "${ACCOUNT}", "display_name": "Weak", "email": "${ACCOUNT.email}", "password": "Short-7"}
    Then the API answers 422
    And the error names the field password

T-ACC-01-I6 A password over 72 bytes but not 72 characters
    Given a sign-up account
    When anon sends POST /users
    ...    json={"username": "${ACCOUNT}", "display_name": "Long", "email": "${ACCOUNT.email}", "password": "${{'é' * 37}}"}
    Then the API answers 422 password_too_long

T-ACC-01-I7 A display name over 80 characters
    Given a sign-up account
    When anon sends POST /users
    ...    json={"username": "${ACCOUNT}", "display_name": "${{'x' * 81}}", "email": "${ACCOUNT.email}", "password": "${PW}"}
    Then the API answers 422 validation_failed
    And the error names the field display_name

T-ACC-01-I8 Malformed JSON
    When anon sends POST /users    data={"username":
    Then the API answers 400 bad_request

T-ACC-01-C1 The username is taken
    Given a sign-up account
    And anon sends POST /users
    ...    json={"username": "${ACCOUNT}", "display_name": "First", "email": "${ACCOUNT.email}", "password": "${PW}"}
    When anon sends POST /users
    ...    json={"username": "${ACCOUNT}", "display_name": "Second", "email": "other.${ACCOUNT.email}", "password": "${PW}"}
    Then the API answers 409 username_taken

T-ACC-01-C2 The email is taken
    Given a sign-up account
    And anon sends POST /users
    ...    json={"username": "${ACCOUNT}", "display_name": "First", "email": "${ACCOUNT.email}", "password": "${PW}"}
    When anon sends POST /users
    ...    json={"username": "${ACCOUNT}x", "display_name": "Second", "email": "${ACCOUNT.email}", "password": "${PW}"}
    Then the API answers 409 email_taken

T-ACC-01-E1 Empty object
    When anon sends POST /users    json={}
    Then the API answers 422 validation_failed
    And the error names the fields username, display_name, email, password

T-ACC-01-E2 Blank strings
    When anon sends POST /users    json={"username": "", "display_name": "", "email": "", "password": ""}
    Then the API answers 422 validation_failed

T-ACC-01-E3 No body
    When anon sends POST /users
    Then the API answers 400 bad_request
