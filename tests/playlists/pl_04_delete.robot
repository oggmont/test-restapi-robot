*** Settings ***
Documentation    ``DELETE /playlists/{id}`` · Auth: owner · Covers: PL-14

Resource         runlist.resource

Name             T-PL-04 Delete a playlist


*** Test Cases ***
T-PL-04-H1 Delete
    [Documentation]    D-13: deleting a playlist removes it from everyone's favorites.
    Given a fresh shared playlist
    And the owner favorites the playlist ${PL_FRESH}
    And a fresh user
    And the fresh user favorites the playlist ${PL_FRESH}
    When the owner sends DELETE /playlists/${PL_FRESH}
    Then the API answers 204
    When the owner sends GET /playlists/${PL_FRESH}
    Then the API answers 404
    When the owner sends GET /me/playlists?limit=100
    Then the list items[].playlist_id does not contain ${PL_FRESH}
    When anon sends GET /users/${FRESH}/favorites
    Then the list items[].playlist_id does not contain ${PL_FRESH}
    When the fresh user sends GET /me
    Then the value of favorite_count is 0

T-PL-04-H2 With a current If-Match
    Given a fresh shared playlist
    When the owner sends DELETE /playlists/${PL_FRESH}    If-Match=${PL_FRESH.etag}
    Then the API answers 204

T-PL-04-P1 A stale version keeps the playlist
    Given a fresh shared playlist
    When the owner sends DELETE /playlists/${PL_FRESH}    If-Match=${STALE}
    Then the API answers 412
    When the owner sends GET /playlists/${PL_FRESH}
    Then the API answers 200

T-PL-04-F1 An editor can't delete
    Given a fresh shared playlist
    When the editor sends DELETE /playlists/${PL_FRESH}
    Then the API answers 403 forbidden

T-PL-04-F1b A stranger can't delete a public playlist
    Given a fresh shared playlist
    And the owner favorites the playlist ${PL_FRESH}
    When the stranger sends DELETE /playlists/${PL_FRESH}
    Then the API answers 403 forbidden

T-PL-04-N2 A stranger, private playlist
    When the stranger sends DELETE /playlists/${PL_PRIVATE}
    Then the API answers 404

T-PL-04-N1 An unknown ID
    When the owner sends DELETE /playlists/${MISSING_ID}
    Then the API answers 404 not_found

T-PL-04-I1 An ID of the wrong type
    When the owner sends DELETE /playlists/abc
    Then the API answers 400 bad_request

T-PL-04-U1 No token
    When anon sends DELETE /playlists/${PL_PUBLIC}
    Then the API answers 401 unauthorized
