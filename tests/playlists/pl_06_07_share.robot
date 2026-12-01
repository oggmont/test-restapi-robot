*** Settings ***
Documentation    T-PL-06 ``GET /playlists/shared/{share_token}`` · Auth: – · Covers: PL-15 to PL-17
...              T-PL-07 ``POST /playlists/{id}/share-token`` · Auth: owner · Covers: PL-19

Resource         runlist.resource

Name             T-PL-06 T-PL-07 Share links


*** Test Cases ***
T-PL-06-H1 Open a playlist by its share link
    When anon sends GET /playlists/shared/${PL_PUBLIC.share_token}
    Then the API answers 200
    And the body matches the playlist-detail schema
    And the value of playlist_id is ${PL_PUBLIC}
    And the value of name is ${PL_PUBLIC.name}
    And the value of visibility is public
    And the body has no share_token

T-PL-06-N1 A private playlist's link is refused
    When anon sends GET /playlists/shared/${PL_PRIVATE.share_token}
    Then the API answers 404

T-PL-06-N1b An unknown token
    When anon sends GET /playlists/shared/${{str(__import__('uuid').uuid4())}}
    Then the API answers 404 not_found

T-PL-06-I1 A malformed token
    When anon sends GET /playlists/shared/abc
    Then the API answers 404

T-PL-07-H1 Rotate the link
    Given a fresh shared playlist
    And the owner favorites the playlist ${PL_FRESH}
    And the owner sends GET /playlists/${PL_FRESH}
    ${old}    Response Value    share_token
    When the owner sends POST /playlists/${PL_FRESH}/share-token
    Then the API answers 200
    And the body matches the share-token schema
    And the value of share_token is not ${old}
    ${new}    Response Value    share_token
    When anon sends GET /playlists/shared/${old}
    Then the API answers 404
    When anon sends GET /playlists/shared/${new}
    Then the API answers 200

T-PL-07-F1 An editor can't rotate the link
    Given a fresh shared playlist
    When the editor sends POST /playlists/${PL_FRESH}/share-token
    Then the API answers 403 forbidden

T-PL-07-N2 A stranger, private playlist
    When the stranger sends POST /playlists/${PL_PRIVATE}/share-token
    Then the API answers 404

T-PL-07-N1 An unknown ID
    When the owner sends POST /playlists/${MISSING_ID}/share-token
    Then the API answers 404 not_found

T-PL-07-I1 An ID of the wrong type
    When the owner sends POST /playlists/abc/share-token
    Then the API answers 400 bad_request

T-PL-07-U1 No token
    When anon sends POST /playlists/${PL_PUBLIC}/share-token
    Then the API answers 401 unauthorized
