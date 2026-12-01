*** Settings ***
Documentation    ``GET /me`` · Auth: ✓ · Covers: ACC-09, ROLE-08, G-04

Resource         runlist.resource

Name             T-ACC-02 Own profile


*** Test Cases ***
T-ACC-02-H1 Own profile
    When the owner sends GET /me
    Then the API answers 200
    And the body matches the my-profile schema
    And the value of username is ${OWNER}
    And the value of email is ${OWNER.email}
    And the value of role is listener
    And the value of owned_playlist_count is at least 3
    And the value of favorite_count is at least 1

T-ACC-02-H2 The counts of a new user
    Given a fresh user
    When the fresh user sends GET /me
    Then the API answers 200
    And the value of owned_playlist_count is 0
    And the value of favorite_count is 0

T-ACC-02-H3 The counts follow changes
    [Tags]    p3
    Given a fresh user
    And a fresh playlist of the fresh user
    And a fresh public playlist of the fresh user
    When the fresh user sends GET /me
    Then the API answers 200
    And the value of owned_playlist_count is 2
    And the value of favorite_count is 1

T-ACC-02-U1 No token
    When anon sends GET /me
    Then the API answers 401 unauthorized
    And the header WWW-Authenticate contains Bearer

T-ACC-02-U4 The token of a deleted account
    Given a fresh user
    And the fresh user sends DELETE /me
    When the fresh user sends GET /me
    Then the API answers 401
