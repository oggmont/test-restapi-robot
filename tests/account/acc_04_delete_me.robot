*** Settings ***
Documentation    ``DELETE /me`` · Auth: ✓ · Covers: ACC-15 to ACC-17, AUTH-13
...
...              The tests that follow ``owner`` are ``serial``: they change its follower count.

Resource         runlist.resource

Name             T-ACC-04 Delete own account


*** Test Cases ***
T-ACC-04-H1 Delete the account
    [Tags]    serial
    Given a fresh user
    And a fresh public playlist of the fresh user
    And the fresh user likes the track ${CATALOG.t1}
    And the fresh user follows the user ${OWNER}
    When the fresh user sends DELETE /me
    Then the API answers 204
    When anon sends GET /users/${FRESH}
    Then the API answers 404 not_found
    When the fresh user sends GET /me
    Then the API answers 401
    When anon sends POST /auth/refresh    json={"refresh_token": "${FRESH.refresh}"}
    Then the API answers 401 invalid_grant
    When anon sends POST /auth/login    json={"username": "${FRESH}", "password": "${PW}"}
    Then the API answers 401 invalid_credentials
    When anon sends GET /playlists/${PL_FRESH}
    Then the API answers 404

T-ACC-04-H2 Follower counts are corrected
    [Tags]    serial
    Given a fresh user
    And the fresh user follows the user ${OWNER}
    And anon sends GET /users/${OWNER}
    ${before}    Response Value    follower_count
    When the fresh user sends DELETE /me
    Then the API answers 204
    When anon sends GET /users/${OWNER}
    Then the value of follower_count is ${before - 1}

T-ACC-04-H3 Entries added to someone else's playlist stay
    [Documentation]    ACC-16: the entry stays; its ``added_by`` becomes null.
    [Tags]    p3
    Given a fresh user
    And a fresh playlist of the owner
    And the owner makes the fresh user editor of the playlist ${PL_FRESH}
    And the fresh user adds the tracks ${CATALOG.t4} to the playlist ${PL_FRESH}
    When the fresh user sends DELETE /me
    Then the API answers 204
    When the owner sends GET /playlists/${PL_FRESH}/tracks
    Then the entries are ${CATALOG.t1}, ${CATALOG.t2}, ${CATALOG.t3}, ${CATALOG.t4}
    And the item with position 4 has added_by equal to null

T-ACC-04-U1 No token
    When anon sends DELETE /me
    Then the API answers 401 unauthorized
