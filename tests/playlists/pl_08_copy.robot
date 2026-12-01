*** Settings ***
Documentation    ``POST /playlists/{id}/copy`` · Auth: ✓ · Covers: PL-20, G-04
...
...              Copies the requests create are deleted after each test by the resource tracker.

Resource         runlist.resource

Name             T-PL-08 Copy a playlist


*** Test Cases ***
T-PL-08-H1 Copy a public playlist
    When the stranger sends POST /playlists/${PL_PUBLIC}/copy
    Then the API answers 201
    And the body matches the playlist-detail schema
    ${copy}    Response Value    playlist_id
    And the Location header ends with /api/v1/playlists/${copy}
    And the value of playlist_id is not ${PL_PUBLIC}
    And the value of name is ${PL_PUBLIC.name}
    And the value of owner.username is ${STRANGER}
    And the value of visibility is private
    When the stranger sends GET /playlists/${copy}/tracks
    Then the entries are ${CATALOG.t1}, ${CATALOG.t2}, ${CATALOG.t3}

T-PL-08-H2 Copy with a new name
    When the stranger sends POST /playlists/${PL_PUBLIC}/copy    json={"name": "My copy ${RUN}"}
    Then the API answers 201
    And the value of name is My copy ${RUN}

T-PL-08-H3 The owner copies an own private playlist
    When the owner sends POST /playlists/${PL_PRIVATE}/copy
    Then the API answers 201

T-PL-08-N2 Someone else's private playlist
    When the stranger sends POST /playlists/${PL_PRIVATE}/copy
    Then the API answers 404

T-PL-08-N1 An unknown ID
    When the stranger sends POST /playlists/${MISSING_ID}/copy
    Then the API answers 404 not_found

T-PL-08-I1 A name too long
    When the stranger sends POST /playlists/${PL_PUBLIC}/copy    json={"name": "${{'x' * 121}}"}
    Then the API answers 422
    And the error names the field name

T-PL-08-I2 Malformed JSON
    When the stranger sends POST /playlists/${PL_PUBLIC}/copy    data={"name":
    Then the API answers 400 bad_request

T-PL-08-L1 The caller already owns 20 playlists
    Given a fresh user who owns 20 playlists
    When the fresh user sends POST /playlists/${PL_PUBLIC}/copy
    Then the API answers 422 playlist_limit_reached

T-PL-08-L2 A source over 20 tracks
    [Documentation]    Q-T-06: no public playlist over 20 tracks exists to copy, so the case can't be reached.
    [Tags]    not-reachable
    Skip    Q-T-06: no public playlist over 20 tracks exists to copy, so the case can't be reached

T-PL-08-E1 An empty name
    When the stranger sends POST /playlists/${PL_PUBLIC}/copy    json={"name": ""}
    Then the API answers 422
    And the error names the field name

T-PL-08-U1 No token
    When anon sends POST /playlists/${PL_PUBLIC}/copy
    Then the API answers 401 unauthorized
