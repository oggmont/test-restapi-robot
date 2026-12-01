*** Settings ***
Documentation    ``POST /playlists/{id}/tracks`` · Auth: owner, editor · Covers: PLT-02, PLT-05 to PLT-08, G-03
...
...              Each case writes to its own ``pl_fresh`` (owner's; editor as editor, viewer as viewer;
...              t1, t2, t3). Every negative request is otherwise valid, with a current ``If-Match``.

Resource         runlist.resource

Name             T-PLT-03 Add tracks


*** Test Cases ***
T-PLT-03-H1 Append
    Given a fresh shared playlist
    VAR    ${etag}    ${PL_FRESH.etag}
    When the owner sends POST /playlists/${PL_FRESH}/tracks    json={"track_ids": [${CATALOG.t4}]}    If-Match=${etag}
    Then the API answers 201
    And the body matches the tracks-added schema
    And the ETag differs from ${etag}
    And the value of added[0].position is 4
    And the value of added[0].track_id is ${CATALOG.t4}
    And the value of added[0].added_by is ${OWNER}
    And the body has version
    And the playlist ${PL_FRESH} holds ${CATALOG.t1}, ${CATALOG.t2}, ${CATALOG.t3}, ${CATALOG.t4}

T-PLT-03-H2 Insert at a position
    Given a fresh shared playlist
    When the owner sends POST /playlists/${PL_FRESH}/tracks
    ...    json={"track_ids": [${CATALOG.t4}, ${CATALOG.t5}], "position": 2}
    ...    If-Match=${PL_FRESH.etag}
    Then the API answers 201
    And the playlist ${PL_FRESH} holds ${CATALOG.t1}, ${CATALOG.t4}, ${CATALOG.t5}, ${CATALOG.t2}, ${CATALOG.t3}

T-PLT-03-H3 An editor adds
    Given a fresh shared playlist
    When the editor sends POST /playlists/${PL_FRESH}/tracks
    ...    json={"track_ids": [${CATALOG.t4}]}
    ...    If-Match=${PL_FRESH.etag}
    Then the API answers 201
    And the value of added[0].added_by is ${EDITOR}

T-PLT-03-H4 The same track twice
    [Documentation]    PLT-01: a playlist can hold a track more than once.
    Given a fresh shared playlist
    When the owner sends POST /playlists/${PL_FRESH}/tracks
    ...    json={"track_ids": [${CATALOG.t1}]}
    ...    If-Match=${PL_FRESH.etag}
    Then the API answers 201
    And the playlist ${PL_FRESH} holds ${CATALOG.t1}, ${CATALOG.t2}, ${CATALOG.t3}, ${CATALOG.t1}

T-PLT-03-P2 No If-Match
    Given a fresh shared playlist
    When the owner sends POST /playlists/${PL_FRESH}/tracks    json={"track_ids": [${CATALOG.t4}]}
    Then the API answers 428 precondition_required

T-PLT-03-P1 A stale version adds nothing
    Given a fresh shared playlist
    When the owner sends POST /playlists/${PL_FRESH}/tracks    json={"track_ids": [${CATALOG.t4}]}    If-Match=${STALE}
    Then the API answers 412 precondition_failed
    And the playlist ${PL_FRESH} holds ${CATALOG.t1}, ${CATALOG.t2}, ${CATALOG.t3}

T-PLT-03-P3 A weak tag
    Given a fresh shared playlist
    When the owner sends POST /playlists/${PL_FRESH}/tracks
    ...    json={"track_ids": [${CATALOG.t4}]}
    ...    If-Match=${PL_FRESH.weak_etag}
    Then the API answers 412

T-PLT-03-F1 A viewer can't add
    Given a fresh shared playlist
    When the viewer sends POST /playlists/${PL_FRESH}/tracks
    ...    json={"track_ids": [${CATALOG.t4}]}
    ...    If-Match=${PL_FRESH.etag}
    Then the API answers 403 forbidden

T-PLT-03-F1b A stranger can't add to a public playlist
    Given a fresh shared playlist
    And the owner favorites the playlist ${PL_FRESH}
    When the stranger sends POST /playlists/${PL_FRESH}/tracks
    ...    json={"track_ids": [${CATALOG.t4}]}
    ...    If-Match=${PL_FRESH.etag}
    Then the API answers 403 forbidden

T-PLT-03-N2 A stranger, private playlist
    Given a fresh shared playlist
    When the stranger sends POST /playlists/${PL_FRESH}/tracks
    ...    json={"track_ids": [${CATALOG.t4}]}
    ...    If-Match=${PL_FRESH.etag}
    Then the API answers 404

