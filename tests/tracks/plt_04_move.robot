*** Settings ***
Documentation    ``POST /playlists/{id}/tracks/move`` · Auth: owner, editor · Covers: PLT-09, PLT-12, PLT-14
...
...              Each case moves entries of its own ``pl_fresh`` holding t1 … t5.

Resource         runlist.resource

Name             T-PLT-04 Reorder entries


*** Test Cases ***
T-PLT-04-H1 Move up
    Given a fresh shared playlist    tracks=${CATALOG.tracks}
    VAR    ${etag}    ${PL_FRESH.etag}
    When the owner sends POST /playlists/${PL_FRESH}/tracks/move    json={"from": 5, "to": 2}    If-Match=${etag}
    Then the API answers 200
    And the body matches the track-moved schema
    And the ETag differs from ${etag}
    And the playlist ${PL_FRESH} holds ${CATALOG.t1}, ${CATALOG.t5}, ${CATALOG.t2}, ${CATALOG.t3}, ${CATALOG.t4}

T-PLT-04-H2 Move down
    Given a fresh shared playlist    tracks=${CATALOG.tracks}
    When the owner sends POST /playlists/${PL_FRESH}/tracks/move
    ...    json={"from": 1, "to": 3}
    ...    If-Match=${PL_FRESH.etag}
    Then the API answers 200
    And the playlist ${PL_FRESH} holds ${CATALOG.t2}, ${CATALOG.t3}, ${CATALOG.t1}, ${CATALOG.t4}, ${CATALOG.t5}

T-PLT-04-H3 An editor moves
    Given a fresh shared playlist    tracks=${CATALOG.tracks}
    When the editor sends POST /playlists/${PL_FRESH}/tracks/move
    ...    json={"from": 1, "to": 2}
    ...    If-Match=${PL_FRESH.etag}
    Then the API answers 200

T-PLT-04-H4 The same position
    Given a fresh shared playlist    tracks=${CATALOG.tracks}
    When the owner sends POST /playlists/${PL_FRESH}/tracks/move
    ...    json={"from": 2, "to": 2}
    ...    If-Match=${PL_FRESH.etag}
    Then the API answers 200
    And the playlist ${PL_FRESH} holds ${CATALOG.t1}, ${CATALOG.t2}, ${CATALOG.t3}, ${CATALOG.t4}, ${CATALOG.t5}

T-PLT-04-P2 No If-Match
    Given a fresh shared playlist    tracks=${CATALOG.tracks}
    When the owner sends POST /playlists/${PL_FRESH}/tracks/move    json={"from": 5, "to": 2}
    Then the API answers 428 precondition_required

T-PLT-04-P1 A stale version
    Given a fresh shared playlist    tracks=${CATALOG.tracks}
    When the owner sends POST /playlists/${PL_FRESH}/tracks/move    json={"from": 5, "to": 2}    If-Match=${STALE}
    Then the API answers 412 precondition_failed

T-PLT-04-F1 A viewer can't move
    Given a fresh shared playlist    tracks=${CATALOG.tracks}
    When the viewer sends POST /playlists/${PL_FRESH}/tracks/move
    ...    json={"from": 5, "to": 2}
    ...    If-Match=${PL_FRESH.etag}
    Then the API answers 403 forbidden

T-PLT-04-N2 A stranger, private playlist
    Given a fresh shared playlist    tracks=${CATALOG.tracks}
    When the stranger sends POST /playlists/${PL_FRESH}/tracks/move
    ...    json={"from": 5, "to": 2}
    ...    If-Match=${PL_FRESH.etag}
    Then the API answers 404

T-PLT-04-N1 An unknown playlist
    When the owner sends POST /playlists/${MISSING_ID}/tracks/move    json={"from": 5, "to": 2}    If-Match=${STALE}
    Then the API answers 404

T-PLT-04-I1 No entry at from
    Given a fresh shared playlist    tracks=${CATALOG.tracks}
    When the owner sends POST /playlists/${PL_FRESH}/tracks/move
    ...    json={"from": 9, "to": 1}
    ...    If-Match=${PL_FRESH.etag}
    Then the API answers 422 invalid_position
    And the error names the field from

T-PLT-04-I2 to out of range
    Given a fresh shared playlist    tracks=${CATALOG.tracks}
    When the owner sends POST /playlists/${PL_FRESH}/tracks/move
    ...    json={"from": 1, "to": 9}
    ...    If-Match=${PL_FRESH.etag}
    Then the API answers 422 invalid_position
    And the error names the field to

T-PLT-04-I3 A position that isn't positive
    Given a fresh shared playlist    tracks=${CATALOG.tracks}
    When the owner sends POST /playlists/${PL_FRESH}/tracks/move
    ...    json={"from": 0, "to": 1}
    ...    If-Match=${PL_FRESH.etag}
    Then the API answers 422

T-PLT-04-I4 The wrong type, malformed JSON
    Given a fresh shared playlist    tracks=${CATALOG.tracks}
    When the owner sends POST /playlists/${PL_FRESH}/tracks/move
    ...    json={"from": "x", "to": 1}
    ...    If-Match=${PL_FRESH.etag}
    Then the API answers 400 bad_request
    When the owner sends POST /playlists/${PL_FRESH}/tracks/move    data={"from":    If-Match=${PL_FRESH.etag}
    Then the API answers 400 bad_request

T-PLT-04-E1 Empty object
    Given a fresh shared playlist    tracks=${CATALOG.tracks}
    When the owner sends POST /playlists/${PL_FRESH}/tracks/move    json={}    If-Match=${PL_FRESH.etag}
    Then the API answers 422
    And the error names the fields from, to

T-PLT-04-E2 No body
    Given a fresh shared playlist    tracks=${CATALOG.tracks}
    When the owner sends POST /playlists/${PL_FRESH}/tracks/move    If-Match=${PL_FRESH.etag}
    Then the API answers 400 bad_request

T-PLT-04-U1 No token
    When anon sends POST /playlists/${PL_PUBLIC}/tracks/move    json={"from": 1, "to": 2}    If-Match=${STALE}
    Then the API answers 401 unauthorized
