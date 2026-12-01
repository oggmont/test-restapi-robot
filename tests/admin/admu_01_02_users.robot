*** Settings ***
Documentation    T-ADMU-01 ``PUT /admin/users/{username}/role`` · Covers: ADMU-01, ADMU-02, ADMU-05, AUTH-12, ROLE-02
...              T-ADMU-02 ``PUT /admin/users/{username}/password`` · Covers: ADMU-03 to ADMU-05
...              Auth: admin. Opt-in (tag ``admin``). The users are fresh users, deleted after each test.

Resource         runlist.resource

Test Setup       Given the admin is signed in

Test Tags        admin

Name             T-ADMU User administration


*** Test Cases ***
T-ADMU-01-H1 Promote to curator
    [Documentation]    The role is read on every request: the user's existing token can write the catalog at once.
    Given a fresh user
    When the admin sends PUT /admin/users/${FRESH}/role    json={"role": "curator"}
    Then the API answers 200
    And the body matches the role-change schema
    And the value of username is ${FRESH}
    And the value of role is curator
    When the fresh user sends POST /admin/artists    json={"name": "Promoted ${RUN}", "artist_type": "group"}
    Then the API answers 201

T-ADMU-01-H2 Back to listener
    Given a fresh user
    And the fresh user is promoted to curator
    When the admin sends PUT /admin/users/${FRESH}/role    json={"role": "listener"}
    Then the API answers 200
    And the value of role is listener
    When the fresh user sends POST /admin/artists    json={"name": "Demoted ${RUN}", "artist_type": "group"}
    Then the API answers 403 forbidden

T-ADMU-01-I1 An unknown role
    Given a fresh user
    When the admin sends PUT /admin/users/${FRESH}/role    json={"role": "superuser"}
    Then the API answers 422

T-ADMU-01-I2 The admin's own role
    When the admin sends PUT /admin/users/${ADMIN}/role    json={"role": "listener"}
    Then the API answers 422 cannot_change_own_role

T-ADMU-01-N1 An unknown user
    When the admin sends PUT /admin/users/${MISSING}/role    json={"role": "curator"}
    Then the API answers 404

T-ADMU-01-E1 Empty object
    Given a fresh user
    When the admin sends PUT /admin/users/${FRESH}/role    json={}
    Then the API answers 422
    And the error names the field role

T-ADMU-01-F1 A curator or a listener
    Given a fresh user
    And a fresh user known as fresh2
    And the fresh user is promoted to curator
    When the fresh user sends PUT /admin/users/${FRESH2}/role    json={"role": "curator"}
    Then the API answers 403 forbidden
    When the stranger sends PUT /admin/users/${FRESH2}/role    json={"role": "curator"}
    Then the API answers 403 forbidden

T-ADMU-01-U1 No token
    Given a fresh user
    When anon sends PUT /admin/users/${FRESH}/role    json={"role": "curator"}
    Then the API answers 401 unauthorized

T-ADMU-02-H1 Set a password
    Given a fresh user
    When the admin sends PUT /admin/users/${FRESH}/password    json={"password": "Reset-pass-${RUN}"}
    Then the API answers 204
    When anon sends POST /auth/login    json={"username": "${FRESH}", "password": "Reset-pass-${RUN}"}
    Then the API answers 200
    When anon sends POST /auth/refresh    json={"refresh_token": "${FRESH.refresh}"}
    Then the API answers 401 invalid_grant

T-ADMU-02-I1 Too short
    Given a fresh user
    When the admin sends PUT /admin/users/${FRESH}/password    json={"password": "Short-7"}
    Then the API answers 422
    And the error names the field password

T-ADMU-02-N1 An unknown user
    When the admin sends PUT /admin/users/${MISSING}/password    json={"password": "Reset-pass-${RUN}"}
    Then the API answers 404

T-ADMU-02-E1 Empty object
    Given a fresh user
    When the admin sends PUT /admin/users/${FRESH}/password    json={}
    Then the API answers 422

T-ADMU-02-F1 A listener
    Given a fresh user
    When the stranger sends PUT /admin/users/${FRESH}/password    json={"password": "Reset-pass-${RUN}"}
    Then the API answers 403 forbidden

T-ADMU-02-U1 No token
    Given a fresh user
    When anon sends PUT /admin/users/${FRESH}/password    json={"password": "Reset-pass-${RUN}"}
    Then the API answers 401 unauthorized
