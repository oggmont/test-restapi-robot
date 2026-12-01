*** Settings ***
Documentation    T-PLT-01 ``GET /playlists/{id}/tracks`` · Auth: – / ✓ · Covers: PLT-03, PLT-04, GEN-11
...              T-PLT-02 ``GET /playlists/shared/{share_token}/tracks`` · Auth: – · Covers: PL-18

Resource         runlist.resource

Name             T-PLT-01 T-PLT-02 Read a playlist's entries


*** Test Cases ***
T-PLT-01-H1 Entries in order, anon
    When anon sends GET /playlists/${PL_PUBLIC}/tracks
    Then the API answers 200
    And the body matches the playlist-tracks-page schema
    And the value of playlist_id is ${PL_PUBLIC}
    And the body has version
    And the entries are ${CATALOG.t1}, ${CATALOG.t2}, ${CATALOG.t3}
    And every item has added_by.username equal to ${OWNER}
    And every item has the keys position, added_at, added_by, track
    And every item of items[].track has the keys track_id, name, duration_ms, duration, artists, album
    And the body has no items[].track.is_liked

T-PLT-01-H2 is_liked with a token
    Given a fresh user
    And the fresh user likes the track ${CATALOG.t1}
    When the fresh user sends GET /playlists/${PL_PUBLIC}/tracks
    Then the API answers 200
    And the list items[].track.is_liked is true, false, false

T-PLT-01-H3 Paging
    When anon sends GET /playlists/${PL_PUBLIC}/tracks?limit=2
    Then the API answers 200
    And the list items has 2 items
    And the value of total is 3

T-PLT-01-H4 Keyset cursor
    When anon sends GET /playlists/${PL_PUBLIC}/tracks?after_position=1
    Then the API answers 200
    And the value of items[0].position is 2

T-PLT-01-H5 A viewer opens private entries
    When the viewer sends GET /playlists/${PL_SHARED}/tracks
    Then the API answers 200
    And the entries are ${CATALOG.t1}, ${CATALOG.t2}, ${CATALOG.t3}

T-PLT-01-N2 A private playlist, anon or stranger
    When anon sends GET /playlists/${PL_PRIVATE}/tracks
    Then the API answers 404
    When the stranger sends GET /playlists/${PL_PRIVATE}/tracks
    Then the API answers 404

T-PLT-01-N1 An unknown ID
    When anon sends GET /playlists/${MISSING_ID}/tracks
    Then the API answers 404 not_found

T-PLT-01-I1 Values of the wrong type
    When anon sends GET /playlists/abc/tracks
    Then the API answers 400 bad_request
    When anon sends GET /playlists/${PL_PUBLIC}/tracks?after_position=abc
    Then the API answers 400 bad_request

T-PLT-01-I2 Values out of range
    When anon sends GET /playlists/${PL_PUBLIC}/tracks?after_position=-1
    Then the API answers 422
    When anon sends GET /playlists/${PL_PUBLIC}/tracks?limit=0
    Then the API answers 422

T-PLT-01-E1 An empty playlist
    Given a fresh playlist of the owner    tracks=none
    When the owner sends GET /playlists/${PL_FRESH}/tracks
    Then the API answers 200
    And the page is empty

T-PLT-02-H1 Entries by share link
    When anon sends GET /playlists/shared/${PL_PUBLIC.share_token}/tracks
    Then the API answers 200
    And the body matches the playlist-tracks-page schema
    And the entries are ${CATALOG.t1}, ${CATALOG.t2}, ${CATALOG.t3}

T-PLT-02-N1 A private playlist's link
    When anon sends GET /playlists/shared/${PL_PRIVATE.share_token}/tracks
    Then the API answers 404

T-PLT-02-N1b An unknown token
    When anon sends GET /playlists/shared/${{str(__import__('uuid').uuid4())}}/tracks
    Then the API answers 404

T-PLT-02-I1 A malformed token
    When anon sends GET /playlists/shared/abc/tracks
    Then the API answers 404
