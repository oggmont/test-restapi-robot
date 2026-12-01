*** Settings ***
Documentation    ``GET /playlists/{id}`` · Auth: – / ✓ · Covers: PL-06 to PL-09, ROLE-09 to ROLE-17

Resource         runlist.resource

Name             T-PL-02 Open a playlist


*** Test Cases ***
T-PL-02-H1 A public playlist, anon
    When anon sends GET /playlists/${PL_PUBLIC}
    Then the API answers 200
    And the body matches the playlist-detail schema
    And the header ETag matches ^"\\d+"$
    And the value of visibility is public
    And the body has no my_access
    And the body has no share_token

T-PL-02-H2 The owner sees the share token
    When the owner sends GET /playlists/${PL_PRIVATE}
    Then the API answers 200
    And the value of share_token is a UUID
    And the value of my_access.can_view is true
    And the value of my_access.can_edit is true
    And the value of my_access.is_following is false

T-PL-02-H3 A viewer opens a private playlist
    When the viewer sends GET /playlists/${PL_SHARED}
    Then the API answers 200
    And the value of my_access.can_edit is false
    And the body has no share_token

T-PL-02-H4 An editor opens it
    When the editor sends GET /playlists/${PL_SHARED}
    Then the API answers 200
    And the value of my_access.can_edit is true
    And the body has no share_token

T-PL-02-H5 is_following
    When the owner sends GET /playlists/${PL_PUBLIC}
    Then the API answers 200
    And the value of my_access.is_following is true

T-PL-02-N2 A private playlist, anon
    When anon sends GET /playlists/${PL_PRIVATE}
    Then the API answers 404

T-PL-02-N2b A private playlist, stranger
    When the stranger sends GET /playlists/${PL_PRIVATE}
    Then the API answers 404

T-PL-02-N1 An unknown ID
    When anon sends GET /playlists/${MISSING_ID}
    Then the API answers 404 not_found

T-PL-02-I1 An ID of the wrong type
    When anon sends GET /playlists/abc
    Then the API answers 400 bad_request
