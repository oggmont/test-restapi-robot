*** Settings ***
Documentation    ``PATCH /me`` · Auth: ✓ · Covers: ACC-10 to ACC-14, GEN-13

Resource         runlist.resource

Name             T-ACC-03 Edit own profile


*** Test Cases ***
T-ACC-03-H1 Change the bio
    Given a fresh user
    When the fresh user sends PATCH /me    json={"bio": "Road trips and boleros."}
    Then the API answers 200
    And the body matches the my-profile schema
    And the value of bio is Road trips and boleros.
    And the value of display_name is ${FRESH}
    When the fresh user sends GET /me
    Then the value of bio is Road trips and boleros.

T-ACC-03-H2 Change several fields
    Given a fresh user
    When the fresh user sends PATCH /me
    ...    json={"display_name": "New Name", "avatar_url": "https://example.com/a.png", "country_code": "mx"}
    Then the API answers 200
    And the value of display_name is New Name
    And the value of avatar_url is https://example.com/a.png
    And the value of country_code is MX

T-ACC-03-H3 Null clears a nullable field
    Given a fresh user
    And the fresh user sends PATCH /me    json={"bio": "Something"}
    When the fresh user sends PATCH /me    json={"bio": null}
    Then the API answers 200
    And the value of bio is null

T-ACC-03-I1 The username can't change
    Given a fresh user
    When the fresh user sends PATCH /me    json={"username": "t${RUN}.new"}
    Then the API answers 422 username_immutable

T-ACC-03-I2 An avatar URL that isn't http(s)
    Given a fresh user
    When the fresh user sends PATCH /me    json={"avatar_url": "ftp://example.com/a.png"}
    Then the API answers 422
    And the error names the field avatar_url

T-ACC-03-I3 Too long
    Given a fresh user
    When the fresh user sends PATCH /me    json={"display_name": "${{'x' * 81}}"}
    Then the API answers 422
    And the error names the field display_name
    When the fresh user sends PATCH /me    json={"bio": "${{'x' * 2001}}"}
    Then the API answers 422
    And the error names the field bio

T-ACC-03-I4 An unknown country
    Given a fresh user
    When the fresh user sends PATCH /me    json={"country_code": "ZZ"}
    Then the API answers 422 unknown_country

T-ACC-03-I5 Malformed JSON
    Given a fresh user
    When the fresh user sends PATCH /me    data={"bio":
    Then the API answers 400 bad_request

T-ACC-03-E1 A blank or null display name
    [Documentation]    ACC-13: the display name is required; it can't be blanked or cleared.
    Given a fresh user
    When the fresh user sends PATCH /me    json={"display_name": "${SPACE}${SPACE}"}
    Then the API answers 422
    And the error names the field display_name
    When the fresh user sends PATCH /me    json={"display_name": null}
    Then the API answers 422
    And the error names the field display_name

T-ACC-03-E2 Empty object leaves the profile unchanged
    [Documentation]    Q-T-01: the test expects ``200``, unchanged.
    Given a fresh user
    When the fresh user sends PATCH /me    json={}
    Then the API answers 200
    And the value of display_name is ${FRESH}

T-ACC-03-E3 No body
    Given a fresh user
    When the fresh user sends PATCH /me
    Then the API answers 400 bad_request

T-ACC-03-U1 No token
    When anon sends PATCH /me    json={"bio": "x"}
    Then the API answers 401 unauthorized
