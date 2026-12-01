*** Settings ***
Documentation    ``PATCH /playlists/{id}`` · Auth: owner · Covers: PL-10 to PL-12, PL-23, PL-25, G-11
...
...              Data: ``pl_fresh`` owned by owner, editor as editor, viewer as viewer.

Resource         runlist.resource

Name             T-PL-03 Edit a playlist's details


*** Test Cases ***
T-PL-03-H1 Rename and describe
    Given a fresh shared playlist
    When the owner sends PATCH /playlists/${PL_FRESH}
    ...    json={"name": "Road Trip ${RUN}", "description": "Add yours!"}
    ...    If-Match=${PL_FRESH.etag}
    Then the API answers 200
    And the body matches the playlist-detail schema
    And the value of name is Road Trip ${RUN}
    And the value of description is Add yours!
    And the header ETag matches ^"\\d+"$
    When the owner sends GET /playlists/${PL_FRESH}
    Then the value of name is Road Trip ${RUN}

T-PL-03-H2 Without If-Match
    [Documentation]    D-T-02: ``If-Match`` is checked only when it's sent.
    Given a fresh shared playlist
    When the owner sends PATCH /playlists/${PL_FRESH}    json={"name": "No version ${RUN}"}
    Then the API answers 200

T-PL-03-H3 Null clears the description
    Given a fresh shared playlist
    And the owner sends PATCH /playlists/${PL_FRESH}    json={"description": "Something"}
    When the owner sends PATCH /playlists/${PL_FRESH}    json={"description": null}
    Then the API answers 200
    And the value of description is null

T-PL-03-I1 Visibility can't be changed
    Given a fresh shared playlist
    When the owner sends PATCH /playlists/${PL_FRESH}    json={"visibility": "private"}
    Then the API answers 422 visibility_follows_favorites

T-PL-03-I2 Too long, or a bad URL
    Given a fresh shared playlist
    When the owner sends PATCH /playlists/${PL_FRESH}    json={"name": "${{'x' * 121}}"}
    Then the API answers 422
    And the error names the field name
    When the owner sends PATCH /playlists/${PL_FRESH}    json={"cover_url": "ftp://x"}
    Then the API answers 422
    And the error names the field cover_url

T-PL-03-I3 Malformed JSON
    Given a fresh shared playlist
    When the owner sends PATCH /playlists/${PL_FRESH}    data={"name":
    Then the API answers 400 bad_request

T-PL-03-I4 An ID of the wrong type
    When the owner sends PATCH /playlists/abc    json={"name": "x"}
    Then the API answers 400 bad_request

T-PL-03-P1 A stale version changes nothing
    Given a fresh shared playlist
    When the owner sends PATCH /playlists/${PL_FRESH}    json={"name": "Stale ${RUN}"}    If-Match=${STALE}
    Then the API answers 412 precondition_failed
    When the owner sends GET /playlists/${PL_FRESH}
    Then the value of name is ${PL_FRESH.name}

T-PL-03-P3 A weak tag
    Given a fresh shared playlist
    When the owner sends PATCH /playlists/${PL_FRESH}    json={"name": "Weak ${RUN}"}    If-Match=${PL_FRESH.weak_etag}
    Then the API answers 412

T-PL-03-F1 An editor can't edit the details
    Given a fresh shared playlist
    When the editor sends PATCH /playlists/${PL_FRESH}    json={"name": "Editor ${RUN}"}
    Then the API answers 403 forbidden

T-PL-03-N2 A stranger, private playlist
    Given a fresh shared playlist
    When the stranger sends PATCH /playlists/${PL_FRESH}    json={"name": "Stranger ${RUN}"}
    Then the API answers 404

T-PL-03-N1 An unknown ID
    When the owner sends PATCH /playlists/${MISSING_ID}    json={"name": "x"}
    Then the API answers 404 not_found

T-PL-03-E1 A blank name
    Given a fresh shared playlist
    When the owner sends PATCH /playlists/${PL_FRESH}    json={"name": ""}
    Then the API answers 422
    And the error names the field name

T-PL-03-E2 No body
    Given a fresh shared playlist
    When the owner sends PATCH /playlists/${PL_FRESH}
    Then the API answers 400 bad_request

T-PL-03-U1 No token
    When anon sends PATCH /playlists/${PL_PUBLIC}    json={"name": "x"}
    Then the API answers 401 unauthorized