T-PLT-03-N1 An unknown playlist
    When the owner sends POST /playlists/${MISSING_ID}/tracks
    ...    json={"track_ids": [${CATALOG.t4}]}
    ...    If-Match=${STALE}
    Then the API answers 404 not_found

T-PLT-03-I1 An unknown track
    Given a fresh shared playlist
    When the owner sends POST /playlists/${PL_FRESH}/tracks
    ...    json={"track_ids": [${MISSING_ID}]}
    ...    If-Match=${PL_FRESH.etag}
    Then the API answers 422 unknown_track

T-PLT-03-I2 A position past the end
    Given a fresh shared playlist
    When the owner sends POST /playlists/${PL_FRESH}/tracks
    ...    json={"track_ids": [${CATALOG.t4}], "position": 5}
    ...    If-Match=${PL_FRESH.etag}
    Then the API answers 422 invalid_position

T-PLT-03-I3 Values that aren't positive
    Given a fresh shared playlist
    When the owner sends POST /playlists/${PL_FRESH}/tracks    json={"track_ids": [0]}    If-Match=${PL_FRESH.etag}
    Then the API answers 422
    When the owner sends POST /playlists/${PL_FRESH}/tracks
    ...    json={"track_ids": [${CATALOG.t4}], "position": 0}
    ...    If-Match=${PL_FRESH.etag}
    Then the API answers 422

T-PLT-03-I4 track_ids of the wrong type
    Given a fresh shared playlist
    When the owner sends POST /playlists/${PL_FRESH}/tracks    json={"track_ids": "abc"}    If-Match=${PL_FRESH.etag}
    Then the API answers 400 bad_request

T-PLT-03-I5 Malformed JSON
    Given a fresh shared playlist
    When the owner sends POST /playlists/${PL_FRESH}/tracks    data={"track_ids":    If-Match=${PL_FRESH.etag}
    Then the API answers 400 bad_request

T-PLT-03-L1 The playlist would pass 20 tracks
    Given a fresh shared playlist    tracks=${CATALOG.t_many}[:20]
    And the owner sends GET /playlists/${PL_FRESH}/tracks
    ${version}    Response Value    version
    When the owner sends POST /playlists/${PL_FRESH}/tracks
    ...    json={"track_ids": [${CATALOG.t1}]}
    ...    If-Match=${PL_FRESH.etag}
    Then the API answers 422 playlist_full
    And the value of error.details[0].field is track_ids
    When the owner sends GET /playlists/${PL_FRESH}/tracks
    Then the value of version is ${version}

T-PLT-03-L2 Partly fits: nothing is added
    Given a fresh shared playlist    tracks=${CATALOG.t_many}[:18]
    When the owner sends POST /playlists/${PL_FRESH}/tracks
    ...    json={"track_ids": [${CATALOG.t1}, ${CATALOG.t2}, ${CATALOG.t3}]}
    ...    If-Match=${PL_FRESH.etag}
    Then the API answers 422 playlist_full
    When the owner sends GET /playlists/${PL_FRESH}/tracks
    Then the value of total is 18

T-PLT-03-L3 More than 20 in one request
    Given a fresh shared playlist    tracks=none
    When the owner sends POST /playlists/${PL_FRESH}/tracks
    ...    json={"track_ids": ${CATALOG.t_many}}
    ...    If-Match=${PL_FRESH.etag}
    Then the API answers 422

T-PLT-03-E1 Empty object
    Given a fresh shared playlist
    When the owner sends POST /playlists/${PL_FRESH}/tracks    json={}    If-Match=${PL_FRESH.etag}
    Then the API answers 422
    And the error names the field track_ids

T-PLT-03-E2 An empty list
    Given a fresh shared playlist
    When the owner sends POST /playlists/${PL_FRESH}/tracks    json={"track_ids": []}    If-Match=${PL_FRESH.etag}
    Then the API answers 422
    And the error names the field track_ids

T-PLT-03-E3 No body
    Given a fresh shared playlist
    When the owner sends POST /playlists/${PL_FRESH}/tracks    If-Match=${PL_FRESH.etag}
    Then the API answers 400 bad_request

T-PLT-03-U1 No token
    When anon sends POST /playlists/${PL_PUBLIC}/tracks    json={"track_ids": [${CATALOG.t4}]}    If-Match=${STALE}
    Then the API answers 401 unauthorized
